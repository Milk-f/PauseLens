import AppKit

enum CardState {
    case loading
    case success
    case error
}

struct CardContent {
    let direction: String
    let source: String
    let result: String
    let state: CardState
    let kind: SelectionKind

    init(direction: String, source: String, result: String, state: CardState, kind: SelectionKind = .word) {
        self.direction = direction
        self.source = source
        self.result = result
        self.state = state
        self.kind = kind
    }
}

final class CardView: NSView {
    static let padding: CGFloat = 18
    static let minWidth: CGFloat = 240
    static let cornerRadius: CGFloat = 16

    private let backdrop = NSView()
    private let blur = NSVisualEffectView()
    private let tint = NSView()
    private let directionLabel = NSTextField(labelWithString: "")
    private let sourceLabel = NSTextField(labelWithString: "")
    private let resultLabel = NSTextField(wrappingLabelWithString: "")

    var maxWidth: CGFloat {
        didSet { needsLayout = true }
    }

    init(maxWidth: CGFloat) {
        self.maxWidth = maxWidth
        super.init(frame: .zero)
        appearance = NSAppearance(named: .darkAqua)
        wantsLayer = true
        layer?.cornerRadius = Self.cornerRadius
        layer?.masksToBounds = true
        layer?.borderWidth = 0.5
        layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor

        backdrop.wantsLayer = true
        backdrop.layer?.backgroundColor = NSColor(calibratedWhite: 0.08, alpha: 0.55).cgColor

        blur.material = .hudWindow
        blur.blendingMode = .behindWindow
        blur.state = .active
        blur.wantsLayer = true
        blur.layer?.cornerRadius = Self.cornerRadius
        blur.layer?.masksToBounds = true

        tint.wantsLayer = true
        tint.layer?.backgroundColor = NSColor(calibratedWhite: 0.06, alpha: 0.52).cgColor

        addSubview(backdrop)
        addSubview(blur)
        addSubview(tint)
        addSubview(directionLabel)
        addSubview(sourceLabel)
        addSubview(resultLabel)

        directionLabel.font = .systemFont(ofSize: 10, weight: .semibold)
        directionLabel.textColor = NSColor.white.withAlphaComponent(0.55)
        directionLabel.lineBreakMode = .byTruncatingTail
        directionLabel.maximumNumberOfLines = 1

        sourceLabel.font = .systemFont(ofSize: 20, weight: .semibold)
        sourceLabel.textColor = NSColor.white.withAlphaComponent(0.92)
        sourceLabel.lineBreakMode = .byTruncatingTail
        sourceLabel.maximumNumberOfLines = 1
        sourceLabel.cell?.wraps = true
        sourceLabel.cell?.isScrollable = false

        resultLabel.font = .systemFont(ofSize: 23, weight: .medium)
        resultLabel.textColor = .white
        resultLabel.lineBreakMode = .byTruncatingTail
        resultLabel.maximumNumberOfLines = 3
        resultLabel.cell?.wraps = true
        resultLabel.cell?.isScrollable = false
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ content: CardContent) {
        directionLabel.stringValue = content.direction
        sourceLabel.stringValue = content.source
        resultLabel.stringValue = content.result

        let isText = content.kind == .text
        sourceLabel.font = isText
            ? .systemFont(ofSize: 13, weight: .regular)
            : .systemFont(ofSize: 20, weight: .semibold)
        sourceLabel.textColor = isText
            ? NSColor.white.withAlphaComponent(0.65)
            : NSColor.white.withAlphaComponent(0.92)
        sourceLabel.maximumNumberOfLines = isText ? 2 : 1

        switch content.state {
        case .loading:
            resultLabel.font = .systemFont(ofSize: isText ? 15 : 18, weight: .regular)
            resultLabel.textColor = NSColor.white.withAlphaComponent(0.7)
        case .success:
            resultLabel.font = .systemFont(ofSize: isText ? 18 : 23, weight: .medium)
            resultLabel.textColor = .white
        case .error:
            resultLabel.font = .systemFont(ofSize: 15, weight: .medium)
            resultLabel.textColor = .systemOrange
        }
        resultLabel.maximumNumberOfLines = isText ? 6 : 3
        needsLayout = true
    }

    override func layout() {
        super.layout()
        backdrop.frame = bounds
        blur.frame = bounds
        tint.frame = bounds

        let p = Self.padding
        let width = bounds.width - p * 2
        var y = bounds.height - p

        y -= 12
        directionLabel.frame = NSRect(x: p, y: y, width: width, height: 12)
        y -= 4
        let (_, sourceHeight) = measureSource()
        y -= sourceHeight
        sourceLabel.frame = NSRect(x: p, y: y, width: width, height: sourceHeight)
        y -= 6
        let (_, resultHeight) = measureResult()
        y -= resultHeight
        resultLabel.frame = NSRect(x: p, y: y, width: width, height: resultHeight)
    }

    func measure() -> NSSize {
        let (resultWidth, resultHeight) = measureResult()
        let (sourceWidth, sourceHeight) = measureSource()
        let directionWidth = ceil(directionLabel.intrinsicContentSize.width)
        let contentWidth = max(directionWidth, max(sourceWidth, resultWidth))
        let width = min(maxWidth, max(Self.minWidth, contentWidth + Self.padding * 2))
        let height = Self.padding + 12 + 4 + sourceHeight + 6 + resultHeight + Self.padding
        return NSSize(width: ceil(width), height: ceil(height))
    }

    private func measureSource() -> (CGFloat, CGFloat) {
        let textWidth = maxWidth - Self.padding * 2
        let font = sourceLabel.font ?? NSFont.systemFont(ofSize: 20, weight: .semibold)
        let attributed = NSAttributedString(string: sourceLabel.stringValue, attributes: [.font: font])
        let bounds = attributed.boundingRect(
            with: NSSize(width: textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        let lineHeight = font.boundingRectForFont.height
        let maxLines = max(1, sourceLabel.maximumNumberOfLines)
        let height = min(ceil(bounds.height) + 2, ceil(lineHeight * CGFloat(maxLines)) + 2)
        let width = min(textWidth, ceil(bounds.width) + 2)
        return (max(1, width), max(ceil(lineHeight), height))
    }

    private func measureResult() -> (CGFloat, CGFloat) {
        let textWidth = maxWidth - Self.padding * 2
        let font = resultLabel.font ?? NSFont.systemFont(ofSize: 23)
        let attributed = NSAttributedString(string: resultLabel.stringValue, attributes: [.font: font])
        let bounds = attributed.boundingRect(
            with: NSSize(width: textWidth, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading]
        )
        let lineHeight = font.boundingRectForFont.height
        let maxLines = max(1, resultLabel.maximumNumberOfLines)
        let height = min(ceil(bounds.height) + 2, ceil(lineHeight * CGFloat(maxLines)) + 2)
        let width = min(textWidth, ceil(bounds.width) + 2)
        return (max(1, width), max(ceil(lineHeight), height))
    }
}

final class OverlayPanel: NSPanel {
    private let store: SettingsStore
    private let card: CardView
    private var hideWork: DispatchWorkItem?
    private var visibilityToken = 0

    private(set) var lastContent: CardContent?

    init(store: SettingsStore) {
        self.store = store
        self.card = CardView(maxWidth: store.value.maxWidth)
        super.init(
            contentRect: .zero,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: true
        )
        appearance = NSAppearance(named: .darkAqua)
        isFloatingPanel = true
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        ignoresMouseEvents = true
        hasShadow = true
        isOpaque = false
        backgroundColor = .clear
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        becomesKeyOnlyIfNeeded = true
        animationBehavior = .none
        contentView = card
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    func show(content: CardContent, displayMs: Int? = nil) {
        visibilityToken += 1
        let token = visibilityToken
        hideWork?.cancel()

        lastContent = content
        card.maxWidth = store.value.maxWidth
        card.configure(content)
        let size = card.measure()
        card.frame = NSRect(origin: .zero, size: size)
        setContentSize(size)
        position(size: size)

        if !isVisible {
            alphaValue = 0
            orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { context in
                context.duration = 0.12
                animator().alphaValue = 1
            }
        } else {
            orderFrontRegardless()
            alphaValue = 1
        }

        let duration = displayMs ?? store.value.displayMs
        let work = DispatchWorkItem { [weak self] in
            guard let self, token == self.visibilityToken else { return }
            self.fadeOut()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(duration), execute: work)
    }

    func hideNow() {
        visibilityToken += 1
        hideWork?.cancel()
        hideWork = nil
        orderOut(nil)
    }

    private func fadeOut() {
        hideWork = nil
        visibilityToken += 1
        let token = visibilityToken
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            guard let self, token == self.visibilityToken else { return }
            self.orderOut(nil)
            self.alphaValue = 1
        }
    }

    private func position(size: NSSize) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(mouse) }
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen else { return }
        let visible = screen.visibleFrame
        let margin = CGFloat(store.value.margin)
        let x = visible.minX + margin
        let y = visible.maxY - size.height - margin
        setFrameOrigin(NSPoint(x: x, y: y))
    }
}

enum OverlayPreview {
    static func render(content: CardContent, maxWidth: CGFloat, padding: CGFloat = 28) -> NSImage? {
        let card = CardView(maxWidth: maxWidth)
        card.configure(content)
        let size = card.measure()
        card.frame = NSRect(origin: .zero, size: size)

        let canvas = NSSize(width: size.width + padding * 2, height: size.height + padding * 2)
        let host = NSView(frame: NSRect(origin: .zero, size: canvas))
        host.appearance = NSAppearance(named: .darkAqua)
        host.wantsLayer = true
        host.layer?.backgroundColor = NSColor(calibratedRed: 0.18, green: 0.22, blue: 0.26, alpha: 1).cgColor
        card.frame = NSRect(x: padding, y: padding, width: size.width, height: size.height)
        host.addSubview(card)
        host.layoutSubtreeIfNeeded()

        guard let rep = host.bitmapImageRepForCachingDisplay(in: host.bounds) else { return nil }
        host.cacheDisplay(in: host.bounds, to: rep)
        let image = NSImage(size: canvas)
        image.addRepresentation(rep)
        return image
    }
}
