import AppKit

/// Version 06 "Aictionary" visual language: near-black canvas, white type,
/// hairline rules, square geometry, no gradients. Light appearance keeps the
/// same monochrome editorial rules on a warm paper surface so the app's
/// existing light/dark behavior is preserved.
enum AictionaryTheme {
    struct Palette {
        let background: NSColor
        let panel: NSColor
        let panel2: NSColor
        let foreground: NSColor
        let muted: NSColor
        let dim: NSColor
        let line: NSColor
        let line2: NSColor
        let hover: NSColor
        let active: NSColor
    }

    static let dark = Palette(
        background: NSColor(srgbRed: 0.039, green: 0.039, blue: 0.039, alpha: 1), // #0A0A0A
        panel: NSColor(srgbRed: 0.067, green: 0.067, blue: 0.067, alpha: 1),      // #111111
        panel2: NSColor(srgbRed: 0.090, green: 0.090, blue: 0.090, alpha: 1),     // #171717
        foreground: NSColor(srgbRed: 0.980, green: 0.980, blue: 0.980, alpha: 1), // #FAFAFA
        muted: NSColor(srgbRed: 0.639, green: 0.639, blue: 0.639, alpha: 1),      // #A3A3A3
        dim: NSColor(srgbRed: 0.451, green: 0.451, blue: 0.451, alpha: 1),        // #737373
        line: NSColor(srgbRed: 0.149, green: 0.149, blue: 0.149, alpha: 1),       // #262626
        line2: NSColor(srgbRed: 0.220, green: 0.220, blue: 0.220, alpha: 1),      // #383838
        hover: NSColor(srgbRed: 0.118, green: 0.118, blue: 0.118, alpha: 1),      // #1E1E1E
        active: NSColor(srgbRed: 0.149, green: 0.149, blue: 0.149, alpha: 1)      // #262626
    )

    static let light = Palette(
        background: NSColor(srgbRed: 0.969, green: 0.961, blue: 0.941, alpha: 1), // #F7F5F0
        panel: NSColor(srgbRed: 0.941, green: 0.929, blue: 0.902, alpha: 1),      // #F0EDE6
        panel2: NSColor(srgbRed: 0.910, green: 0.894, blue: 0.863, alpha: 1),     // #E8E4DC
        foreground: NSColor(srgbRed: 0.078, green: 0.078, blue: 0.078, alpha: 1), // #141414
        muted: NSColor(srgbRed: 0.365, green: 0.365, blue: 0.365, alpha: 1),      // #5D5D5D
        dim: NSColor(srgbRed: 0.514, green: 0.514, blue: 0.514, alpha: 1),        // #838383
        line: NSColor(srgbRed: 0.851, green: 0.835, blue: 0.800, alpha: 1),       // #D9D5CC
        line2: NSColor(srgbRed: 0.769, green: 0.749, blue: 0.710, alpha: 1),      // #C4BFB5
        hover: NSColor(srgbRed: 0.914, green: 0.898, blue: 0.867, alpha: 1),      // #E9E5DD
        active: NSColor(srgbRed: 0.871, green: 0.851, blue: 0.816, alpha: 1)      // #DED9D0
    )

    static func palette(for appearance: NSAppearance) -> Palette {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light
    }

    private static func dynamic(_ keyPath: KeyPath<Palette, NSColor>) -> NSColor {
        NSColor(name: nil, dynamicProvider: { appearance in
            palette(for: appearance)[keyPath: keyPath]
        })
    }

    static let background = dynamic(\.background)
    static let panel = dynamic(\.panel)
    static let panel2 = dynamic(\.panel2)
    static let foreground = dynamic(\.foreground)
    static let muted = dynamic(\.muted)
    static let dim = dynamic(\.dim)
    static let line = dynamic(\.line)
    static let line2 = dynamic(\.line2)

    static func color(_ color: NSColor, for appearance: NSAppearance) -> CGColor {
        var result: CGColor = color.cgColor
        appearance.performAsCurrentDrawingAppearance {
            result = (color.usingColorSpace(.sRGB) ?? color).cgColor
        }
        return result
    }

    static func font(_ size: CGFloat, weight: NSFont.Weight = .regular) -> NSFont {
        .systemFont(ofSize: size, weight: weight)
    }

    static func mono(_ size: CGFloat, weight: NSFont.Weight = .medium) -> NSFont {
        .monospacedSystemFont(ofSize: size, weight: weight)
    }

    /// A dictionary-style title bar: transparent, no title text, hairline-free.
    static func styleWindow(_ window: NSWindow) {
        window.backgroundColor = background
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        window.titlebarSeparatorStyle = .none
    }

    static func stylePopup(_ popup: NSPopUpButton) {
        popup.bezelStyle = .regularSquare
        popup.controlSize = .regular
        popup.font = font(12.5)
        popup.focusRingType = .none
    }

    static func styleCheckbox(_ button: NSButton) {
        button.font = font(12.5)
        button.contentTintColor = foreground
    }
}

/// Square, hairline button with the reference's monochrome states:
/// invert on hover, settle on press, dim when disabled, invert focus ring.
final class AButton: NSButton {
    enum Kind {
        case primary
        case secondary
        case tab
        case tabActive
    }

    var kind: Kind = .secondary {
        didSet { needsDisplay = true; invalidateIntrinsicContentSize() }
    }
    private var hovered = false
    private var pressed = false
    private var tracking: NSTrackingArea?

    convenience init(title: String, target: AnyObject?, action: Selector?, kind: Kind = .secondary) {
        self.init(frame: .zero)
        self.title = title
        self.target = target
        self.action = action
        self.kind = kind
    }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    private func setup() {
        isBordered = false
        focusRingType = .none
        setButtonType(.momentaryChange)
        wantsLayer = false
    }

    override var title: String {
        didSet {
            needsDisplay = true
            invalidateIntrinsicContentSize()
        }
    }

    override var isEnabled: Bool {
        didSet { needsDisplay = true }
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    private var titleFont: NSFont {
        switch kind {
        case .primary: return AictionaryTheme.font(12.5, weight: .semibold)
        case .secondary: return AictionaryTheme.font(12.5, weight: .medium)
        case .tab: return AictionaryTheme.font(13, weight: .medium)
        case .tabActive: return AictionaryTheme.font(13, weight: .semibold)
        }
    }

    private var isTab: Bool { kind == .tab || kind == .tabActive }

    override var intrinsicContentSize: NSSize {
        let attributes: [NSAttributedString.Key: Any] = [.font: titleFont]
        let text = (title as NSString).size(withAttributes: attributes)
        return NSSize(width: ceil(text.width) + (isTab ? 26 : 38), height: isTab ? 38 : 34)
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
        needsDisplay = true
    }

    override func mouseExited(with event: NSEvent) {
        hovered = false
        needsDisplay = true
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        pressed = true
        needsDisplay = true
        displayIfNeeded()
        super.mouseDown(with: event)
        pressed = false
        needsDisplay = true
    }

    override func becomeFirstResponder() -> Bool {
        let result = super.becomeFirstResponder()
        needsDisplay = true
        return result
    }

    override func resignFirstResponder() -> Bool {
        let result = super.resignFirstResponder()
        needsDisplay = true
        return result
    }

    override func draw(_ dirtyRect: NSRect) {
        let p = AictionaryTheme.palette(for: effectiveAppearance)
        let focused = window?.firstResponder === self

        var fill: NSColor
        var border: NSColor
        var ink: NSColor
        switch kind {
        case .primary:
            fill = p.foreground
            border = p.foreground
            ink = p.background
        case .secondary:
            fill = hovered || pressed ? (pressed ? p.active : p.hover) : p.background
            border = focused || hovered || pressed ? p.foreground : p.line2
            ink = p.foreground
        case .tab, .tabActive:
            fill = hovered || pressed ? (pressed ? p.active : p.hover) : p.background
            border = p.line
            ink = kind == .tabActive ? p.foreground : p.muted
        }
        if !isEnabled {
            fill = kind == .primary ? p.line : p.background
            border = p.line
            ink = p.dim
        }

        fill.setFill()
        NSBezierPath(rect: bounds).fill()

        if isTab {
            if kind == .tabActive {
                (isEnabled ? p.foreground : p.dim).setFill()
                NSRect(x: 0, y: 0, width: bounds.width, height: 2).fill()
            } else if hovered || pressed {
                p.line.setFill()
                NSRect(x: 0, y: 0, width: bounds.width, height: 1).fill()
            }
        } else {
            border.setStroke()
            let outline = NSBezierPath(rect: bounds.insetBy(dx: 0.5, dy: 0.5))
            outline.lineWidth = 1
            outline.stroke()
        }

        if focused && isEnabled {
            let ringColor = kind == .primary ? p.background : p.foreground
            ringColor.setStroke()
            let ring = NSBezierPath(rect: bounds.insetBy(dx: 2.5, dy: 2.5))
            ring.lineWidth = 1
            ring.stroke()
        }

        let attributes: [NSAttributedString.Key: Any] = [
            .font: titleFont,
            .foregroundColor: ink
        ]
        let text = (title as NSString).size(withAttributes: attributes)
        let origin = NSPoint(
            x: (bounds.width - text.width) / 2,
            y: (bounds.height - text.height) / 2
        )
        (title as NSString).draw(at: origin, withAttributes: attributes)
    }
}

/// Square text field: theme panel fill, a 1px hairline, and a white/black
/// focus rule instead of the system accent-colored focus ring.
class AField: NSTextField {
    private var focusObserver: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    deinit {
        if let focusObserver { NotificationCenter.default.removeObserver(focusObserver) }
    }

    private func setup() {
        isBezeled = true
        bezelStyle = .squareBezel
        drawsBackground = true
        backgroundColor = AictionaryTheme.panel
        textColor = AictionaryTheme.foreground
        focusRingType = .none
        font = AictionaryTheme.font(12.5)
        controlSize = .regular
        wantsLayer = true
        layer?.cornerRadius = 0
        layer?.borderWidth = 1
        updateBorder(focused: false)
        focusObserver = NotificationCenter.default.addObserver(
            forName: NSControl.textDidBeginEditingNotification, object: self, queue: .main
        ) { [weak self] _ in self?.updateBorder(focused: true) }
        NotificationCenter.default.addObserver(
            self, selector: #selector(editingEnded(_:)), name: NSControl.textDidEndEditingNotification, object: self
        )
    }

    @objc private func editingEnded(_ note: Notification) {
        updateBorder(focused: false)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateBorder(focused: false)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
        updateBorder(focused: currentEditor() != nil)
    }

    private func updateBorder(focused: Bool) {
        guard wantsLayer else { return }
        let color = focused ? AictionaryTheme.foreground : AictionaryTheme.line2
        layer?.borderColor = AictionaryTheme.color(color, for: effectiveAppearance)
    }
}

/// Secure-field counterpart of AField (NSSecureTextField cannot inherit from
/// AField because its superclass is different).
final class ASecureField: NSSecureTextField {
    private var focusObserver: NSObjectProtocol?

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setup()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setup()
    }

    deinit {
        if let focusObserver { NotificationCenter.default.removeObserver(focusObserver) }
    }

    private func setup() {
        isBezeled = true
        bezelStyle = .squareBezel
        drawsBackground = true
        backgroundColor = AictionaryTheme.panel
        textColor = AictionaryTheme.foreground
        focusRingType = .none
        font = AictionaryTheme.font(12.5)
        controlSize = .regular
        wantsLayer = true
        layer?.cornerRadius = 0
        layer?.borderWidth = 1
        updateBorder(focused: false)
        focusObserver = NotificationCenter.default.addObserver(
            forName: NSControl.textDidBeginEditingNotification, object: self, queue: .main
        ) { [weak self] _ in self?.updateBorder(focused: true) }
        NotificationCenter.default.addObserver(
            self, selector: #selector(editingEnded(_:)), name: NSControl.textDidEndEditingNotification, object: self
        )
    }

    @objc private func editingEnded(_ note: Notification) {
        updateBorder(focused: false)
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        updateBorder(focused: false)
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
        updateBorder(focused: currentEditor() != nil)
    }

    private func updateBorder(focused: Bool) {
        guard wantsLayer else { return }
        let color = focused ? AictionaryTheme.foreground : AictionaryTheme.line2
        layer?.borderColor = AictionaryTheme.color(color, for: effectiveAppearance)
    }
}

/// Small solid-foreground helper for the inverted brand mark. CALayer colors
/// are snapshots, so re-resolve them when the effective appearance changes.
final class AInvertedView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        applyColor()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        applyColor()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyColor()
    }

    private func applyColor() {
        layer?.backgroundColor = AictionaryTheme.color(AictionaryTheme.foreground, for: effectiveAppearance)
        layer?.cornerRadius = 0
    }
}


/// A monochrome pill switch in the reference's proportions (62×34, 24px knob).
/// NSSwitch exposes no tint hook, so the control is drawn here instead of
/// inheriting the system accent color.
final class ASwitch: NSControl {
    var state: NSControl.StateValue = .off {
        didSet {
            needsDisplay = true
            setAccessibilityValue(state == .on)
        }
    }

    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override var intrinsicContentSize: NSSize { NSSize(width: 62, height: 34) }

    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        setAccessibilityRole(.checkBox)
        setAccessibilityLabel("自動翻譯")
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        setAccessibilityRole(.checkBox)
        setAccessibilityLabel("自動翻譯")
    }

    override var isEnabled: Bool {
        didSet { needsDisplay = true }
    }

    override func mouseDown(with event: NSEvent) {
        guard isEnabled else { return }
        toggle()
    }

    override func keyDown(with event: NSEvent) {
        guard isEnabled else { return }
        if event.charactersIgnoringModifiers == " " || event.keyCode == 49 || event.keyCode == 36 {
            toggle()
        } else {
            super.keyDown(with: event)
        }
    }

    private func toggle() {
        state = state == .on ? .off : .on
        _ = sendAction(action, to: target)
    }

    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds.insetBy(dx: 1, dy: 1), xRadius: bounds.height / 2, yRadius: bounds.height / 2).fill()
    }

    override func draw(_ dirtyRect: NSRect) {
        let p = AictionaryTheme.palette(for: effectiveAppearance)
        let trackRect = bounds.insetBy(dx: 1, dy: 1)
        let radius = trackRect.height / 2

        let offTrack = p.line2
        let onTrack = p.dim
        let track = isEnabled ? (state == .on ? onTrack : offTrack) : p.line
        track.setFill()
        NSBezierPath(roundedRect: trackRect, xRadius: radius, yRadius: radius).fill()

        let knobSize: CGFloat = 24
        let knobX = state == .on ? trackRect.maxX - knobSize - 4 : trackRect.minX + 4
        let knobRect = NSRect(x: knobX, y: trackRect.midY - knobSize / 2, width: knobSize, height: knobSize)
        let knob = isEnabled ? p.foreground : p.dim
        knob.setFill()
        NSBezierPath(ovalIn: knobRect).fill()

        if window?.firstResponder === self {
            p.foreground.setStroke()
            let ring = NSBezierPath(roundedRect: bounds.insetBy(dx: 1.5, dy: 1.5), xRadius: radius, yRadius: radius)
            ring.lineWidth = 2
            ring.stroke()
        }
    }
}
