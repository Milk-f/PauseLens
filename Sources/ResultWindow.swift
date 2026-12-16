import AppKit

final class ResultPanel: NSPanel {
    var onEscape: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }
}

final class ResultWindowController: NSWindowController {
    private let panel: ResultPanel
    private let directionLabel = NSTextField(labelWithString: "")
    private let sourceLabel = NSTextField(wrappingLabelWithString: "")
    private var textView: NSTextView!
    private let copyButton = AButton(title: "複製全文", target: nil, action: nil, kind: .primary)
    private let pinButton = AButton(title: "釘住", target: nil, action: nil, kind: .secondary)
    private let closeButton = AButton(title: "關閉", target: nil, action: nil, kind: .secondary)

    private(set) var content: CardContent?
    private(set) var isPinned = false
    var onPinToggle: ((Bool) -> Void)?
    var onEscape: (() -> Void)?

    init() {
        panel = ResultPanel(
            contentRect: NSRect(x: 0, y: 0, width: 620, height: 460),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        super.init(window: panel)
        AictionaryTheme.styleWindow(panel)
        panel.title = "完整譯文"
        panel.backgroundColor = AictionaryTheme.background
        panel.isOpaque = true
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.onEscape = { [weak self] in
            guard let self else { return }
            if let handler = self.onEscape {
                handler()
            } else {
                self.closePanel()
            }
        }
        buildUI()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func buildUI() {
        guard let contentView = panel.contentView else { return }

        directionLabel.font = AictionaryTheme.font(18, weight: .semibold)
        directionLabel.textColor = AictionaryTheme.foreground
        sourceLabel.font = AictionaryTheme.mono(10, weight: .medium)
        sourceLabel.textColor = AictionaryTheme.muted
        sourceLabel.lineBreakMode = .byTruncatingTail
        sourceLabel.maximumNumberOfLines = 2
        sourceLabel.cell?.truncatesLastVisibleLine = true

        let header = NSStackView(views: [directionLabel, sourceLabel])
        header.orientation = .vertical
        header.alignment = .leading
        header.spacing = 4
        header.translatesAutoresizingMaskIntoConstraints = false

        let scroll = NSTextView.scrollableTextView()
        scroll.translatesAutoresizingMaskIntoConstraints = false
        scroll.hasVerticalScroller = true
        scroll.drawsBackground = true
        scroll.backgroundColor = AictionaryTheme.background
        scroll.borderType = .noBorder
        if let tv = scroll.documentView as? NSTextView {
            tv.isEditable = false
            tv.isSelectable = true
            tv.drawsBackground = true
            tv.backgroundColor = AictionaryTheme.background
            tv.font = AictionaryTheme.font(15)
            tv.textColor = AictionaryTheme.foreground
            tv.textContainerInset = NSSize(width: 10, height: 10)
            tv.minSize = NSSize(width: 0, height: 0)
            tv.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
            tv.isVerticallyResizable = true
            tv.autoresizingMask = [.width]
            textView = tv
        }

        copyButton.target = self
        copyButton.action = #selector(copyAll)
        pinButton.target = self
        pinButton.action = #selector(togglePin)
        closeButton.target = self
        closeButton.action = #selector(closePanel)

        let buttons = NSStackView(views: [copyButton, pinButton, closeButton])
        buttons.orientation = .horizontal
        buttons.spacing = 8
        buttons.translatesAutoresizingMaskIntoConstraints = false

        contentView.addSubview(header)
        contentView.addSubview(scroll)
        contentView.addSubview(buttons)

        NSLayoutConstraint.activate([
            header.topAnchor.constraint(equalTo: contentView.topAnchor, constant: 16),
            header.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            header.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),

            scroll.topAnchor.constraint(equalTo: header.bottomAnchor, constant: 10),
            scroll.leadingAnchor.constraint(equalTo: contentView.leadingAnchor, constant: 16),
            scroll.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            scroll.bottomAnchor.constraint(equalTo: buttons.topAnchor, constant: -10),

            buttons.trailingAnchor.constraint(equalTo: contentView.trailingAnchor, constant: -16),
            buttons.bottomAnchor.constraint(equalTo: contentView.bottomAnchor, constant: -14),
            buttons.heightAnchor.constraint(equalToConstant: 34)
        ])
    }

    func show(content: CardContent, pinned: Bool) {
        self.content = content
        directionLabel.stringValue = content.direction
        sourceLabel.stringValue = content.source
        // 全文視窗顯示 result（含「已截斷」提示）；複製仍用 copyText（乾淨譯文）。
        textView.string = content.result
        textView.scrollRangeToVisible(NSRange(location: 0, length: 0))
        setPinned(pinned)

        if !panel.isVisible {
            panel.center()
        }
        // 不啟動 App、不搶焦點；使用者點視窗後才成為 key window。
        panel.orderFrontRegardless()
    }

    func setPinned(_ value: Bool) {
        isPinned = value
        pinButton.title = value ? "取消釘住" : "釘住"
    }

    @objc private func copyAll() {
        guard let content else { return }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(content.copyText, forType: .string)
        copyButton.title = "已複製"
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { [weak self] in
            self?.copyButton.title = "複製全文"
        }
    }

    @objc private func togglePin() {
        setPinned(!isPinned)
        onPinToggle?(isPinned)
    }

    @objc func closePanel() {
        panel.orderOut(nil)
    }
}
