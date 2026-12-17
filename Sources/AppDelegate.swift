import AppKit
import ApplicationServices
import Carbon

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate, SelectionWatcherDelegate, AppWindowActions {
    private let store = SettingsStore()
    private var statusItem: NSStatusItem!
    private var overlay: OverlayPanel!
    private var watcher: SelectionWatcher!
    private var translator: Translator!
    private var mainWindow: MainWindowController!
    private var settingsWindow: SettingsWindowController!
    private var resultWindow: ResultWindowController!

    private var gate = TranslationGate()
    private var lastErrorAt: Date?
    private var lastTranslation: (source: String, display: String, copyText: String, direction: String, kind: SelectionKind)?
    private var hotKeyRefs: [EventHotKeyRef] = []
    private var hotKeyHandler: EventHandlerRef?
    private var localKeyMonitor: Any?

    private var appVersion: String {
        (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "1.5.0"
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        setupMainMenu()

        store.value.save()
        overlay = OverlayPanel(store: store)
        resultWindow = ResultWindowController()
        overlay.onOpenDetails = { [weak self] in self?.showResultWindow() }
        overlay.onVisibilityChanged = { [weak self] visible in self?.setHotKeysEnabled(visible) }
        resultWindow.onEscape = { [weak self] in self?.escapePressed() }
        resultWindow.onPinToggle = { [weak self] pinned in
            guard let self else { return }
            if pinned {
                if !self.overlay.isVisible, let content = self.resultWindow.content {
                    self.overlay.show(content: content)
                }
                self.overlay.setPinned(true)
            } else {
                self.overlay.setPinned(false)
            }
        }
        setupHotKeys()
        translator = Translator(store: store)
        watcher = SelectionWatcher(store: store)
        watcher.delegate = self
        setupStatusItem()
        watcher.start()

        mainWindow = MainWindowController(store: store)
        mainWindow.actions = self
        settingsWindow = SettingsWindowController(store: store)
        settingsWindow.actions = self
        if let settingsWindow {
            mainWindow.attachDockSettings(settingsWindow)
        }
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
        removeHotKeys()
        Log.shared.write("app terminated")
    }

    private func setupHotKeys() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(GetApplicationEventTarget(), { _, event, userData in
            guard let event, let userData else { return noErr }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(
                event,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard err == noErr else { return err }
            let delegate = Unmanaged<AppDelegate>.fromOpaque(userData).takeUnretainedValue()
            DispatchQueue.main.async {
                if hotKeyID.id == 1 {
                    delegate.copyCurrentResult()
                } else if hotKeyID.id == 2 {
                    delegate.togglePinned()
                }
            }
            return noErr
        }, 1, &eventType, userData, &hotKeyHandler)

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            // 只有結果視窗是 key window 時才吃 Esc；不要在設定視窗／文字框吞掉 Esc。
            guard event.keyCode == 53,
                  let result = self?.resultWindow,
                  result.window?.isVisible == true,
                  result.window?.isKeyWindow == true else {
                return event
            }
            self?.escapePressed()
            return nil
        }
    }

    /// 熱鍵只在浮層可見時註冊；使用 ⌃⌥C／⌃⌥P，避免吃掉其他 App 的 ⌥C／⌥P 字元。
    private func setHotKeysEnabled(_ enabled: Bool) {
        if enabled {
            guard hotKeyRefs.isEmpty else { return }
            let signature = OSType(0x574C4E53) // 'WLNS'
            let modifiers = UInt32(controlKey | optionKey)
            for (id, key) in [(UInt32(1), UInt32(kVK_ANSI_C)), (UInt32(2), UInt32(kVK_ANSI_P))] {
                var ref: EventHotKeyRef?
                let hotKeyID = EventHotKeyID(signature: signature, id: id)
                let status = RegisterEventHotKey(key, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
                if status == noErr, let ref {
                    hotKeyRefs.append(ref)
                } else {
                    Log.shared.write("hotkey registration failed id=\(id) status=\(status)")
                }
            }
            Log.shared.write("hotkeys registered count=\(hotKeyRefs.count)")
        } else {
            for ref in hotKeyRefs { UnregisterEventHotKey(ref) }
            hotKeyRefs.removeAll()
        }
    }

    private func removeHotKeys() {
        for ref in hotKeyRefs { UnregisterEventHotKey(ref) }
        hotKeyRefs.removeAll()
        if let handler = hotKeyHandler {
            RemoveEventHandler(handler)
            hotKeyHandler = nil
        }
        if let monitor = localKeyMonitor {
            NSEvent.removeMonitor(monitor)
            localKeyMonitor = nil
        }
    }

    // MARK: - 主選單

    private func setupMainMenu() {
        let mainMenu = NSMenu()

        let appItem = NSMenuItem()
        mainMenu.addItem(appItem)
        let appMenu = NSMenu()
        let about = NSMenuItem(title: "關於 PauseLens", action: #selector(showAbout(_:)), keyEquivalent: "")
        about.target = self
        appMenu.addItem(about)
        appMenu.addItem(.separator())
        appMenu.addItem(withTitle: "隱藏 PauseLens", action: #selector(NSApplication.hide(_:)), keyEquivalent: "h")
        appMenu.addItem(.separator())
        let quit = NSMenuItem(title: "結束 PauseLens", action: #selector(quit(_:)), keyEquivalent: "q")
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
            button.toolTip = "PauseLens（單詞鏡） — 任何 App 選字翻譯"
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
        let detail = item("完整譯文…", #selector(showResultWindowMenu(_:)))
        detail.isEnabled = lastTranslation != nil
        menu.addItem(detail)
        let copy = item("⌃⌥C 複製譯文", #selector(copyResultMenu(_:)))
        copy.isEnabled = lastTranslation != nil
        menu.addItem(copy)
        let pin = item(overlay?.isPinned == true ? "⌃⌥P 取消釘住" : "⌃⌥P 釘住", #selector(togglePinMenu(_:)))
        pin.isEnabled = lastTranslation != nil
        menu.addItem(pin)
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
        menu.addItem(item("關於 PauseLens", #selector(showAbout(_:))))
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
        mainWindow?.showSettingsDocked(tab: tab)
    }

    @objc private func showLast(_ sender: Any?) {
        guard let last = lastTranslation else { return }
        overlay.show(content: lastCardContent(last))
    }

    @objc private func showResultWindowMenu(_ sender: Any?) {
        showResultWindow()
    }

    @objc private func copyResultMenu(_ sender: Any?) {
        copyCurrentResult()
    }

    @objc private func togglePinMenu(_ sender: Any?) {
        togglePinned()
    }

    private func lastCardContent(_ last: (source: String, display: String, copyText: String, direction: String, kind: SelectionKind)) -> CardContent {
        CardContent(
            direction: last.direction,
            source: last.source,
            result: last.display,
            state: .success,
            kind: last.kind,
            copyText: last.copyText
        )
    }

    private func currentCardContent() -> CardContent? {
        // 錯誤／載入中的卡片不能拿來複製或開全文。
        if let content = overlay.lastContent, case .success = content.state { return content }
        if let last = lastTranslation { return lastCardContent(last) }
        return nil
    }

    private func showResultWindow() {
        guard let content = currentCardContent() else { NSSound.beep(); return }
        resultWindow.show(content: content, pinned: overlay.isPinned)
    }

    private func copyCurrentResult() {
        guard let content = currentCardContent() else { NSSound.beep(); return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(content.copyText, forType: .string)
        NSSound(named: "Tink")?.play()
        Log.shared.write("copied translation chars=\(content.copyText.count)")
    }

    private func togglePinned() {
        if !overlay.isVisible, let content = currentCardContent() {
            overlay.show(content: content)
        }
        overlay.togglePinned()
        resultWindow?.setPinned(overlay.isPinned)
        Log.shared.write("pinned=\(overlay.isPinned)")
    }

    private func escapePressed() {
        if resultWindow?.window?.isVisible == true {
            resultWindow.closePanel()
        }
        overlay.hideNow()
        resultWindow?.setPinned(false)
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
        alert.messageText = "PauseLens（單詞鏡） \(appVersion)"
        alert.informativeText = """
        在任何 App 選取文字，停手 3 秒（可調 2 秒），螢幕左上角顯示 AI 翻譯。
        單詞用詞典格式；句子／段落用整段翻譯。

        設定檔（沿用舊版資料夾）：~/Library/Application Support/WordLens/config.json
        日誌（沿用舊版資料夾）：~/Library/Logs/WordLens/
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
            displayMs: 0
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
                case .success(let output):
                    let text: String
                    if output.truncated {
                        text = input.isWord
                            ? output.text + "…"
                            : "（譯文過長，已截斷）\n" + output.text
                    } else {
                        text = output.text
                    }
                    // F03：即使選取已消失，結果仍要落地，只有浮層顯示受 gate 控制。
                    let card = CardContent(
                        direction: direction,
                        source: input.text,
                        result: text,
                        state: .success,
                        kind: input.kind,
                        copyText: output.text
                    )
                    if latest {
                        self.lastErrorAt = nil
                        self.lastTranslation = (input.text, text, output.text, direction, input.kind)
                    }
                    guard self.gate.canDisplay(generation) else {
                        Log.shared.write("result saved without overlay \(input.kind.rawValue) latest=\(latest) len=\(text.count)")
                        return
                    }
                    self.overlay.show(content: card)
                case .failure(let error):
                    if latest { self.lastErrorAt = Date() }
                    Log.shared.write("translate failed \(input.kind.rawValue) latest=\(latest) error=\(error.localizedDescription)")
                    guard self.gate.canDisplay(generation) else { return }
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
        overlay.hideIfNotPinned()
    }
}
