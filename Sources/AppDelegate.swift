import AppKit
import ApplicationServices

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, SelectionWatcherDelegate, ControlWindowActions {
    private let store = SettingsStore()
    private var statusItem: NSStatusItem!
    private var overlay: OverlayPanel!
    private var watcher: SelectionWatcher!
    private var translator: Translator!
    private var controlWindow: ControlWindowController!

    private var requestGeneration = 0
    private var lastErrorAt: Date?
    private var lastTranslation: (source: String, result: String, direction: String)?

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.0.0"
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

        controlWindow = ControlWindowController(store: store)
        controlWindow.actions = self
        controlWindow.show()

        Log.shared.write("app launched version=\(appVersion)")

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in
            guard let self else { return }
            guard !AXIsProcessTrusted() else { return }
            let granted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
            Log.shared.write("auto accessibility prompt returned=\(granted) after=\(AXIsProcessTrusted())")
            self.controlWindow?.refresh()
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        controlWindow?.show()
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
        windowMenu.addItem(withTitle: "主視窗", action: #selector(showControlWindow(_:)), keyEquivalent: "0").target = self
        windowMenu.addItem(withTitle: "關閉", action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        windowItem.submenu = windowMenu

        NSApp.mainMenu = mainMenu
    }

    // MARK: - 選單

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.title = "譯"
            button.font = NSFont.systemFont(ofSize: 15, weight: .semibold)
            button.toolTip = "單詞鏡 WordLens — TextEdit 選字翻譯"
        }
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu

        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
            guard let self, let button = self.statusItem.button else {
                Log.shared.write("statusItem button nil")
                return
            }
            let frame = button.window?.frame ?? .zero
            Log.shared.write("statusItem visible=\(self.statusItem.isVisible) frame=\(frame) title=\(button.title) appActive=\(NSApp.isActive)")
        }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let s = store.value

        menu.addItem(item("開啟主視窗", #selector(showControlWindow(_:))))
        menu.addItem(.separator())
        menu.addItem(item(s.enabled ? "✅ 啟用" : "⏸ 已暫停", #selector(toggleEnabled(_:))))
        menu.addItem(item("⚡ 立即翻譯目前選取", #selector(translateNow(_:))))
        let last = item("↻ 顯示上次結果", #selector(showLast(_:)))
        last.isEnabled = lastTranslation != nil
        menu.addItem(last)
        menu.addItem(.separator())

        let debounce = NSMenuItem(title: "觸發延遲", action: nil, keyEquivalent: "")
        debounce.submenu = numericSubmenu(
            entries: [(2000, "2 秒"), (3000, "3 秒"), (5000, "5 秒")],
            selected: s.debounceMs,
            action: #selector(setDebounce(_:))
        )
        menu.addItem(debounce)

        let display = NSMenuItem(title: "顯示時間", action: nil, keyEquivalent: "")
        display.submenu = numericSubmenu(
            entries: [(6000, "6 秒"), (10000, "10 秒"), (20000, "20 秒")],
            selected: s.displayMs,
            action: #selector(setDisplay(_:))
        )
        menu.addItem(display)

        let scopeMenu = NSMenu()
        for (tag, title) in [(0, "只限 TextEdit（推薦）"), (1, "所有 App")] {
            let scopeItem = NSMenuItem(title: title, action: #selector(setScope(_:)), keyEquivalent: "")
            scopeItem.tag = tag
            scopeItem.target = self
            let isSelected = (tag == 0 && s.scope != "all") || (tag == 1 && s.scope == "all")
            scopeItem.state = isSelected ? .on : .off
            scopeMenu.addItem(scopeItem)
        }
        let scope = NSMenuItem(title: "翻譯範圍", action: nil, keyEquivalent: "")
        scope.submenu = scopeMenu
        menu.addItem(scope)

        menu.addItem(item("英翻中上下文：\(s.useContext ? "開" : "關")", #selector(toggleContext(_:))))
        menu.addItem(.separator())

        let trusted = AXIsProcessTrusted()
        let permission = NSMenuItem(
            title: trusted ? "輔助使用權限：已授權" : "輔助使用權限：未授權（點擊開啟設定）",
            action: trusted ? nil : #selector(openAccessibility(_:)),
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

    private func numericSubmenu(entries: [(Int, String)], selected: Int, action: Selector) -> NSMenu {
        let menu = NSMenu()
        for (tag, title) in entries {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.tag = tag
            item.target = self
            item.state = tag == selected ? .on : .off
            menu.addItem(item)
        }
        return menu
    }

    // MARK: - 選單動作

    @objc private func toggleEnabled(_ sender: Any?) {
        store.update { $0.enabled.toggle() }
        if !store.value.enabled { overlay.hideNow() }
        watcher.restart()
        Log.shared.write("enabled=\(store.value.enabled)")
    }

    @objc private func translateNow(_ sender: Any?) {
        translateCurrentSelection()
    }

    private func translateCurrentSelection() {
        if let (word, context) = watcher.captureNow() {
            performTranslation(word: word, context: context, manual: true)
            return
        }
        NSSound.beep()
        overlay.show(
            content: CardContent(
                direction: "提示",
                source: "請先在 TextEdit 選取一個單詞",
                result: "句子、數字或網址不會被翻譯",
                state: .error
            ),
            displayMs: 4000
        )
    }

    @objc private func showControlWindow(_ sender: Any?) {
        controlWindow?.show()
    }

    @objc private func showLast(_ sender: Any?) {
        guard let last = lastTranslation else { return }
        overlay.show(
            content: CardContent(direction: last.direction, source: last.source, result: last.result, state: .success)
        )
    }

    @objc private func setDebounce(_ sender: NSMenuItem) {
        store.update { $0.debounceMs = sender.tag }
        watcher.restart()
    }

    @objc private func setDisplay(_ sender: NSMenuItem) {
        store.update { $0.displayMs = sender.tag }
    }

    @objc private func setScope(_ sender: NSMenuItem) {
        store.update { $0.scope = sender.tag == 0 ? "textedit" : "all" }
        watcher.restart()
    }

    @objc private func toggleContext(_ sender: Any?) {
        store.update { $0.useContext.toggle() }
    }

    @objc private func openAccessibility(_ sender: Any?) {
        requestAccessibility()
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
        在 TextEdit 選取單詞，停止 3 秒後在螢幕左上角顯示 AI 翻譯。
        中→英不參考上下文；英→中會結合所在句子。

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

    // MARK: - 主視窗按鈕

    func controlRequestAccessibility() {
        requestAccessibility()
        controlWindow?.refresh()
    }

    func controlOpenAccessibilitySettings() {
        openAccessibilitySettings()
    }

    func controlTranslateNow() {
        translateCurrentSelection()
    }

    func controlOpenLogs() {
        NSWorkspace.shared.open(Log.shared.directoryURL)
    }

    func controlRunDiagnostics() {
        Diagnostics.writeAndReveal(store: store)
    }

    func controlSettingsChanged() {
        if !store.value.enabled { overlay.hideNow() }
        watcher.restart()
        controlWindow?.refresh()
    }

    private func requestAccessibility() {
        let before = AXIsProcessTrusted()
        let granted = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
        Log.shared.write("accessibility prompt before=\(before) returned=\(granted) after=\(AXIsProcessTrusted())")
        controlWindow?.refresh()
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 翻譯流程

    private func performTranslation(word: ValidatedWord, context: String?, manual: Bool) {
        if !manual, let last = lastErrorAt, Date().timeIntervalSince(last) < 20 {
            Log.shared.write("auto translate skipped (backoff)")
            return
        }

        requestGeneration += 1
        let generation = requestGeneration
        let direction = word.language.directionLabel

        overlay.show(
            content: CardContent(direction: direction, source: word.text, result: "查詢中…", state: .loading),
            displayMs: 30000
        )
        Log.shared.write("translate display direction=\(direction) word=\(word.text)")

        translator.translate(text: word.text, language: word.language, context: context) { [weak self] result in
            DispatchQueue.main.async {
                guard let self, generation == self.requestGeneration else { return }
                switch result {
                case .success(let text):
                    self.lastErrorAt = nil
                    self.lastTranslation = (word.text, text, direction)
                    self.overlay.show(
                        content: CardContent(direction: direction, source: word.text, result: text, state: .success)
                    )
                case .failure(let error):
                    self.lastErrorAt = Date()
                    Log.shared.write("translate failed word=\(word.text) error=\(error.localizedDescription)")
                    self.overlay.show(
                        content: CardContent(
                            direction: direction,
                            source: word.text,
                            result: error.localizedDescription,
                            state: .error
                        ),
                        displayMs: 5000
                    )
                }
            }
        }
    }

    // MARK: - SelectionWatcherDelegate

    func selectionWatcher(_ watcher: SelectionWatcher, didCapture word: ValidatedWord, context: String?) {
        performTranslation(word: word, context: context, manual: false)
    }

    func selectionWatcherDidLoseSelection(_ watcher: SelectionWatcher) {
        requestGeneration += 1
        overlay.hideNow()
    }
}
