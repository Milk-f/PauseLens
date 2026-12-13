import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, SelectionWatcherDelegate, AppWindowActions {
    private let store = SettingsStore()
    private var statusItem: NSStatusItem!
    private var overlay: OverlayPanel!
    private var watcher: SelectionWatcher!
    private var translator: Translator!
    private var mainWindow: MainWindowController!
    private var settingsWindow: SettingsWindowController!

    private var gate = TranslationGate()
    private var lastErrorAt: Date?
    private var lastTranslation: (source: String, result: String, direction: String, kind: SelectionKind)?

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.2.2"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMainMenu()

        store.value.save()
        overlay = OverlayPanel(store: store)
        translator = Translator(store: store)
        watcher = SelectionWatcher(store: store)
        watcher.delegate = self
        setupStatusItem()
        watcher.start()

        mainWindow = MainWindowController(store: store)
        mainWindow.actions = self
        settingsWindow = SettingsWindowController(store: store)
        settingsWindow.actions = self
        mainWindow.show()

        Log.shared.write("app launched version=\(appVersion)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            guard !AXIsProcessTrusted() else { return }
            let granted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            Log.shared.write("auto accessibility prompt returned=\(granted) after=\(AXIsProcessTrusted())")
            self.mainWindow?.refresh()
            self.settingsWindow?.refresh()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        mainWindow?.show()
        return true
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        false
    }

    func applicationWillTerminate(_ notification: Notification) {
        watcher?.stop()
        overlay?.hideNow()
        Log.shared.write("app terminated")
    }

    // MARK: - 主選單

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        let about = NSMenuItem(title: "關於單詞鏡", action: #selector(showAbout(_:)), keyEquivalent: "")
        about.target = self
        appMenu.addItem(about)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隱藏單詞鏡", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        let quit = NSMenuItem(title: "結束單詞鏡", action: #selector(quit(_:)), keyEquivalent: "q")
        quit.target = self
        appMenu.addItem(quit)
        appItem.submenu = appMenu

        let editItem = NSMenuItem()
        mainMenu.addItem(editItem)
        let editMenu = NSMenu(title: "編輯")
        editMenu.addItem(withTitle: "剪下", action: Selector(("cut:")), keyEquivalent: "x")
        editMenu.addItem(withTitle: "複製", action: Selector(("copy:")), keyEquivalent: "c")
        editMenu.addItem(withTitle: "貼上", action: Selector(("paste:")), keyEquivalent: "v")
        editMenu.addItem(withTitle: "全選", action: Selector(("selectAll:")), keyEquivalent: "a")
        editItem.submenu = editMenu

        let windowItem = NSMenuItem()
        mainMenu.addItem(windowItem)
        let windowMenu = NSMenu(title: "視窗")
        windowMenu.addItem(withTitle: "主視窗", action: #selector(showMainWindow(_:)), keyEquivalent: "0").target = self
        windowMenu.addItem(withTitle: "設定", action: #selector(showSettingsWindow(_:)), keyEquivalent: ",").target = self
        windowMenu.addItem(withTitle: "關閉", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: - 選單列

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.title = "譯"
            button.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
            button.toolTip = "單詞鏡 WordLens — 任何 App 選字翻譯"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let s = store.value

        menu.addItem(item("開啟主視窗", #selector(showMainWindow(_:))))
        menu.addItem(item("設定…", #selector(showSettingsWindow(_:))))
        menu.addItem(.separator())
        menu.addItem(item(s.enabled ? "✅ 啟用" : "⏸ 已暫停", #selector(toggleEnabled(_:))))
        menu.addItem(item("⚡ 立即翻譯目前選取", #selector(translateNow(_:))))
        let last = item("↻ 顯示上次結果", #selector(showLast(_:)))
        last.isEnabled = lastTranslation != nil
        menu.addItem(last)
        menu.addItem(.separator())

        let trusted = AXIsProcessTrusted()
        let permission = NSMenuItem(
            title: trusted ? "輔助使用權限：已授權" : "輔助使用權限：未授權（點擊要求）",
            action: #selector(permissionMenuAction(_:)),
            keyEquivalent: ""
        )
        permission.target = self
        menu.addItem(permission)

        let keySource = Credentials.source(named: s.apiKeyName)
        let keyItem = NSMenuItem(
            title: "API 金鑰：\(keySource.label(for: s.apiKeyName))",
            action: nil,
            keyEquivalent: ""
        )
        keyItem.isEnabled = false
        menu.addItem(keyItem)

        menu.addItem(.separator())
        menu.addItem(item("執行診斷…", #selector(runDiagnostics(_:))))
        menu.addItem(item("開啟日誌資料夾", #selector(openLogs(_:))))
        menu.addItem(.separator())
        menu.addItem(item("關於 WordLens", #selector(showAbout(_:))))
        menu.addItem(item("結束", #selector(quit(_:))))
    }

    private func item(_ title: String, _ action: Selector?) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    // MARK: - 選單動作

    @objc private func toggleEnabled(_ sender: Any?) {
        store.update { $0.enabled.toggle() }
        if !store.value.enabled { overlay.hideNow() }
        watcher.restart()
        mainWindow?.refresh()
        Log.shared.write("enabled=\(store.value.enabled)")
    }

    @objc private func translateNow(_ sender: Any?) {
        translateCurrentSelection()
    }

    func translateCurrentSelection() {
        if let (input, context) = watcher.captureNow() {
            performTranslation(input: input, context: context, manual: true)
            return
        }
        NSSound.beep()
        overlay.show(
            content: CardContent(
                direction: "提示",
                source: "請先在任何 App 選取文字",
                result: "句子、段落都可以翻譯",
                state: .error,
                kind: .text
            ),
            displayMs: 4000
        )
    }

    @objc private func showMainWindow(_ sender: Any?) {
        mainWindow?.show()
    }

    @objc private func showSettingsWindow(_ sender: Any?) {
        showSettings(tab: .general)
    }

    func showSettings(tab: SettingsTab) {
        settingsWindow?.show(tab: tab)
    }

    @objc private func showLast(_ sender: Any?) {
        guard let last = lastTranslation else { return }
        overlay.show(
            content: CardContent(
                direction: last.direction,
                source: last.source,
                result: last.result,
                state: .success,
                kind: last.kind
            )
        )
    }

    @objc private func permissionMenuAction(_ sender: Any?) {
        if AXIsProcessTrusted() {
            showSettings(tab: .permission)
        } else {
            requestAccessibility()
        }
    }

    @objc private func runDiagnostics(_ sender: Any?) {
        Diagnostics.writeAndReveal(store: store)
    }

    @objc private func openLogs(_ sender: Any?) {
        NSWorkspace.shared.open(Log.shared.directoryURL)
    }

    @objc private func showAbout(_ sender: Any?) {
        let alert = NSAlert()
        alert.messageText = "單詞鏡 WordLens \(appVersion)"
        alert.informativeText = """
        在任何 App 選取文字，停手 2 秒，螢幕左上角顯示 AI 翻譯。
        單詞用詞典格式；句子／段落用整段翻譯。

        設定檔：~/Library/Application Support/WordLens/config.json
        日誌：~/Library/Logs/WordLens/
        """
        alert.addButton(withTitle: "好")
        NSApp.activate(ignoringOtherApps: true)
        alert.runModal()
    }

    @objc private func quit(_ sender: Any?) {
        NSApp.terminate(nil)
    }

    // MARK: - AppWindowActions

    func requestAccessibility() {
        let before = AXIsProcessTrusted()
        let granted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        Log.shared.write("accessibility prompt before=\(before) returned=\(granted) after=\(AXIsProcessTrusted())")
        mainWindow?.refresh()
        settingsWindow?.refresh()
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    func openLogs() {
        NSWorkspace.shared.open(Log.shared.directoryURL)
    }

    func runDiagnostics() {
        Diagnostics.writeAndReveal(store: store)
    }

    func settingsChanged() {
        if !store.value.enabled {
            gate.loseSelection()
            overlay.hideNow()
        }
        watcher.restart()
        mainWindow?.refresh()
        settingsWindow?.refresh()
    }

    // MARK: - 翻譯流程

    private func performTranslation(input: SelectionInput, context: String?, manual: Bool) {
        if !manual, let last = lastErrorAt, Date().timeIntervalSince(last) < 20 {
            Log.shared.write("auto translate skipped (backoff)")
            return
        }

        let generation = gate.beginRequest()
        let direction = input.directionLabel

        overlay.show(
            content: CardContent(
                direction: direction,
                source: input.text,
                result: "翻譯中…",
                state: .loading,
                kind: input.kind
            ),
            displayMs: 30000
        )
        if input.isWord {
            Log.shared.write("translate display kind=word direction=\(direction) word=\(input.text)")
        } else {
            Log.shared.write("translate display kind=text direction=\(direction) len=\(input.text.count)")
        }

        translator.translate(input: input, context: context) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                let latest = self.gate.canStore(generation)
                switch result {
                case .success(let text):
                    // F03：即使選取已消失，結果仍要落地，只有浮層顯示受 gate 控制。
                    if latest {
                        self.lastErrorAt = nil
                        self.lastTranslation = (input.text, text, direction, input.kind)
                    }
                    guard self.gate.canDisplay(generation) else {
                        Log.shared.write("result saved without overlay \(input.kind.rawValue) latest=\(latest) len=\(text.count)")
                        return
                    }
                    self.overlay.show(
                        content: CardContent(
                            direction: direction,
                            source: input.text,
                            result: text,
                            state: .success,
                            kind: input.kind
                        )
                    )
                case .failure(let error):
                    if latest { self.lastErrorAt = Date() }
                    guard self.gate.canDisplay(generation) else { return }
                    Log.shared.write("translate failed \(input.kind.rawValue) error=\(error.localizedDescription)")
                    self.overlay.show(
                        content: CardContent(
                            direction: direction,
                            source: input.text,
                            result: error.localizedDescription,
                            state: .error,
                            kind: input.kind
                        ),
                        displayMs: 5000
                    )
                }
            }
        }
    }

    // MARK: - SelectionWatcherDelegate

    func selectionWatcher(_ watcher: SelectionWatcher, didCapture input: SelectionInput, context: String?) {
        performTranslation(input: input, context: context, manual: false)
    }

    func selectionWatcherDidLoseSelection(_ watcher: SelectionWatcher) {
        // F03：失去選取只收起浮層，不作廢進行中的請求，也不丟棄結果。
        gate.loseSelection()
        overlay.hideNow()
    }
}
