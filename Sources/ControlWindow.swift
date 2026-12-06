import AppKit

protocol ControlWindowActions: AnyObject {
    func controlRequestAccessibility()
    func controlOpenAccessibilitySettings()
    func controlTranslateNow()
    func controlOpenLogs()
    func controlRunDiagnostics()
    func controlSettingsChanged()
}

final class ControlWindowController: NSWindowController, NSWindowDelegate {
    private struct ProviderPreset {
        let title: String
        let baseURL: String
        let model: String
        let keyName: String
    }

    private static let presets: [ProviderPreset] = [
        ProviderPreset(title: "DeepSeek（推薦）", baseURL: "https://api.deepseek.com",
                       model: "deepseek-chat", keyName: "DEEPSEEK_API_KEY"),
        ProviderPreset(title: "OpenAI", baseURL: "https://api.openai.com/v1",
                       model: "gpt-4o-mini", keyName: "OPENAI_API_KEY"),
        ProviderPreset(title: "GLM／智譜", baseURL: "https://open.bigmodel.cn/api/paas/v4",
                       model: "glm-4-flash", keyName: "GLM_API_KEY"),
        ProviderPreset(title: "自訂", baseURL: "", model: "", keyName: "")
    ]

    private let store: SettingsStore
    weak var actions: ControlWindowActions?

    private let permissionTitle = NSTextField(labelWithString: "")
    private let permissionDetail = NSTextField(wrappingLabelWithString: "")
    private let permissionButton = NSButton(title: "要求輔助使用權限", target: nil, action: nil)
    private let manualSettingsButton = NSButton(title: "手動開啟系統設定", target: nil, action: nil)

    private let aiTitle = NSTextField(labelWithString: "AI 模型與金鑰")
    private let providerPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let modelField = NSTextField()
    private let baseURLField = NSTextField()
    private let apiKeyField = NSSecureTextField()
    private let saveKeyButton = NSButton(title: "儲存金鑰", target: nil, action: nil)
    private let clearKeyButton = NSButton(title: "清除", target: nil, action: nil)
    private let saveAIButton = NSButton(title: "儲存 AI 設定", target: nil, action: nil)
    private let keyLabel = NSTextField(wrappingLabelWithString: "")
    private let aiStatusLabel = NSTextField(wrappingLabelWithString: "")

    private let delayPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let displayPopup = NSPopUpButton(frame: .zero, pullsDown: false)
    private let contextCheckbox = NSButton(checkboxWithTitle: "英翻中時結合所在句子", target: nil, action: nil)
    private let enabledCheckbox = NSButton(checkboxWithTitle: "啟用自動翻譯（選字後 3 秒顯示）", target: nil, action: nil)
    private var refreshTimer: Timer?
    private var pendingKeyName = "DEEPSEEK_API_KEY"

    init(store: SettingsStore) {
        self.store = store
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 480, height: 540),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "單詞鏡 WordLens"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        window.delegate = self
        buildUI()
        refresh()
        loadAIFields()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        let wasVisible = window?.isVisible ?? false
        refresh()
        if !wasVisible { loadAIFields() }
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        DispatchQueue.main.async { [weak self] in
            self?.window?.makeFirstResponder(nil)
        }
        refreshTimer?.invalidate()
        let timer = Timer(timeInterval: 1.5, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        RunLoop.main.add(timer, forMode: .common)
        refreshTimer = timer
    }

    func windowWillClose(_ notification: Notification) {
        refreshTimer?.invalidate()
        refreshTimer = nil
    }

    func refresh() {
        guard window != nil else { return }
        let settings = store.value
        let trusted = AXIsProcessTrusted()

        if trusted {
            permissionTitle.stringValue = "輔助使用權限：已授權"
            permissionTitle.textColor = .systemGreen
            permissionDetail.stringValue = "可以開始使用：在 TextEdit 選一個單詞，停手 3 秒，左上角會顯示翻譯。"
            permissionButton.isHidden = true
            manualSettingsButton.isHidden = true
        } else {
            permissionTitle.stringValue = "需要「輔助使用」權限"
            permissionTitle.textColor = .systemOrange
            permissionDetail.stringValue = "按「要求輔助使用權限」，macOS 會在背景登記；再按「手動開啟系統設定」，於「私隱與保安 › 輔助使用」勾選「單詞鏡」。"
            permissionButton.isHidden = false
            manualSettingsButton.isHidden = false
        }

        let source = Credentials.source(named: settings.apiKeyName)
        keyLabel.stringValue = "金鑰來源：\(source.label(for: settings.apiKeyName))"
        if case .none = source {
            keyLabel.textColor = .systemOrange
        } else {
            keyLabel.textColor = .secondaryLabelColor
        }
        clearKeyButton.isEnabled = KeychainKey.load() != nil

        delayPopup.selectItem(withTag: settings.debounceMs)
        displayPopup.selectItem(withTag: settings.displayMs)
        contextCheckbox.state = settings.useContext ? .on : .off
        enabledCheckbox.state = settings.enabled ? .on : .off
    }

    private func buildUI() {
        guard let window, let content = window.contentView else { return }

        let title = NSTextField(labelWithString: "單詞鏡 WordLens")
        title.font = .systemFont(ofSize: 22, weight: .bold)

        let subtitle = NSTextField(wrappingLabelWithString:
            "在 TextEdit 選取單詞，停手 3 秒，螢幕左上角會顯示 AI 翻譯。中→英不參考上下文；英→中會結合所在句子。"
        )
        subtitle.font = .systemFont(ofSize: 12)
        subtitle.textColor = .secondaryLabelColor
        subtitle.preferredMaxLayoutWidth = 440
        subtitle.widthAnchor.constraint(equalToConstant: 440).isActive = true

        permissionTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        permissionDetail.font = .systemFont(ofSize: 12)
        permissionDetail.textColor = .secondaryLabelColor
        permissionDetail.preferredMaxLayoutWidth = 440
        permissionDetail.widthAnchor.constraint(equalToConstant: 440).isActive = true

        permissionButton.target = self
        permissionButton.action = #selector(openAccessibility)
        permissionButton.bezelStyle = .rounded
        permissionButton.controlSize = .small

        manualSettingsButton.target = self
        manualSettingsButton.action = #selector(openAccessibilitySettings)
        manualSettingsButton.bezelStyle = .inline
        manualSettingsButton.font = .systemFont(ofSize: 11)
        manualSettingsButton.controlSize = .small

        aiTitle.font = .systemFont(ofSize: 13, weight: .semibold)

        for preset in Self.presets {
            providerPopup.addItem(withTitle: preset.title)
        }
        providerPopup.target = self
        providerPopup.action = #selector(providerChanged)
        providerPopup.controlSize = .small
        providerPopup.widthAnchor.constraint(equalToConstant: 210).isActive = true

        for field in [modelField, baseURLField] {
            field.font = .systemFont(ofSize: 12)
            field.controlSize = .small
            field.isBezeled = true
            field.bezelStyle = .roundedBezel
            field.widthAnchor.constraint(equalToConstant: 320).isActive = true
        }
        modelField.placeholderString = "例如 deepseek-chat"
        baseURLField.placeholderString = "例如 https://api.deepseek.com"

        apiKeyField.placeholderString = "輸入新的 API Key"
        apiKeyField.font = .systemFont(ofSize: 12)
        apiKeyField.controlSize = .small
        apiKeyField.widthAnchor.constraint(equalToConstant: 160).isActive = true

        saveKeyButton.target = self
        saveKeyButton.action = #selector(saveKey)
        saveKeyButton.bezelStyle = .rounded
        saveKeyButton.controlSize = .small

        clearKeyButton.target = self
        clearKeyButton.action = #selector(clearKey)
        clearKeyButton.bezelStyle = .inline
        clearKeyButton.font = .systemFont(ofSize: 11)
        clearKeyButton.controlSize = .small

        saveAIButton.target = self
        saveAIButton.action = #selector(saveAISettings)
        saveAIButton.bezelStyle = .rounded
        saveAIButton.controlSize = .small

        keyLabel.font = .systemFont(ofSize: 11)
        keyLabel.preferredMaxLayoutWidth = 440
        keyLabel.widthAnchor.constraint(equalToConstant: 440).isActive = true

        aiStatusLabel.font = .systemFont(ofSize: 11)
        aiStatusLabel.textColor = .secondaryLabelColor
        aiStatusLabel.stringValue = "金鑰只會存入 macOS Keychain，不會寫入設定檔或日誌。"
        aiStatusLabel.preferredMaxLayoutWidth = 440
        aiStatusLabel.widthAnchor.constraint(equalToConstant: 440).isActive = true

        let providerRow = makeRow([makeFieldLabel("供應商"), providerPopup])
        let modelRow = makeRow([makeFieldLabel("模型"), modelField])
        let urlRow = makeRow([makeFieldLabel("API URL"), baseURLField])
        let keyRow = makeRow([makeFieldLabel("API Key"), apiKeyField, saveKeyButton, clearKeyButton])

        delayPopup.target = self
        delayPopup.action = #selector(delayChanged)
        for (tag, name) in [(2000, "2 秒"), (3000, "3 秒"), (5000, "5 秒")] {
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

        enabledCheckbox.target = self
        enabledCheckbox.action = #selector(enabledChanged)

        let settingsRow = makeRow([makeLabel("觸發延遲"), delayPopup, makeLabel("顯示時間"), displayPopup])

        let translateButton = NSButton(title: "立即翻譯目前選取", target: self, action: #selector(translateNow))
        translateButton.bezelStyle = .rounded
        translateButton.controlSize = .small
        let closeButton = NSButton(title: "關閉視窗", target: self, action: #selector(closeWindow))
        closeButton.bezelStyle = .rounded
        closeButton.controlSize = .small
        let buttonsRow = makeRow([translateButton, closeButton])

        let logsButton = NSButton(title: "開啟日誌", target: self, action: #selector(openLogs))
        logsButton.bezelStyle = .inline
        logsButton.font = .systemFont(ofSize: 11)
        logsButton.controlSize = .small
        let diagnosticsButton = NSButton(title: "執行診斷", target: self, action: #selector(runDiagnostics))
        diagnosticsButton.bezelStyle = .inline
        diagnosticsButton.font = .systemFont(ofSize: 11)
        diagnosticsButton.controlSize = .small
        let footer = makeRow([logsButton, diagnosticsButton])

        let stack = NSStackView(views: [
            title,
            subtitle,
            permissionTitle,
            permissionDetail,
            permissionButton,
            manualSettingsButton,
            aiTitle,
            providerRow,
            modelRow,
            urlRow,
            keyRow,
            keyLabel,
            saveAIButton,
            aiStatusLabel,
            enabledCheckbox,
            settingsRow,
            contextCheckbox,
            buttonsRow,
            footer
        ])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 7
        stack.edgeInsets = NSEdgeInsets(top: 18, left: 20, bottom: 18, right: 20)
        stack.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor)
        ])
    }

    private func makeLabel(_ text: String) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = .systemFont(ofSize: 12)
        return label
    }

    private func makeFieldLabel(_ text: String) -> NSTextField {
        let label = makeLabel(text)
        label.alignment = .right
        label.widthAnchor.constraint(equalToConstant: 58).isActive = true
        return label
    }

    private func makeRow(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.spacing = 7
        row.alignment = .centerY
        return row
    }

    private func loadAIFields() {
        let settings = store.value
        pendingKeyName = settings.apiKeyName
        modelField.stringValue = settings.model
        baseURLField.stringValue = settings.baseURL
        let index = Self.presets.firstIndex { $0.baseURL == settings.baseURL } ?? 3
        providerPopup.selectItem(at: index)
    }

    private func setStatus(_ text: String, error: Bool) {
        aiStatusLabel.stringValue = text
        aiStatusLabel.textColor = error ? .systemOrange : .secondaryLabelColor
    }

    @objc private func providerChanged() {
        let index = providerPopup.indexOfSelectedItem
        guard index >= 0, index < Self.presets.count else { return }
        let preset = Self.presets[index]
        guard !preset.baseURL.isEmpty else {
            setStatus("自訂模式：請自行輸入模型與 API URL。", error: false)
            return
        }
        baseURLField.stringValue = preset.baseURL
        modelField.stringValue = preset.model
        pendingKeyName = preset.keyName
        setStatus("已帶入 \(preset.title) 預設；記得按「儲存 AI 設定」。", error: false)
    }

    @objc private func saveAISettings() {
        let model = modelField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseURL = baseURLField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !model.isEmpty else {
            setStatus("請輸入模型名稱。", error: true)
            return
        }
        guard let url = URL(string: baseURL),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              url.host != nil else {
            setStatus("API URL 格式不正確（需 http/https）。", error: true)
            return
        }

        store.update { settings in
            settings.model = model
            settings.baseURL = baseURL
            if !pendingKeyName.isEmpty { settings.apiKeyName = pendingKeyName }
        }
        actions?.controlSettingsChanged()
        setStatus("已儲存模型：\(model)", error: false)
        refresh()
    }

    @objc private func saveKey() {
        let key = apiKeyField.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            setStatus("請先輸入 API Key。", error: true)
            return
        }
        guard KeychainKey.save(key) else {
            setStatus("Keychain 儲存失敗。", error: true)
            return
        }
        apiKeyField.stringValue = ""
        setStatus("API Key 已存入 Keychain。", error: false)
        refresh()
    }

    @objc private func clearKey() {
        guard KeychainKey.delete() else {
            setStatus("Keychain 清除失敗。", error: true)
            return
        }
        setStatus("已清除 Keychain 金鑰；會改用環境變數或 DSH 憑證。", error: false)
        refresh()
    }

    @objc private func openAccessibility() {
        actions?.controlRequestAccessibility()
    }

    @objc private func openAccessibilitySettings() {
        actions?.controlOpenAccessibilitySettings()
    }

    @objc private func translateNow() {
        actions?.controlTranslateNow()
    }

    @objc private func openLogs() {
        actions?.controlOpenLogs()
    }

    @objc private func runDiagnostics() {
        actions?.controlRunDiagnostics()
    }

    @objc private func closeWindow() {
        window?.close()
    }

    @objc private func delayChanged() {
        guard let tag = delayPopup.selectedItem?.tag else { return }
        store.update { $0.debounceMs = tag }
        actions?.controlSettingsChanged()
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

    @objc private func enabledChanged() {
        store.update { $0.enabled = enabledCheckbox.state == .on }
        actions?.controlSettingsChanged()
        refresh()
    }
}
