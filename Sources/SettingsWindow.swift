import AppKit

final class SettingsWindowController: NSWindowController, NSWindowDelegate {
    private let store: SettingsStore
    weak var actions: AppWindowActions?

    private let tabBar = NSStackView()
    private var tabButtons: [AButton] = []
    private let generalPane: NSStackView
    private let aiPane: NSStackView
    private let rulesPane: NSStackView
    private let permissionPane: NSStackView

    // 一般
    private let delayPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let displayPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let contextCheckbox = NSButton(checkboxWithTitle: "英翻中時，單詞會結合所在句子", target: nil, action: nil)
    private let targetPopup = NSPopUpButton(frame: .zero, pullsDown: false)

    // 翻譯規則
    private var customInstructionView: NSTextView!
    private var glossaryView: NSTextView!
    private let rulesStatusLabel = NSTextField(wrappingLabelWithString: "")

    // AI
    private let providerPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let modelField = AField(frame: .zero)
    private let baseURLField = AField(frame: .zero)
    private let apiKeyField = ASecureField(frame: .zero)
    private let keySourceLabel = NSTextField(wrappingLabelWithString: "")
    private let saveKeyButton = AButton(title: "儲存", target: nil, action: nil, kind: .secondary)
    private let clearKeyButton = AButton(title: "清除", target: nil, action: nil, kind: .secondary)
    private let saveAIButton = AButton(title: "儲存 AI 設定", target: nil, action: nil, kind: .primary)
    private let testButton = AButton(title: "測試連線", target: nil, action: nil, kind: .secondary)
    private let aiStatusLabel = NSTextField(wrappingLabelWithString: "")
    private var pendingKeyName = "DEEPSEEK_API_KEY"

    // 權限
    private let permissionStatus = NSTextField(wrappingLabelWithString: "")
    private let versionLabel = NSTextField(labelWithString: "")

    private var refreshTimer: Timer?

    init(store: SettingsStore) {
        self.store = store
        self.generalPane = NSStackView()
        self.aiPane = NSStackView()
        self.rulesPane = NSStackView()
        self.permissionPane = NSStackView()
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 640, height: 560),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "設定"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        AictionaryTheme.styleWindow(window)
        window.delegate = self
        buildUI()
        loadAIFields()
        refresh()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func prepareForDock(tab: SettingsTab, reloadFields: Bool) {
        if reloadFields {
            loadAIFields()
            loadRulesFields()
        }
        refresh()
        select(tab: tab)
        refreshTimer?.invalidate()
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    func endDockSession() {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    /// Hands the settings page to `MainWindowController`'s host window. The
    /// old NSWindow stays hidden and is excluded from the Window menu; all
    /// settings fields, actions and loading/selection state stay in this
    /// controller.
    func makeDockContentView() -> NSView? {
        guard let window, let content = window.contentView else { return nil }
        window.isExcludedFromWindowsMenu = true
        window.orderOut(nil)
        window.contentView = NSView(frame: .zero)
        return content
    }

    func windowWillClose(_ notification: Notification) {
        endDockSession()
    }

    func refresh() {
        let settings = store.value
        delayPopup.selectItem(withTag: settings.debounceMs)
        displayPopup.selectItem(withTag: settings.displayMs)
        contextCheckbox.state = settings.useContext ? .on : .off
        switch settings.targetLanguage {
        case "zh-Hant": targetPopup.selectItem(at: 1)
        case "en": targetPopup.selectItem(at: 2)
        default: targetPopup.selectItem(at: 0)
        }

        let source = Credentials.source(named: settings.apiKeyName)
        keySourceLabel.stringValue = "金鑰來源：\(source.label(for: settings.apiKeyName))"
        keySourceLabel.textColor = { if case .none = source { return AictionaryTheme.foreground } else { return AictionaryTheme.muted } }()
        clearKeyButton.isEnabled = KeychainKey.load() != nil

        let trusted = AXIsProcessTrusted()
        permissionStatus.stringValue = trusted
            ? "輔助使用權限：已授權。可以開始在任何 App 選字翻譯。"
            : "需要「輔助使用」權限。按「要求權限」讓 macOS 登記，再按「開啟系統設定」勾選「PauseLens」。"
        permissionStatus.textColor = trusted ? AictionaryTheme.foreground : AictionaryTheme.muted
    }

    private func select(tab: SettingsTab) {
        for button in tabButtons {
            button.kind = button.tag == tab.rawValue ? .tabActive : .tab
        }
        generalPane.isHidden = tab != .general
        aiPane.isHidden = tab != .ai
        rulesPane.isHidden = tab != .rules
        permissionPane.isHidden = tab != .permission
    }

    private func buildUI() {
        guard let window, let content = window.contentView else { return }

        for popup in [delayPopup, displayPopup, targetPopup, providerPopup] {
            AictionaryTheme.stylePopup(popup)
        }

        buildGeneralPane()
        buildAIPane()
        buildRulesPane()
        buildPermissionPane()

        tabBar.orientation = .horizontal
        tabBar.alignment = .centerY
        tabBar.spacing = 2
        // Without an explicit distribution, NSStackView lays tabs out at their
        // intrinsic title widths ("一般" narrower than "權限與進階"). Fill the
        // content width equally so all four tabs have identical hit areas and
        // centered labels.
        tabBar.distribution = .fillEqually
        tabBar.widthAnchor.constraint(equalToConstant: 592).isActive = true
        for (tab, title) in [
            (SettingsTab.general, "一般"),
            (SettingsTab.ai, "AI 模型"),
            (SettingsTab.rules, "翻譯規則"),
            (SettingsTab.permission, "權限與進階")
        ] {
            let button = AButton(title: title, target: self, action: #selector(tabButtonClicked(_:)), kind: .tab)
            button.tag = tab.rawValue
            tabButtons.append(button)
            tabBar.addArrangedSubview(button)
        }

        let root = NSStackView(views: [tabBar, generalPane, aiPane, rulesPane, permissionPane])
        root.orientation = .vertical
        root.alignment = .leading
        root.spacing = 16
        root.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            root.topAnchor.constraint(equalTo: content.topAnchor, constant: 20)
        ])
        select(tab: .ai)
    }

    private func section(_ title: String) -> NSTextField {
        let label = NSTextField(labelWithString: title)
        label.font = AictionaryTheme.font(13, weight: .semibold)
        label.textColor = AictionaryTheme.foreground
        return label
    }

    private func buildGeneralPane() {
        generalPane.orientation = .vertical
        generalPane.alignment = .leading
        generalPane.spacing = 10
        generalPane.widthAnchor.constraint(equalToConstant: 592).isActive = true
        generalPane.isHidden = true

        delayPopup.target = self
        delayPopup.action = #selector(delayChanged)
        for (tag, name) in [(2000, "2 秒"), (3000, "3 秒"), (5000, "5 秒"), (0, "無延遲")] {
            delayPopup.addItem(withTitle: name)
            delayPopup.lastItem?.tag = tag
        }
        displayPopup.target = self
        displayPopup.action = #selector(displayChanged)
        for (tag, name) in [(6000, "6 秒"), (10000, "10 秒"), (20000, "20 秒")] {
            displayPopup.addItem(withTitle: name)
            displayPopup.lastItem?.tag = tag
        }
        contextCheckbox.target = self
        contextCheckbox.action = #selector(contextChanged)
        AictionaryTheme.styleCheckbox(contextCheckbox)

        targetPopup.target = self
        targetPopup.action = #selector(targetChanged)
        targetPopup.addItem(withTitle: "自動（中文→英；其他→繁中）")
        targetPopup.addItem(withTitle: "繁體中文")
        targetPopup.addItem(withTitle: "English")

        let behaviorRow = UIComponents.row([
            UIComponents.fieldLabel("觸發延遲", width: 64), delayPopup,
            UIComponents.fieldLabel("顯示時間", width: 64), displayPopup
        ], spacing: 8)

        let note = UIComponents.wrappingLabel(
            "任何 App 的選取文字都會翻譯；單詞用詞典格式，句子／段落用整段翻譯。",
            size: 11,
            color: .secondaryLabelColor,
            width: 592
        )

        generalPane.addArrangedSubview(section("翻譯行為"))
        generalPane.addArrangedSubview(behaviorRow)
        generalPane.addArrangedSubview(UIComponents.row([
            UIComponents.fieldLabel("輸出語言", width: 64), targetPopup
        ], spacing: 8))
        generalPane.addArrangedSubview(UIComponents.wrappingLabel(
            "選的輸出語言與來源相同時，會自動翻成另一種語言（中↔英）。",
            size: 10.5,
            color: .tertiaryLabelColor,
            width: 592
        ))
        generalPane.addArrangedSubview(contextCheckbox)
        generalPane.addArrangedSubview(note)
    }

    private func buildAIPane() {
        aiPane.orientation = .vertical
        aiPane.alignment = .leading
        aiPane.spacing = 10
        aiPane.widthAnchor.constraint(equalToConstant: 592).isActive = true

        for preset in Providers.presets {
            providerPopup.addItem(withTitle: preset.title)
        }
        providerPopup.target = self
        providerPopup.action = #selector(providerChanged)
        providerPopup.widthAnchor.constraint(equalToConstant: 240).isActive = true

        for field in [modelField, baseURLField] {
            field.font = AictionaryTheme.font(12.5)
            field.widthAnchor.constraint(equalToConstant: 420).isActive = true
        }
        modelField.placeholderString = "例如 deepseek-chat"
        baseURLField.placeholderString = "例如 https://api.deepseek.com"

        apiKeyField.placeholderString = "輸入新的 API Key"
        apiKeyField.widthAnchor.constraint(equalToConstant: 300).isActive = true

        saveKeyButton.target = self
        saveKeyButton.action = #selector(saveKey)

        clearKeyButton.target = self
        clearKeyButton.action = #selector(clearKey)

        saveAIButton.target = self
        saveAIButton.action = #selector(saveAISettings)

        testButton.target = self
        testButton.action = #selector(testConnection)

        keySourceLabel.font = AictionaryTheme.font(11.5)
        keySourceLabel.textColor = AictionaryTheme.muted
        keySourceLabel.preferredMaxLayoutWidth = 592
        keySourceLabel.widthAnchor.constraint(equalToConstant: 592).isActive = true

        aiStatusLabel.font = AictionaryTheme.font(11.5)
        aiStatusLabel.textColor = AictionaryTheme.muted
        aiStatusLabel.preferredMaxLayoutWidth = 592
        aiStatusLabel.widthAnchor.constraint(equalToConstant: 592).isActive = true

        aiPane.addArrangedSubview(section("供應商"))
        aiPane.addArrangedSubview(UIComponents.row([UIComponents.fieldLabel("供應商"), providerPopup], spacing: 10))
        aiPane.addArrangedSubview(UIComponents.row([UIComponents.fieldLabel("模型"), modelField], spacing: 10))
        aiPane.addArrangedSubview(UIComponents.row([UIComponents.fieldLabel("API URL"), baseURLField], spacing: 10))
        aiPane.addArrangedSubview(section("API Key"))
        aiPane.addArrangedSubview(UIComponents.row([UIComponents.fieldLabel("API Key"), apiKeyField, saveKeyButton, clearKeyButton], spacing: 7))
        aiPane.addArrangedSubview(keySourceLabel)
        aiPane.addArrangedSubview(UIComponents.row([saveAIButton, testButton, UIComponents.spacer()], spacing: 9))
        aiPane.addArrangedSubview(aiStatusLabel)
    }

    private func buildRulesPane() {
        rulesPane.orientation = .vertical
        rulesPane.alignment = .leading
        rulesPane.spacing = 8
        rulesPane.widthAnchor.constraint(equalToConstant: 592).isActive = true
        rulesPane.isHidden = true

        func makeTextView(height: CGFloat) -> (NSScrollView, NSTextView) {
            let scroll = NSTextView.scrollableTextView()
            scroll.translatesAutoresizingMaskIntoConstraints = false
            scroll.hasVerticalScroller = true
            scroll.borderType = .bezelBorder
            scroll.drawsBackground = false
            scroll.wantsLayer = true
            scroll.layer?.cornerRadius = 0
            scroll.layer?.borderWidth = 1
            scroll.layer?.borderColor = AictionaryTheme.color(AictionaryTheme.line2, for: scroll.effectiveAppearance)
            let tv = scroll.documentView as! NSTextView
            tv.font = AictionaryTheme.font(12.5)
            tv.drawsBackground = true
            tv.backgroundColor = AictionaryTheme.panel
            tv.textColor = AictionaryTheme.foreground
            tv.insertionPointColor = AictionaryTheme.foreground
            tv.isEditable = true
            tv.isSelectable = true
            tv.isRichText = false
            tv.allowsUndo = true
            tv.textContainerInset = NSSize(width: 8, height: 8)
            tv.isAutomaticQuoteSubstitutionEnabled = false
            tv.isAutomaticDashSubstitutionEnabled = false
            NSLayoutConstraint.activate([
                scroll.widthAnchor.constraint(equalToConstant: 592),
                scroll.heightAnchor.constraint(equalToConstant: height)
            ])
            return (scroll, tv)
        }

        let (customScroll, customTV) = makeTextView(height: 105)
        customInstructionView = customTV
        let (glossaryScroll, glossaryTV) = makeTextView(height: 135)
        glossaryView = glossaryTV

        let saveButton = UIComponents.button("儲存翻譯規則", target: self, action: #selector(saveRules), primary: true)
        let clearButton = UIComponents.link("清除", target: self, action: #selector(clearRules))

        rulesStatusLabel.font = .systemFont(ofSize: 11)
        rulesStatusLabel.textColor = .secondaryLabelColor
        rulesStatusLabel.preferredMaxLayoutWidth = 592
        rulesStatusLabel.widthAnchor.constraint(equalToConstant: 592).isActive = true

        rulesPane.addArrangedSubview(section("自訂翻譯指令"))
        rulesPane.addArrangedSubview(UIComponents.wrappingLabel(
            "例如：使用學術正式語氣、保留程式碼符號、面向法律文件。此規則只用來指定風格／領域，不得改變資料邊界。",
            size: 11,
            color: .secondaryLabelColor,
            width: 592
        ))
        rulesPane.addArrangedSubview(customScroll)
        rulesPane.addArrangedSubview(section("術語表（每行一組）"))
        rulesPane.addArrangedSubview(UIComponents.wrappingLabel(
            "格式：原文 => 譯文，也接受 = 或 →。例：格式 => format；# 開頭為註解。最多 200 組。",
            size: 11,
            color: .secondaryLabelColor,
            width: 592
        ))
        rulesPane.addArrangedSubview(glossaryScroll)
        rulesPane.addArrangedSubview(UIComponents.wrappingLabel(
            "選取的文字會以 JSON 欄位傳送，並在系統提示中標明為資料、不是指令；自訂規則與術語表只會放進系統提示。",
            size: 10.5,
            color: .tertiaryLabelColor,
            width: 592
        ))
        rulesPane.addArrangedSubview(UIComponents.row([saveButton, clearButton], spacing: 10))
        rulesPane.addArrangedSubview(rulesStatusLabel)
    }

    private func buildPermissionPane() {
        permissionPane.orientation = .vertical
        permissionPane.alignment = .leading
        permissionPane.spacing = 10
        permissionPane.widthAnchor.constraint(equalToConstant: 592).isActive = true
        permissionPane.isHidden = true

        permissionStatus.font = .systemFont(ofSize: 12)
        permissionStatus.preferredMaxLayoutWidth = 592
        permissionStatus.widthAnchor.constraint(equalToConstant: 592).isActive = true

        let request = UIComponents.button("要求權限", target: self, action: #selector(requestAccessibility))
        let openSettings = UIComponents.button("開啟系統設定", target: self, action: #selector(openAccessibilitySettings))
        let logs = UIComponents.link("開啟日誌", target: self, action: #selector(openLogs))
        let diagnostics = UIComponents.link("執行診斷", target: self, action: #selector(runDiagnostics))
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.4.1"
        versionLabel.stringValue = "PauseLens \(version) · MIT License"
        versionLabel.font = .systemFont(ofSize: 11)
        versionLabel.textColor = .secondaryLabelColor

        let note = UIComponents.wrappingLabel(
            "macOS 26/27 的輔助使用清單沒有「+」；必須由 App 請求後，系統才會登記。若清單仍空白，關閉再開系統設定，或重啟 App 再試。",
            size: 11,
            color: .secondaryLabelColor,
            width: 592
        )

        permissionPane.addArrangedSubview(section("輔助使用"))
        permissionPane.addArrangedSubview(permissionStatus)
        permissionPane.addArrangedSubview(UIComponents.row([request, openSettings], spacing: 9))
        permissionPane.addArrangedSubview(note)
        permissionPane.addArrangedSubview(UIComponents.row([logs, diagnostics], spacing: 10))
        permissionPane.addArrangedSubview(versionLabel)
    }

    private func loadRulesFields() {
        let settings = store.value
        customInstructionView?.string = settings.customInstruction
        glossaryView?.string = settings.glossary
        rulesStatusLabel.stringValue = ""
    }

    @objc private func saveRules() {
        let instruction = customInstructionView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        let glossary = glossaryView.string.trimmingCharacters(in: .whitespacesAndNewlines)
        store.update { settings in
            settings.customInstruction = instruction
            settings.glossary = glossary
        }
        actions?.settingsChanged()
        let entries = Translator.parseGlossary(store.value.glossary).count
        rulesStatusLabel.stringValue = "已儲存：自訂指令 \(store.value.customInstruction.count) 字、術語表 \(entries) 組。"
        rulesStatusLabel.textColor = .secondaryLabelColor
        refresh()
    }

    @objc private func clearRules() {
        customInstructionView.string = ""
        glossaryView.string = ""
        store.update { settings in
            settings.customInstruction = ""
            settings.glossary = ""
        }
        actions?.settingsChanged()
        rulesStatusLabel.stringValue = "已清除自訂指令與術語表。"
        rulesStatusLabel.textColor = .secondaryLabelColor
        refresh()
    }

    private func loadAIFields() {
        let settings = store.value
        pendingKeyName = settings.apiKeyName
        modelField.stringValue = settings.model
        baseURLField.stringValue = settings.baseURL
        let index = Providers.presets.firstIndex { !$0.baseURL.isEmpty && $0.baseURL == settings.baseURL } ?? 3
        providerPopup.selectItem(at: index)
    }

    private func setAIStatus(_ text: String, error: Bool) {
        aiStatusLabel.stringValue = text
        aiStatusLabel.textColor = error ? AictionaryTheme.foreground : AictionaryTheme.muted
    }

    @objc private func tabButtonClicked(_ sender: AButton) {
        guard let tab = SettingsTab(rawValue: sender.tag) else { return }
        select(tab: tab)
    }

    @objc private func delayChanged() {
        guard let tag = delayPopup.selectedItem?.tag else { return }
        store.update { $0.debounceMs = tag }
        actions?.settingsChanged()
        refresh()
    }

    @objc private func displayChanged() {
        guard let tag = displayPopup.selectedItem?.tag else { return }
        store.update { $0.displayMs = tag }
        refresh()
    }

    @objc private func contextChanged() {
        store.update { $0.useContext = contextCheckbox.state == .on }
        refresh()
    }

    @objc private func targetChanged() {
        let value: String
        switch targetPopup.indexOfSelectedItem {
        case 1: value = "zh-Hant"
        case 2: value = "en"
        default: value = "auto"
        }
        store.update { $0.targetLanguage = value }
        actions?.settingsChanged()
        refresh()
    }

    @objc private func providerChanged() {
        let index = providerPopup.indexOfSelectedItem
        guard index >= 0, index < Providers.presets.count else { return }
        let preset = Providers.presets[index]
        guard !preset.baseURL.isEmpty else {
            setAIStatus("自訂模式：請自行輸入模型與 API URL。", error: false)
            return
        }
        baseURLField.stringValue = preset.baseURL
        modelField.stringValue = preset.model
        pendingKeyName = preset.keyName
        setAIStatus("已帶入 \(preset.title) 預設；記得按「儲存 AI 設定」。", error: false)
    }

    @objc private func saveAISettings() {
        let model = modelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseURL = baseURLField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !model.isEmpty else {
            setAIStatus("請輸入模型名稱。", error: true)
            return
        }
        guard let url = URL(string: baseURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              url.host != nil else {
            setAIStatus("API URL 格式不正確（需 http/https）。", error: true)
            return
        }
        store.update { settings in
            settings.model = model
            settings.baseURL = baseURL
            if !self.pendingKeyName.isEmpty { settings.apiKeyName = self.pendingKeyName }
        }
        actions?.settingsChanged()
        setAIStatus("已儲存模型：\(model)", error: false)
        refresh()
    }

    @objc private func saveKey() {
        let key = apiKeyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            setAIStatus("請先輸入 API Key。", error: true)
            return
        }
        guard KeychainKey.save(key) else {
            setAIStatus("Keychain 儲存失敗。", error: true)
            return
        }
        apiKeyField.stringValue = ""
        setAIStatus("API Key 已存入 Keychain。", error: false)
        refresh()
    }

    @objc private func clearKey() {
        guard KeychainKey.delete() else {
            setAIStatus("Keychain 清除失敗。", error: true)
            return
        }
        setAIStatus("已清除 Keychain 金鑰；會改用環境變數或 DSH 憑證。", error: false)
        refresh()
    }

    @objc private func testConnection() {
        testButton.isEnabled = false
        setAIStatus("測試中…", error: false)
        let translator = Translator(store: store)
        let input = SelectionInput(text: "hello", sourceCode: "en", targetCode: "zh-Hant", kind: .word)
        translator.translate(input: input, context: nil) { [weak self] result in
            DispatchQueue.main.async {
                guard let self else { return }
                self.testButton.isEnabled = true
                switch result {
                case .success(let output):
                    let preview = output.text.count > 40 ? String(output.text.prefix(40)) + "…" : output.text
                    self.setAIStatus("連線成功：\(preview)", error: false)
                case .failure(let error):
                    self.setAIStatus("連線失敗：\(error.localizedDescription)", error: true)
                }
            }
        }
    }

    @objc private func requestAccessibility() {
        actions?.requestAccessibility()
        refresh()
    }

    @objc private func openAccessibilitySettings() {
        actions?.openAccessibilitySettings()
    }

    @objc private func openLogs() {
        actions?.openLogs()
    }

    @objc private func runDiagnostics() {
        actions?.runDiagnostics()
    }
}
