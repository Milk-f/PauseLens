import AppKit
import QuartzCore

/// Fixed-step timing for the appearance wave.
///
/// The animation advances one step per timer tick instead of deriving progress
/// from wall-clock time. During a system appearance switch AppKit can stall the
/// main thread for a few frames; an elapsed-time animation would then skip
/// straight to a late radius. Advancing a step at a time guarantees that every
/// stage is drawn, even if the run loop is busy.
struct AppearanceWaveTiming {
    static let totalSteps = 60
    static let duration: TimeInterval = 1.0

    static func progress(step: Int) -> CGFloat {
        let clamped = min(totalSteps, max(0, step))
        let t = Double(clamped) / Double(totalSteps)
        return CGFloat(-(cos(Double.pi * t) - 1) / 2)
    }
}

/// Pure Light → Dark transition detector used by the controller (and unit
/// tested). `lastDark` is only advanced by a real appearance change, so every
/// subsequent Light → Dark cycle produces a fresh `.start`.
struct AppearanceWaveTriggerState {
    enum Action: Equatable { case none, start, cancel }
    private var lastDark: Bool

    init(isDark: Bool) { lastDark = isDark }

    mutating func update(isDark: Bool, isCapturing: Bool = false) -> Action {
        if isCapturing { return .none }
        guard isDark != lastDark else { return .none }
        lastDark = isDark
        return isDark ? .start : .cancel
    }

    mutating func synchronize(isDark: Bool) { lastDark = isDark }
}

/// Light snapshot over the dark host window. A circular hole (with a 2 px soft
/// leading edge) expands from the upper-right toward the bottom-left; the hole
/// exposes the real dark UI underneath.
final class AppearanceWaveOverlayView: NSView {
    private let lightImage: NSImage
    private let origin: NSPoint
    private let ends: () -> Void
    private var timer: Timer?
    private var step = 0
    private var progress: CGFloat = 0
    private var finished = false

    // Fitted from the reference frame; see the standalone preview README.
    private static let originX: CGFloat = 0.8315
    private static let originYFromTop: CGFloat = 0.0612
    private static let feather: CGFloat = 2.0

    init(frame: NSRect, lightImage: NSImage, ends: @escaping () -> Void) {
        self.lightImage = lightImage
        self.ends = ends
        self.origin = NSPoint(
            x: frame.width * Self.originX,
            y: frame.height * (1 - Self.originYFromTop)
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
        step = 0
        progress = 0
        needsDisplay = true
        displayIfNeeded()

        let interval = AppearanceWaveTiming.duration / Double(AppearanceWaveTiming.totalSteps)
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.advance()
        }
        timer.tolerance = 0.002
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func advance() {
        guard !finished else { return }
        step += 1
        progress = AppearanceWaveTiming.progress(step: step)
        needsDisplay = true
        // Draw this step synchronously so a busy main run loop cannot coalesce
        // two stages into one presentation.
        displayIfNeeded()
        if step >= AppearanceWaveTiming.totalSteps { finish() }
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
    /// appearance flips back to Light while the wave is still running).
    func cancel() {
        guard !finished else { return }
        finished = true
        timer?.invalidate()
        timer = nil
        removeFromSuperview()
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

/// Watches the host window for real Light → Dark changes. On every Light to
/// Dark change it briefly renders a Light snapshot, then expands a circular
/// hole over it to reveal the dark window. Dark → Light is left instantaneous
/// and any in-flight wave is cancelled. No app icon work.
final class AppearanceWaveController {
    private weak var window: NSWindow?
    private var overlay: AppearanceWaveOverlayView?
    private var monitor: Timer?
    private var triggerState: AppearanceWaveTriggerState
    private var captureInProgress = false

    init(window: NSWindow) {
        self.window = window
        self.triggerState = AppearanceWaveTriggerState(isDark: Self.isDark(window.effectiveAppearance))
        let timer = Timer(timeInterval: 1.0 / 60.0, repeats: true) { [weak self] _ in
            self?.pollAppearance()
        }
        timer.tolerance = 0.003
        RunLoop.main.add(timer, forMode: .common)
        self.monitor = timer
    }

    deinit {
        monitor?.invalidate()
        overlay?.cancel()
    }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    /// Polling the effective appearance is independent of the snapshot's
    /// temporary Aqua override and has no probe-suspension blind spot. It also
    /// means every Light → Dark round trip advances the state again.
    private func pollAppearance() {
        guard let window else { return }
        let dark = Self.isDark(window.effectiveAppearance)
        switch triggerState.update(isDark: dark, isCapturing: captureInProgress) {
        case .none:
            break
        case .cancel:
            cancelWave()
        case .start:
            guard window.isVisible, !window.isMiniaturized else { return }
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
            startWave()
        }
    }

    private func startWave() {
        guard let window, let content = window.contentView else { return }

        // Every detected Light → Dark starts a fresh run to completion. An old
        // overlay must never leave its remaining steps or completion state in
        // the way of the new cycle.
        overlay?.cancel()
        overlay = nil

        captureInProgress = true
        let previousAppearance = window.appearance
        window.appearance = NSAppearance(named: .aqua)
        content.layoutSubtreeIfNeeded()
        content.displayIfNeeded()
        let image = snapshot(of: content)
        guard let image else {
            window.appearance = previousAppearance
            captureInProgress = false
            triggerState.synchronize(isDark: Self.isDark(window.effectiveAppearance))
            return
        }

        let overlay = AppearanceWaveOverlayView(
            frame: content.bounds,
            lightImage: image,
            ends: { [weak self] in self?.waveFinished() }
        )
        content.addSubview(overlay, positioned: .above, relativeTo: nil)
        self.overlay = overlay
        window.appearance = previousAppearance
        captureInProgress = false

        // The capture finished because Dark was detected and forced Aqua has
        // now been undone. Do not re-trigger on the same Dark state.
        triggerState.synchronize(isDark: true)
        overlay.start()
    }

    private func snapshot(of view: NSView) -> NSImage? {
        guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return nil }
        view.cacheDisplay(in: view.bounds, to: rep)
        let image = NSImage(size: view.bounds.size)
        image.addRepresentation(rep)
        return image
    }

    private func cancelWave() {
        overlay?.cancel()
        overlay = nil
    }

    private func waveFinished() {
        overlay = nil
        guard let window else { return }
        triggerState.synchronize(isDark: Self.isDark(window.effectiveAppearance))
    }
}
