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
    private let topHighlightLayer = CALayer()
    private let bottomShadowLayer = CALayer()
    private var hovered = false
    private var pressed = false
    private var tracking: NSTrackingArea?
    private var accessibilityObserver: NSObjectProtocol?

    /// Last applied overlay alpha / title color, kept read-only for appearance
    /// diagnostics (Light: 0.35–0.50 + dark ink; Dark: 0.10–0.18 + light ink).
    private(set) var currentOverlayAlpha: CGFloat = 0
    private(set) var currentTitleColor: NSColor = .labelColor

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

        // Inner top highlight and bottom shadow are 1pt layers clipped by the
        // rounded glaze. They must not intercept mouse events (CALayers don't).
        topHighlightLayer.cornerRadius = 0
        bottomShadowLayer.cornerRadius = 0
        glaze.layer?.addSublayer(topHighlightLayer)
        glaze.layer?.addSublayer(bottomShadowLayer)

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
        accessibilityObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification,
            object: nil, queue: .main
        ) { [weak self] _ in
            self?.updateColors()
        }
        updateColors()
    }

    deinit {
        if let accessibilityObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(accessibilityObserver)
        }
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    /// `hitTest(_:)` receives a point in the *superview's* coordinate space.
    /// The previous implementation compared it with local `bounds`, so most of
    /// the real button area (which sits at y=206…354 inside the rail) was
    /// rejected and clicks fell through the transparent rail. Convert the
    /// point into this view's coordinates before testing.
    override func hitTest(_ point: NSPoint) -> NSView? {
        guard !isHidden else { return nil }
        let localPoint = superview.map { convert(point, from: $0) } ?? point
        return bounds.contains(localPoint) ? self : nil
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

    override func layout() {
        super.layout()
        let bounds = glaze.bounds
        topHighlightLayer.frame = CGRect(x: 0, y: max(0, bounds.height - 1), width: bounds.width, height: 1)
        bottomShadowLayer.frame = CGRect(x: 0, y: 0, width: bounds.width, height: 1)
        layer?.shadowPath = CGPath(
            roundedRect: bounds,
            cornerWidth: 24, cornerHeight: 24, transform: nil
        )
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

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateColors()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        updateColors()
        needsDisplay = true
        glass.needsDisplay = true
        glaze.needsDisplay = true
    }

    private func updateColors() {
        let p = AictionaryTheme.palette(for: effectiveAppearance)
        let isDark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let reduceTransparency = NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency
        let increaseContrast = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        glass.material = isDark ? .hudWindow : .popover
        glass.isHidden = reduceTransparency

        // Spec: Light white overlay 0.35–0.50, Dark white overlay 0.10–0.18.
        // Hover/pressed may only move inside those bounds; never overflow.
        let base: CGFloat = isDark ? 0.14 : 0.42
        let hoverDelta: CGFloat = isDark ? 0.03 : 0.04
        let pressDelta: CGFloat = isDark ? 0.04 : 0.06
        let minAlpha: CGFloat = isDark ? 0.10 : 0.35
        let maxAlpha: CGFloat = isDark ? 0.18 : 0.50
        let rawAlpha = base + (hovered ? hoverDelta : 0) + (pressed ? pressDelta : 0)
        let alpha = min(maxAlpha, max(minAlpha, rawAlpha))

        currentOverlayAlpha = reduceTransparency ? 1.0 : alpha
        currentTitleColor = p.foreground
        if reduceTransparency {
            // Accessibility fallback: no translucent material; solid themed
            // surface with an explicit border.
            glaze.layer?.backgroundColor = p.panel.cgColor
            glaze.layer?.borderColor = p.foreground.withAlphaComponent(0.75).cgColor
            glaze.layer?.borderWidth = increaseContrast ? 1.5 : 1
        } else {
            glaze.layer?.backgroundColor = NSColor.white.withAlphaComponent(alpha).cgColor
            glaze.layer?.borderColor = NSColor.white.withAlphaComponent(
                increaseContrast ? (isDark ? 0.65 : 0.95) : (isDark ? 0.38 : 0.92)
            ).cgColor
            glaze.layer?.borderWidth = (window?.firstResponder === self) ? 2 : (increaseContrast ? 1.5 : 1)
        }

        // 1pt inner top highlight + bottom shadow.
        topHighlightLayer.backgroundColor = NSColor.white.withAlphaComponent(isDark ? 0.18 : 0.68).cgColor
        bottomShadowLayer.backgroundColor = NSColor.black.withAlphaComponent(isDark ? 0.18 : 0.05).cgColor

        // Outer shadow: Light 0.16 / 20 / y+6; Dark 0.30 / 24 / y+8.
        layer?.shadowColor = NSColor.black.cgColor
        layer?.shadowOpacity = reduceTransparency ? (isDark ? 0.18 : 0.10) : (isDark ? 0.30 : 0.16)
        layer?.shadowRadius = isDark ? 24 : 20
        layer?.shadowOffset = CGSize(width: 0, height: isDark ? -8 : -6)

        chevronLabel.textColor = p.foreground
        titleLabel.textColor = p.foreground
        needsLayout = true
    }
}
