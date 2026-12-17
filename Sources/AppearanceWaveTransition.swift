import AppKit
import QuartzCore

/// Hidden probe that reports real effective-appearance transitions. It is
/// attached to the host window content but never participates in layout.
final class AppearanceProbeView: NSView {
    var onChange: ((Bool) -> Void)?
    var isSuspended = false
    private var lastDark: Bool?

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { sync() }
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        let dark = isDark
        if isSuspended {
            lastDark = dark
            return
        }
        guard let last = lastDark else {
            lastDark = dark
            return
        }
        guard last != dark else { return }
        lastDark = dark
        onChange?(dark)
    }

    func sync() {
        lastDark = isDark
    }

    private var isDark: Bool {
        effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }
}

/// Light snapshot over the dark host window. A circular hole (with a 2 px soft
/// leading edge) expands from the upper-right toward the bottom-left; the hole
/// exposes the real dark UI underneath.
final class AppearanceWaveOverlayView: NSView {
    private let lightImage: NSImage
    private let origin: NSPoint
    private let duration: TimeInterval
    private let ends: () -> Void
    private var timer: Timer?
    private var startTime: CFTimeInterval = 0
    private var progress: CGFloat = 0
    private var finished = false

    private static let originX: CGFloat = 0.8315
    private static let originYFromTop: CGFloat = 0.0612
    private static let feather: CGFloat = 2.0

    init(frame: NSRect, lightImage: NSImage, ends: @escaping () -> Void) {
        self.lightImage = lightImage
        self.duration = 1.0
        self.ends = ends
        let w = frame.width
        let h = frame.height
        self.origin = NSPoint(
            x: w * Self.originX,
            y: h * (1 - Self.originYFromTop)
        )
        super.init(frame: frame)
        wantsLayer = true
        layer?.isOpaque = false
        autoresizingMask = [.width, .height]
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit { timer?.invalidate() }

    override func hitTest(_ point: NSPoint) -> NSView? {
        bounds.contains(point) ? self : nil
    }

    func start() {
        startTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.tick()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        tick()
    }

    private func tick() {
        let t = min(1, max(0, (CACurrentMediaTime() - startTime) / duration))
        progress = CGFloat(easeInOutSine(t))
        needsDisplay = true
        if t >= 1 {
            finish()
        }
    }

    private func finish() {
        guard !finished else { return }
        finished = true
        timer?.invalidate()
        timer = nil
        removeFromSuperview()
        ends()
    }

    /// Stop and remove without firing the completion callback (used when the
    /// system flips back to Light while the wave is still running).
    func cancel() {
        guard !finished else { return }
        finished = true
        timer?.invalidate()
        timer = nil
        removeFromSuperview()
    }

    private func easeInOutSine(_ t: Double) -> Double {
        -(cos(Double.pi * t) - 1) / 2
    }

    private var maxDistance: CGFloat {
        max(
            hypot(origin.x, bounds.height - origin.y),
            hypot(bounds.width - origin.x, bounds.height - origin.y),
            hypot(origin.x, origin.y),
            hypot(bounds.width - origin.x, origin.y)
        )
    }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }

        // Light snapshot (fallback light paper under transparent snapshot areas).
        AictionaryTheme.light.background.setFill()
        bounds.fill()
        lightImage.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)

        let p = progress
        if p <= 0 { return }

        // Circular cut-out. The gradient leaves the centre fully erased and
        // feathers to transparent over 2 design pixels.
        let finalRadius = maxDistance + Self.feather + 4
        let radius = finalRadius * p
        let inner = max(0, radius - Self.feather)
        let outer = max(inner + 0.01, radius + Self.feather)

        ctx.saveGState()
        ctx.setBlendMode(.destinationOut)
        let colors = [
            CGColor(red: 1, green: 1, blue: 1, alpha: 1),
            CGColor(red: 1, green: 1, blue: 1, alpha: 0)
        ] as CFArray
        if let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                                     colors: colors, locations: [0, 1]) {
            ctx.drawRadialGradient(
                gradient,
                startCenter: origin, startRadius: inner,
                endCenter: origin, endRadius: outer,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }
        ctx.restoreGState()
    }
}

/// Watches the host window for real system Light → Dark changes. On a Light
/// to Dark change it briefly renders a Light snapshot, then expands a circular
/// hole over it to reveal the dark window. Dark → Light is left instantaneous
/// and any in-flight wave is cancelled. Animated in AppKit, no app icon work.
final class AppearanceWaveController {
    private weak var window: NSWindow?
    private let probe: AppearanceProbeView
    private var overlay: AppearanceWaveOverlayView?
    private var isTransitioning = false
    private var probeResumeToken = 0

    init(window: NSWindow) {
        self.window = window
        self.probe = AppearanceProbeView(frame: NSRect(x: 0, y: 0, width: 1, height: 1))
        probe.wantsLayer = false
        probe.autoresizingMask = []
        window.contentView?.addSubview(probe, positioned: .above, relativeTo: nil)
        probe.onChange = { [weak self] dark in
            self?.appearanceChanged(dark)
        }
        probe.sync()
    }

    deinit {
        probeResumeToken += 1
    }

    private func appearanceChanged(_ dark: Bool) {
        if dark {
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
            startWave()
        } else {
            cancelWave()
        }
    }

    private func startWave() {
        guard !isTransitioning,
              let window, window.isVisible, !window.isMiniaturized,
              let content = window.contentView else { return }

        // Light snapshot is rendered with the same live view hierarchy, but
        // temporarily under the Aqua appearance so every dynamic NSColor and
        // custom theme control resolves as Light. The overlay covers the
        // window before Dark is restored, so no Dark/blank frame is exposed.
        probe.isSuspended = true
        let previousAppearance = window.appearance
        window.appearance = NSAppearance(named: .aqua)
        content.layoutSubtreeIfNeeded()
        content.displayIfNeeded()
        let image = snapshot(of: content)
        guard let image else {
            window.appearance = previousAppearance
            resumeProbeAfterAppearanceCapture()
            return
        }

        let overlay = AppearanceWaveOverlayView(
            frame: content.bounds,
            lightImage: image,
            ends: { [weak self] in self?.waveFinished() }
        )
        content.addSubview(overlay, positioned: .above, relativeTo: nil)
        self.overlay = overlay
        isTransitioning = true
        window.appearance = previousAppearance

        // Keep the probe suspended through the transient forced-Aqua
        // effective-appearance callbacks, then resynchronize it to real Dark.
        resumeProbeAfterAppearanceCapture()
        overlay.start()
    }

    private func snapshot(of view: NSView) -> NSImage? {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(rep)
        return image
    }

    private func resumeProbeAfterAppearanceCapture() {
        probeResumeToken += 1
        let token = probeResumeToken
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.20) { [weak self] in
            guard let self, self.probeResumeToken == token else { return }
            self.probe.isSuspended = false
            self.probe.sync()
        }
    }

    private func cancelWave() {
        overlay?.cancel()
        overlay = nil
        isTransitioning = false
    }

    private func waveFinished() {
        overlay = nil
        isTransitioning = false
        probe.sync()
    }
}
