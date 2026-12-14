import AppKit

final class MainWindowController: NSWindowController, NSWindowDelegate {
    private let store: SettingsStore
    weak var actions: AppWindowActions?

    private let statusLabel = NSTextField(labelWithString: "")
    private let toggle = NSSwitch()
    private let scheduleLabel = NSTextField(labelWithString: "")
    private let aiValue = NSTextField(labelWithString: "")
    private let keyValue = NSTextField(labelWithString: "")
    private let permissionButton = NSButton(title: "", target: nil, action: nil)
    private var refreshTimer: Timer?

    init(store: SettingsStore) {
        self.store = store
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 350),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "PauseLens（單詞鏡）"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        window.delegate = self
        buildUI()
        refresh()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func show() {
        refresh()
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
        let settings = store.value
        toggle.state = settings.enabled ? .on : .off
        scheduleLabel.stringValue = "停手 \(settings.debounceMs / 1000) 秒觸發 · 顯示 \(settings.displayMs / 1000) 秒"

        let statusColor = settings.enabled ? NSColor.systemGreen : NSColor.systemOrange
        statusLabel.stringValue = settings.enabled ? "  ● 已啟用  " : "  ● 已暫停  "
        statusLabel.textColor = statusColor
        statusLabel.layer?.backgroundColor = statusColor.withAlphaComponent(0.12).cgColor

        aiValue.stringValue = "\(Providers.displayName(for: settings.baseURL)) · \(settings.model)"
        let keySource = Credentials.source(named: settings.apiKeyName)
        keyValue.stringValue = keySource.label(for: settings.apiKeyName)

        let trusted = AXIsProcessTrusted()
        permissionButton.attributedTitle = NSAttributedString(
            string: trusted ? "● 輔助使用已授權" : "● 需要輔助使用權限 ›",
            attributes: [
                .font: NSFont.systemFont(ofSize: 10.5, weight: .medium),
                .foregroundColor: trusted ? NSColor.systemGreen : NSColor.systemOrange
            ]
        )
    }

    private func buildUI() {
        guard let window, let content = window.contentView else { return }
        content.wantsLayer = true

        let icon = NSView()
        icon.wantsLayer = true
        icon.layer?.backgroundColor = NSColor(calibratedRed: 0.09, green: 0.20, blue: 0.30, alpha: 1).cgColor
        icon.layer?.cornerRadius = 11
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 44),
            icon.heightAnchor.constraint(equalToConstant: 44)
        ])
        let iconLabel = NSTextField(labelWithString: "譯")
        iconLabel.font = .systemFont(ofSize: 23, weight: .bold)
        iconLabel.textColor = .white
        iconLabel.alignment = .center
        iconLabel.translatesAutoresizingMaskIntoConstraints = false
        icon.addSubview(iconLabel)
        NSLayoutConstraint.activate([
            iconLabel.centerXAnchor.constraint(equalTo: icon.centerXAnchor),
            iconLabel.centerYAnchor.constraint(equalTo: icon.centerYAnchor)
        ])

        let title = NSTextField(labelWithString: "PauseLens")
        title.font = .systemFont(ofSize: 21, weight: .bold)
        let subtitle = NSTextField(labelWithString: "選字翻譯 · 任何 App")
        subtitle.font = .systemFont(ofSize: 11)
        subtitle.textColor = .secondaryLabelColor
        let titleStack = UIComponents.column([title, subtitle], spacing: 1)

        statusLabel.font = .systemFont(ofSize: 11, weight: .semibold)
        statusLabel.alignment = .center
        statusLabel.wantsLayer = true
        statusLabel.layer?.cornerRadius = 9
        statusLabel.layer?.masksToBounds = true
        statusLabel.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let header = UIComponents.row([icon, titleStack, UIComponents.spacer(), statusLabel], spacing: 12)
        header.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let hero = UIComponents.wrappingLabel(
            "選取任何 App、任何視窗的文字，停手 3 秒（可調 2 秒），左上角立即顯示翻譯。",
            size: 13,
            color: .secondaryLabelColor,
            width: 412
        )

        let toggleTitle = NSTextField(labelWithString: "自動翻譯")
        toggleTitle.font = .systemFont(ofSize: 13, weight: .semibold)
        let toggleStack = UIComponents.column([toggleTitle, scheduleLabel], spacing: 3)
        toggle.target = self
        toggle.action = #selector(toggleChanged)
        let cardContent = UIComponents.row([toggleStack, UIComponents.spacer(), toggle], spacing: 12)
        let toggleCard = UIComponents.card(cardContent, width: 412)

        let aiLabel = NSTextField(labelWithString: "AI")
        aiLabel.font = .systemFont(ofSize: 11)
        aiLabel.textColor = .tertiaryLabelColor
        aiLabel.widthAnchor.constraint(equalToConstant: 24).isActive = true
        aiValue.font = .systemFont(ofSize: 12.5, weight: .medium)
        aiValue.lineBreakMode = .byTruncatingTail
        let changeButton = UIComponents.link("變更 ›", color: .controlAccentColor, target: self, action: #selector(openAISettings))
        let aiRow = UIComponents.row([aiLabel, aiValue, UIComponents.spacer(), changeButton], spacing: 8)
        aiRow.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let keyLabel = NSTextField(labelWithString: "金鑰")
        keyLabel.font = .systemFont(ofSize: 11)
        keyLabel.textColor = .tertiaryLabelColor
        keyLabel.widthAnchor.constraint(equalToConstant: 24).isActive = true
        keyValue.font = .systemFont(ofSize: 11.5)
        keyValue.textColor = .secondaryLabelColor
        keyValue.lineBreakMode = .byTruncatingTail
        let keyRow = UIComponents.row([keyLabel, keyValue, UIComponents.spacer()], spacing: 8)
        keyRow.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let translateButton = UIComponents.button("翻譯目前選取", target: self, action: #selector(translateNow), primary: true)
        let settingsButton = UIComponents.button("設定…", target: self, action: #selector(openSettings))
        let actionsRow = UIComponents.row([translateButton, settingsButton, UIComponents.spacer()], spacing: 9)
        actionsRow.widthAnchor.constraint(equalToConstant: 412).isActive = true

        permissionButton.target = self
        permissionButton.action = #selector(permissionAction)
        permissionButton.isBordered = false
        let logsButton = UIComponents.link("日誌", target: self, action: #selector(openLogs))
        let footer = UIComponents.row([permissionButton, UIComponents.spacer(), logsButton], spacing: 8)
        footer.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let root = UIComponents.column(
            [header, hero, toggleCard, aiRow, keyRow, actionsRow, footer],
            spacing: 14
        )
        root.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(root)
        NSLayoutConstraint.activate([
            root.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            root.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
            root.topAnchor.constraint(equalTo: content.topAnchor, constant: 22)
        ])
    }

    @objc private func toggleChanged() {
        store.update { $0.enabled = toggle.state == .on }
        actions?.settingsChanged()
        refresh()
    }

    @objc private func translateNow() {
        actions?.translateCurrentSelection()
    }

    @objc private func openSettings() {
        actions?.showSettings(tab: .general)
    }

    @objc private func openAISettings() {
        actions?.showSettings(tab: .ai)
    }

    @objc private func permissionAction() {
        actions?.showSettings(tab: .permission)
    }

    @objc private func openLogs() {
        actions?.openLogs()
    }
}
