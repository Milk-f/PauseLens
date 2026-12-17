import AppKit

/// A frosted-glass collapse control. The visual is native AppKit material
/// (blur + translucency), with a thin specular border and a vertical 收回
/// label; the button remains keyboard and VoiceOver accessible.
final class GlassCollapseButton: NSButton {
    var onCollapse: (() -> Void)?

    private let glass = NSVisualEffectView()
    private let glaze = NSView()
    private let chevronLabel = NSTextField(labelWithString: "‹")
    private let titleLabel = NSTextField(labelWithString: "收回")
    private var hovered = false
    private var pressed = false
    private var tracking: NSTrackingArea?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        title = ""
        isBordered = false
        setButtonType(.momentaryChange)
        focusRingType = .none
        target = self
        action = #selector(fire)
        wantsLayer = true
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = 0.22
        layer?.shadowRadius = 12
        layer?.shadowOffset = CGSize(width: 0, height: -3)

        glass.material = .popover
        glass.blendingMode = .withinWindow
        glass.state = .active
        glass.wantsLayer = true
        glass.layer?.cornerRadius = 24
        glass.layer?.masksToBounds = true
        glass.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glass)

        glaze.wantsLayer = true
        glaze.layer?.cornerRadius = 24
        glaze.layer?.masksToBounds = true
        glaze.translatesAutoresizingMaskIntoConstraints = false
        addSubview(glaze)

        chevronLabel.font = AictionaryTheme.font(18, weight: .semibold)
        chevronLabel.alignment = .center
        chevronLabel.isEditable = false
        chevronLabel.isSelectable = false
        chevronLabel.drawsBackground = false
        chevronLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(chevronLabel)

        titleLabel.font = AictionaryTheme.font(15, weight: .semibold)
        titleLabel.alignment = .center
        titleLabel.isEditable = false
        titleLabel.isSelectable = false
        titleLabel.drawsBackground = false
        titleLabel.translatesAutoresizingMaskIntoConstraints = false
        addSubview(titleLabel)

        NSLayoutConstraint.activate([
            glass.leadingAnchor.constraint(equalTo: leadingAnchor),
            glass.trailingAnchor.constraint(equalTo: trailingAnchor),
            glass.topAnchor.constraint(equalTo: topAnchor),
            glass.bottomAnchor.constraint(equalTo: bottomAnchor),
            glaze.leadingAnchor.constraint(equalTo: leadingAnchor),
            glaze.trailingAnchor.constraint(equalTo: trailingAnchor),
            glaze.topAnchor.constraint(equalTo: topAnchor),
            glaze.bottomAnchor.constraint(equalTo: bottomAnchor),
            chevronLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            chevronLabel.topAnchor.constraint(equalTo: topAnchor, constant: 24),
            titleLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            titleLabel.centerYAnchor.constraint(equalTo: centerYAnchor, constant: 16)
        ])

        setAccessibilityRole(.button)
        setAccessibilityLabel("收回設定")
        setAccessibilityHelp("收起設定面板")
        updateColors()
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// The material/label subviews must not intercept the button's tracking.
    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(point) ? self : nil
    }

    @objc private func fire() {
        guard isEnabled else { return }
        onCollapse?()
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let tracking { removeTrackingArea(tracking) }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        tracking = area
    }

    override func mouseEntered(with event: NSEvent) {
        hovered = true
        updateColors()
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        updateColors()
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        pressed = true
        updateColors()
        displayIfNeeded()
        super.mouseDown(with: event)
        pressed = false
        updateColors()
    }

    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder()
        updateColors()
        return result
    }

    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        updateColors()
        return result
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
    }

    private func updateColors() {
        let p = AictionaryTheme.palette(for: effectiveAppearance)
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        glass.material = isDark ? .hudWindow : .popover
        let base: CGFloat = isDark ? 0.10 : 0.40
        let alpha = min(0.85, base + (hovered ? 0.08 : 0) + (pressed ? 0.08 : 0))
        glaze.layer?.backgroundColor = NSColor.white.withAlphaComponent(alpha).cgColor
        glaze.layer?.borderColor = NSColor.white.withAlphaComponent(isDark ? 0.38 : 0.92).cgColor
        glaze.layer?.borderWidth = (window?.firstResponder === self) ? 2 : 1
        chevronLabel.textColor = p.foreground
        titleLabel.textColor = p.foreground
    }
}
