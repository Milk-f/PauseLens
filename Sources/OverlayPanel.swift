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
    /// 完整、未加「已截斷」提示的譯文；用於複製與完整視窗。
    let copyText: String

    init(direction: String, source: String, result: String, state: CardState,
         kind: SelectionKind = .word, copyText: String? = nil) {
        self.direction = direction
        self.source = source
        self.result = result
        self.state = state
        self.kind = kind
        self.copyText = copyText ?? result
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
    private let footerLabel = NSTextField(labelWithString: "")
    private let footerButton = NSButton()
    private var lastContent: CardContent?
    var onFooterClick: (() -> Void)?
    private var pinned = false
    private static let previewLimit = 800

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
        addSubview(footerLabel)
        footerButton.isBordered = false
        footerButton.title = ""
        footerButton.focusRingType = .none
        footerButton.target = self
        footerButton.action = #selector(footerClicked)
        footerButton.isHidden = true
        addSubview(footerButton)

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
        sourceLabel.cell?.truncatesLastVisibleLine = true

        resultLabel.font = .systemFont(ofSize: 23, weight: .medium)
        resultLabel.textColor = .white
        resultLabel.lineBreakMode = .byTruncatingTail
        resultLabel.maximumNumberOfLines = 3
        resultLabel.cell?.wraps = true
        resultLabel.cell?.isScrollable = false

        footerLabel.font = .systemFont(ofSize: 10, weight: .medium)
        footerLabel.textColor = NSColor.white.withAlphaComponent(0.45)
        footerLabel.lineBreakMode = .byTruncatingTail
        footerLabel.maximumNumberOfLines = 1
        footerLabel.isHidden = true
    }

    @objc private func footerClicked() {
        onFooterClick?()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func configure(_ content: CardContent) {
        lastContent = content
        directionLabel.stringValue = content.direction
        sourceLabel.stringValue = content.source
        let fullResult = content.result
        resultLabel.stringValue = fullResult.count > Self.previewLimit
            ? String(fullResult.prefix(Self.previewLimit)) + "…"
            : fullResult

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
        footerLabel.isHidden = content.state != .success
        footerButton.isHidden = footerLabel.isHidden
        updateFooter()
        needsLayout = true
    }

    func setPinned(_ value: Bool) {
        pinned = value
        updateFooter()
        needsLayout = true
    }

    private func updateFooter() {
        guard let content = lastContent, content.state == .success else {
            footerLabel.stringValue = ""
            footerLabel.isHidden = true
            footerButton.isHidden = true
            return
        }
        let count = content.copyText.count
        if content.kind == .text {
            footerLabel.stringValue = pinned
                ? "📌 已釘住 · 共 \(count) 字元 · ⌃⌥C 複製 · ⌃⌥P 取消"
                : "共 \(count) 字元 · ⌃⌥C 複製 · ⌃⌥P 釘住 · 點底部看全文"
        } else {
            footerLabel.stringValue = pinned
                ? "📌 已釘住 · ⌃⌥C 複製 · ⌃⌥P 取消"
                : "⌃⌥C 複製 · ⌃⌥P 釘住"
        }
        footerLabel.isHidden = false
        footerButton.isHidden = false
    }

    private var footerHeight: CGFloat {
        footerLabel.isHidden ? 0 : 16
    }

    /// 只有 footer 需要接收滑鼠；卡片其餘區域保持點擊穿透。
    var footerHitFrame: NSRect? {
        guard !footerLabel.isHidden else { return nil }
        return footerLabel.frame.insetBy(dx: -8, dy: -6)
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
        if footerHeight > 0 {
            y -= footerHeight
            let footerFrame = NSRect(x: p, y: y, width: width, height: 12)
            footerLabel.frame = footerFrame
            footerButton.frame = footerFrame.insetBy(dx: -8, dy: -6)
        }
    }

    func measure() -> NSSize {
        let (resultWidth, resultHeight) = measureResult()
        let (sourceWidth, sourceHeight) = measureSource()
        let directionWidth = ceil(directionLabel.intrinsicContentSize.width)
        let contentWidth = max(directionWidth, max(sourceWidth, resultWidth))
        let width = min(maxWidth, max(Self.minWidth, contentWidth + Self.padding * 2))
        let height = Self.padding + 12 + 4 + sourceHeight + 6 + resultHeight + footerHeight + Self.padding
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
    private var currentDisplayMs = 10_000
    private var hoverTimer: Timer?

    private(set) var lastContent: CardContent?
    private(set) var isPinned = false
    var onOpenDetails: (() -> Void)?
    var onVisibilityChanged: ((Bool) -> Void)?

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
        card.onFooterClick = { [weak self] in self?.cardClicked() }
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

        currentDisplayMs = displayMs ?? store.value.displayMs
        card.layoutSubtreeIfNeeded()
        startHoverTimer()
        updateMousePassthrough()
        onVisibilityChanged?(true)
        if isPinned {
            card.setPinned(true)
        } else if currentDisplayMs > 0 {
            scheduleHide(token: token, after: currentDisplayMs)
        }
    }

    private func scheduleHide(token: Int, after: Int) {
        guard after > 0 else { return }
        hideWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, token == self.visibilityToken, !self.isPinned else { return }
            self.fadeOut()
        }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(after), execute: work)
    }

    private func startHoverTimer() {
        guard hoverTimer == nil else { return }
        let timer = Timer(timeInterval: 0.08, repeats: true) { [weak self] _ in
            self?.updateMousePassthrough()
        }
        RunLoop.main.add(timer, forMode: .common)
        hoverTimer = timer
    }

    private func stopHoverTimer() {
        hoverTimer?.invalidate()
        hoverTimer = nil
    }

    /// 卡片只讓 footer 擋滑鼠；其他區域把事件交還給下面的 App。
    private func updateMousePassthrough() {
        guard isVisible, let footer = card.footerHitFrame else {
            ignoresMouseEvents = true
            return
        }
        let windowRect = card.convert(footer, to: nil)
        let screenRect = convertToScreen(windowRect)
        ignoresMouseEvents = !screenRect.contains(NSEvent.mouseLocation)
    }

    func hideIfNotPinned() {
        guard !isPinned else { return }
        hideNow()
    }

    func togglePinned() {
        if !isVisible, let content = lastContent {
            show(content: content, displayMs: currentDisplayMs)
            setPinned(true)
        } else {
            setPinned(!isPinned)
        }
    }

    func setPinned(_ value: Bool) {
        isPinned = value
        card.setPinned(value)
        if value {
            hideWork?.cancel()
            hideWork = nil
            visibilityToken += 1
            if isVisible {
                alphaValue = 1
                orderFrontRegardless()
                NSAnimationContext.runAnimationGroup { context in
                    context.duration = 0.08
                    animator().alphaValue = 1
                }
                startHoverTimer()
                updateMousePassthrough()
                onVisibilityChanged?(true)
            }
        } else if isVisible, currentDisplayMs > 0 {
            visibilityToken += 1
            scheduleHide(token: visibilityToken, after: currentDisplayMs)
        }
    }

    @objc private func cardClicked() {
        onOpenDetails?()
    }

    func hideNow() {
        visibilityToken += 1
        hideWork?.cancel()
        hideWork = nil
        stopHoverTimer()
        ignoresMouseEvents = true
        if isPinned {
            isPinned = false
            card.setPinned(false)
        }
        orderOut(nil)
        onVisibilityChanged?(false)
    }

    private func fadeOut() {
        hideWork = nil
        visibilityToken += 1
        stopHoverTimer()
        ignoresMouseEvents = true
        let token = visibilityToken
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.25
            animator().alphaValue = 0
        } completionHandler: { [weak self] in
            guard let self, token == self.visibilityToken else { return }
            self.orderOut(nil)
            self.alphaValue = 1
            self.onVisibilityChanged?(false)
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
