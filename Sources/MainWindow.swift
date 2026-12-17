import AppKit
import QuartzCore

final class MainWindowController: NSWindowController, NSWindowDelegate {
    private let store: SettingsStore
    weak var actions: AppWindowActions?

    private let statusLabel = NSTextField(labelWithString: "")
    private let toggle = ASwitch()
    private let scheduleLabel = NSTextField(labelWithString: "")
    private let aiValue = NSTextField(labelWithString: "")
    private let keyValue = NSTextField(labelWithString: "")
    private let permissionButton = NSButton(title: "", target: nil, action: nil)
    private var refreshTimer: Timer?
    private var appearanceWave: AppearanceWaveController?
    private weak var settingsController: SettingsWindowController?
    private var settingsDockView: NSView?
    private var settingsRailView: NSView?
    private var dockPhase: DockPhase = .collapsed
    private var settingsFieldsLoaded = false
    private var frameBeforeDock: NSRect?
    private var dockAnimationGeneration = 0

    private enum DockPhase {
        case collapsed
        case expanding
        case expanded
        case collapsing
    }

    private let mainContentSize = NSSize(width: 460, height: 360)
    private let settingsContentWidth: CGFloat = 640
    private let collapseRailWidth: CGFloat = 56
    private let dockedContentSize = NSSize(width: 1156, height: 560)

    init(store: SettingsStore) {
        self.store = store
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 360),
            styleMask: [.titled, .closable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        window.title = "PauseLens（單詞鏡）"
        window.isReleasedWhenClosed = false
        window.center()
        super.init(window: window)
        AictionaryTheme.styleWindow(window)
        window.delegate = self
        buildUI()
        appearanceWave = AppearanceWaveController(window: window)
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
        let wasDocked = dockPhase != .collapsed
        settingsController?.endDockSession()
        dockAnimationGeneration += 1
        if wasDocked, let frameBeforeDock {
            window?.setFrame(frameBeforeDock, display: false)
        }
        dockPhase = .collapsed
        frameBeforeDock = nil
        settingsFieldsLoaded = false
        settingsDockView?.isHidden = true
        settingsRailView?.isHidden = true
    }

    /// Embeds the settings content as a clipped second pane in this window.
    /// The window itself grows to the right; no second NSWindow or title bar
    /// is shown. `SettingsWindowController` continues to own all field state.
    func attachDockSettings(_ controller: SettingsWindowController) {
        guard settingsDockView == nil,
              let content = window?.contentView,
              let dockView = controller.makeDockContentView() else { return }
        settingsController = controller
        settingsDockView = dockView
        dockView.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(dockView)
        NSLayoutConstraint.activate([
            dockView.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: mainContentSize.width),
            dockView.topAnchor.constraint(equalTo: content.topAnchor),
            dockView.widthAnchor.constraint(equalToConstant: settingsContentWidth),
            dockView.heightAnchor.constraint(equalToConstant: dockedContentSize.height)
        ])

        // Reserve a narrow right-hand rail for the collapse button so it never
        // overlaps the settings fields. The whole rail is clipped when closed.
        let rail = NSView()
        rail.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(rail)
        let collapseButton = GlassCollapseButton()
        collapseButton.translatesAutoresizingMaskIntoConstraints = false
        collapseButton.onCollapse = { [weak self] in self?.collapseSettings() }
        rail.addSubview(collapseButton)
        NSLayoutConstraint.activate([
            rail.leadingAnchor.constraint(equalTo: dockView.trailingAnchor),
            rail.topAnchor.constraint(equalTo: content.topAnchor),
            rail.widthAnchor.constraint(equalToConstant: collapseRailWidth),
            rail.heightAnchor.constraint(equalToConstant: dockedContentSize.height),
            collapseButton.centerXAnchor.constraint(equalTo: rail.centerXAnchor),
            collapseButton.centerYAnchor.constraint(equalTo: rail.centerYAnchor),
            collapseButton.widthAnchor.constraint(equalToConstant: 48),
            collapseButton.heightAnchor.constraint(equalToConstant: 148)
        ])
        settingsRailView = rail
    }

    /// Expands the host window so the clipped settings pane slides into view.
    /// Calling this while already docked only switches tabs and brings the
    /// window forward; it never replays the animation or reloads unsaved text.
    func showSettingsDocked(tab: SettingsTab) {
        guard let window, let settingsController else { return }
        guard dockPhase != .collapsing else { return }
        if !window.isVisible {
            show()
        }
        let needsReload = !settingsFieldsLoaded
        settingsController.prepareForDock(tab: tab, reloadFields: needsReload)
        if needsReload { settingsFieldsLoaded = true }
        if dockPhase == .expanded || dockPhase == .expanding {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }

        settingsDockView?.isHidden = false
        settingsRailView?.isHidden = false
        frameBeforeDock = window.frame
        dockPhase = .expanding
        dockAnimationGeneration += 1
        let generation = dockAnimationGeneration
        let finalFrame = dockTargetFrame(from: window.frame)
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.32
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().setFrame(finalFrame, display: true)
        }, completionHandler: { [weak self] in
            guard let self, self.dockPhase == .expanding, self.dockAnimationGeneration == generation else { return }
            self.dockPhase = .expanded
            self.window?.makeKeyAndOrderFront(nil)
        })
    }

    /// Clicking the frosted-glass rail button retracts the settings pane behind
    /// the main pane. Only visibility changes here: this path deliberately does
    /// not call loadAIFields or loadRulesFields, so unsaved text survives both
    /// the collapse and a later re-expand.
    func collapseSettings(animated: Bool = true) {
        guard let window, dockPhase == .expanded else { return }
        dockPhase = .collapsing
        dockAnimationGeneration += 1
        let generation = dockAnimationGeneration
        let target = mainOnlyTargetFrame(from: window.frame)

        let finish: () -> Void = { [weak self] in
            guard let self, self.dockPhase == .collapsing, self.dockAnimationGeneration == generation else { return }
            self.settingsDockView?.isHidden = true
            self.settingsRailView?.isHidden = true
            self.settingsController?.endDockSession()
            self.window?.makeFirstResponder(nil)
            self.dockPhase = .collapsed
            self.frameBeforeDock = nil
            self.window?.makeKeyAndOrderFront(nil)
        }

        let reduceMotion = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        if !animated || reduceMotion {
            window.setFrame(target, display: true)
            finish()
            return
        }
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.32
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            window.animator().setFrame(target, display: true)
        }, completionHandler: finish)
    }

    /// Shrink to the main-only geometry while keeping the current left/top
    /// edge. Keeping the edge avoids the main window jumping back to the
    /// centre when the user clicks 收回; the window remains on its screen.
    private func mainOnlyTargetFrame(from current: NSRect) -> NSRect {
        guard let window, let contentView = window.contentView else { return current }
        let chromeHeight = max(0, current.height - contentView.bounds.height)
        let height = mainContentSize.height + chromeHeight
        return NSRect(x: current.minX, y: current.maxY - height,
                      width: mainContentSize.width, height: height)
    }

    /// The current window is centred. A centred 460pt main window plus a
    /// 640pt dock does not fit on the 1470pt visible screen, so move the host
    /// left just enough and let its height grow to the settings pane.
    private func dockTargetFrame(from current: NSRect) -> NSRect {
        guard let window, let contentView = window.contentView else { return current }
        let chromeHeight = max(0, current.height - contentView.bounds.height)
        let width = dockedContentSize.width
        let height = dockedContentSize.height + chromeHeight
        let visible = (window.screen ?? NSScreen.main)?.visibleFrame
            ?? NSRect(x: 0, y: 0, width: 1600, height: 900)
        let margin: CGFloat = 12
        let x = max(visible.minX + margin, min(current.minX, visible.maxX - margin - width))
        var y = current.maxY - height
        y = min(y, visible.maxY - margin - height)
        y = max(y, visible.minY + margin)
        return NSRect(x: x, y: y, width: width, height: height)
    }

    func refresh() {
        let settings = store.value
        toggle.state = settings.enabled ? .on : .off
        let triggerText = settings.debounceMs == 0
            ? "無延遲觸發"
            : "停手 \(settings.debounceMs / 1000) 秒觸發"
        scheduleLabel.stringValue = "\(triggerText) · 顯示 \(settings.displayMs / 1000) 秒"

        statusLabel.stringValue = settings.enabled ? "● 已啟用" : "● 已暫停"
        statusLabel.textColor = settings.enabled ? AictionaryTheme.foreground : AictionaryTheme.muted

        aiValue.stringValue = "\(Providers.displayName(for: settings.baseURL)) · \(settings.model)"
        let keySource = Credentials.source(named: settings.apiKeyName)
        keyValue.stringValue = keySource.label(for: settings.apiKeyName)

        let trusted = AXIsProcessTrusted()
        permissionButton.attributedTitle = NSAttributedString(
            string: trusted ? "● 輔助使用已授權" : "● 需要輔助使用權限 ›",
            attributes: [
                .font: AictionaryTheme.font(10.5, weight: .medium),
                .foregroundColor: trusted ? AictionaryTheme.foreground : AictionaryTheme.muted
            ]
        )
    }

    private func buildUI() {
        guard let window, let content = window.contentView else { return }
        content.wantsLayer = true
        content.layer?.masksToBounds = true

        let icon = AInvertedView()
        icon.translatesAutoresizingMaskIntoConstraints = false
        NSLayoutConstraint.activate([
            icon.widthAnchor.constraint(equalToConstant: 44),
            icon.heightAnchor.constraint(equalToConstant: 44)
        ])
        let iconLabel = NSTextField(labelWithString: "譯")
        iconLabel.font = AictionaryTheme.font(23, weight: .bold)
        iconLabel.textColor = AictionaryTheme.background
        iconLabel.alignment = .center
        iconLabel.translatesAutoresizingMaskIntoConstraints = false
        icon.addSubview(iconLabel)
        NSLayoutConstraint.activate([
            iconLabel.centerXAnchor.constraint(equalTo: icon.centerXAnchor),
            iconLabel.centerYAnchor.constraint(equalTo: icon.centerYAnchor)
        ])

        let title = NSTextField(labelWithString: "PauseLens")
        title.font = AictionaryTheme.font(24, weight: .bold)
        title.textColor = AictionaryTheme.foreground
        let subtitle = NSTextField(labelWithString: "選字翻譯 · 任何 App")
        subtitle.font = AictionaryTheme.font(11)
        subtitle.textColor = AictionaryTheme.muted
        let titleStack = UIComponents.column([title, subtitle], spacing: 2)

        statusLabel.font = AictionaryTheme.mono(10.5, weight: .medium)
        statusLabel.alignment = .right
        statusLabel.heightAnchor.constraint(equalToConstant: 20).isActive = true

        let header = UIComponents.row([icon, titleStack, UIComponents.spacer(), statusLabel], spacing: 12)
        header.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let hero = UIComponents.wrappingLabel(
            "選取任何 App、任何視窗的文字，停手 3 秒（可調 2 秒／無延遲），左上角立即顯示翻譯。",
            size: 14.5,
            color: AictionaryTheme.muted,
            width: 412
        )

        let toggleTitle = NSTextField(labelWithString: "自動翻譯")
        toggleTitle.font = AictionaryTheme.font(18, weight: .semibold)
        toggleTitle.textColor = AictionaryTheme.foreground
        scheduleLabel.font = AictionaryTheme.font(11)
        scheduleLabel.textColor = AictionaryTheme.muted
        let toggleStack = UIComponents.column([toggleTitle, scheduleLabel], spacing: 3)
        toggle.target = self
        toggle.action = #selector(toggleChanged)
        let cardContent = UIComponents.row([toggleStack, UIComponents.spacer(), toggle], spacing: 12)
        let toggleCard = UIComponents.card(cardContent, width: 412)

        let aiLabel = NSTextField(labelWithString: "AI")
        aiLabel.font = AictionaryTheme.mono(9.5)
        aiLabel.textColor = AictionaryTheme.muted
        aiLabel.widthAnchor.constraint(equalToConstant: 24).isActive = true
        aiValue.font = AictionaryTheme.font(14, weight: .medium)
        aiValue.textColor = AictionaryTheme.foreground
        aiValue.lineBreakMode = .byTruncatingTail
        let changeButton = UIComponents.link("變更 ›", color: AictionaryTheme.foreground, target: self, action: #selector(openAISettings))
        let aiRow = UIComponents.row([aiLabel, aiValue, UIComponents.spacer(), changeButton], spacing: 8)
        aiRow.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let keyLabel = NSTextField(labelWithString: "金鑰")
        keyLabel.font = AictionaryTheme.mono(9.5)
        keyLabel.textColor = AictionaryTheme.muted
        keyLabel.widthAnchor.constraint(equalToConstant: 24).isActive = true
        keyValue.font = AictionaryTheme.font(13)
        keyValue.textColor = AictionaryTheme.muted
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
        let logsButton = UIComponents.link("日誌", color: AictionaryTheme.muted, target: self, action: #selector(openLogs))
        let footer = UIComponents.row([permissionButton, UIComponents.spacer(), logsButton], spacing: 8)
        footer.widthAnchor.constraint(equalToConstant: 412).isActive = true

        let root = UIComponents.column(
            [header, hero, toggleCard, aiRow, keyRow, actionsRow, footer],
            spacing: 13
        )
        root.translatesAutoresizingMaskIntoConstraints = false

        // Keep the main page at its original 460pt geometry while the host
        // window can grow to the right to expose the settings pane.
        let mainContainer = NSView()
        mainContainer.translatesAutoresizingMaskIntoConstraints = false
        content.addSubview(mainContainer)
        mainContainer.addSubview(root)
        NSLayoutConstraint.activate([
            mainContainer.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            mainContainer.topAnchor.constraint(equalTo: content.topAnchor),
            mainContainer.widthAnchor.constraint(equalToConstant: mainContentSize.width),
            mainContainer.heightAnchor.constraint(equalToConstant: mainContentSize.height),
            root.leadingAnchor.constraint(equalTo: mainContainer.leadingAnchor, constant: 24),
            root.trailingAnchor.constraint(equalTo: mainContainer.trailingAnchor, constant: -24),
            root.topAnchor.constraint(equalTo: mainContainer.topAnchor, constant: 22)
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
