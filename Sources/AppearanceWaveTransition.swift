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
    /// Total delay from detection until the first wave frame is shown. The
    /// system's own appearance transition settles during this window.
    static let startDelay: TimeInterval = 0.55
    /// Part of `startDelay` is reserved for the two synchronous snapshot
    /// captures before the overlay becomes visible (measured ≈ 0.11 s).
    static let snapshotLead: TimeInterval = 0.105

    static func progress(step: Int) -> CGFloat {
        let clamped = min(totalSteps, max(0, step))
        let t = Double(clamped) / Double(totalSteps)
        return CGFloat(-(cos(Double.pi * t) - 1) / 2)
    }
}

/// Which way the wave reveals the destination surface.
enum AppearanceWaveDirection: Equatable {
    case lightToDark
    case darkToLight

    var targetIsDark: Bool { self == .lightToDark }
}

/// Pure appearance transition detector used by the controller (and unit
/// tested). Every real Light → Dark or Dark → Light change returns a fresh
/// direction, and repeated polls of the same appearance are ignored.
struct AppearanceWaveTriggerState {
    enum Action: Equatable { case none, toDark, toLight }
    private var lastDark: Bool

    init(isDark: Bool) { lastDark = isDark }

    mutating func update(isDark: Bool, isCapturing: Bool = false) -> Action {
        if isCapturing { return .none }
        guard isDark != lastDark else { return .none }
        lastDark = isDark
        return isDark ? .toDark : .toLight
    }

    mutating func synchronize(isDark: Bool) { lastDark = isDark }
}

/// Renders the wave from two stable snapshots. The outer (current) surface is
/// painted full-frame; the destination image is revealed inside the expanding
/// circle. Because it paints both sides itself, the system's own cross-fade
/// (which can leave the live window grey mid-switch) can never contaminate the
/// wave's keyframes.
final class AppearanceWaveOverlayView: NSView {
    private let direction: AppearanceWaveDirection
    private let fromImage: NSImage
    private let toImage: NSImage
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

    init(frame: NSRect, lightImage: NSImage, darkImage: NSImage,
         direction: AppearanceWaveDirection, ends: @escaping () -> Void) {
        self.direction = direction
        self.fromImage = direction == .lightToDark ? lightImage : darkImage
        self.toImage = direction == .lightToDark ? darkImage : lightImage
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

        // Both sides are painted from fixed images. No live window pixels are
        // exposed through the circle, so macOS's native Light↔Dark cross-fade
        // cannot turn the wave's keyframes into a flat grey flash.
        let baseColor = direction == .lightToDark
            ? AictionaryTheme.light.background
            : AictionaryTheme.dark.background
        baseColor.setFill()
        bounds.fill()
        fromImage.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)

        let p = progress
        if p <= 0 { return }

        let finalRadius = maxDistance + Self.feather + 4
        let radius = finalRadius * p
        let inner = max(0, radius - Self.feather)
        let outer = max(inner + 0.01, radius + Self.feather)

        ctx.saveGState()
        ctx.beginTransparencyLayer(auxiliaryInfo: nil)
        toImage.draw(in: bounds, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: false, hints: nil)

        // Keep the destination image inside the circle, fading out over 2
        // design pixels at the leading edge. Outside the gradient it is
        // removed, so the starting surface underneath remains fully visible.
        ctx.setBlendMode(.destinationIn)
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
        ctx.endTransparencyLayer()
        ctx.restoreGState()
    }
}

/// Watches the host window for real appearance changes. Every Light → Dark or
/// Dark → Light change captures stable endpoint snapshots, covers the complete
/// window with a borderless child window, and expands a circular wave from the
/// upper-right toward the bottom-left. No app icon work.
final class AppearanceWaveController {
    private weak var window: NSWindow?
    private var overlay: AppearanceWaveOverlayView?
    private var overlayWindow: NSWindow?
    private var monitor: Timer?
    private var triggerState: AppearanceWaveTriggerState
    private var captureInProgress = false
    private var pendingStart: DispatchWorkItem?
    private var pendingStartToken = 0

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
        pendingStart?.cancel()
        overlay?.cancel()
        removeOverlayWindow()
    }

    private static func isDark(_ appearance: NSAppearance) -> Bool {
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
    }

    /// Polling the effective appearance is independent of the snapshot's
    /// temporary Aqua override and has no probe-suspension blind spot. It also
    /// means every change in either direction advances the state again.
    private func pollAppearance() {
        guard let window else { return }
        let dark = Self.isDark(window.effectiveAppearance)
        switch triggerState.update(isDark: dark, isCapturing: captureInProgress) {
        case .none:
            break
        case .toDark:
            beginAppearanceChange(.lightToDark)
        case .toLight:
            beginAppearanceChange(.darkToLight)
        }
    }

    private func beginAppearanceChange(_ direction: AppearanceWaveDirection) {
        guard let window, window.isVisible, !window.isMiniaturized else { return }
        // A newer appearance change supersedes any previous wave immediately;
        // do not let its old endpoints continue during the new delay window.
        cancelPendingStart()
        cancelWave()
        if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
        scheduleWaveStart(direction: direction)
    }

    /// Delay the first visible wave frame by `startDelay`. The snapshot
    /// preparation happens inside that budget, so the user-visible start is
    /// 0.55 s after detection rather than 0.55 s plus the capture time.
    private func scheduleWaveStart(direction: AppearanceWaveDirection) {
        cancelPendingStart()
        pendingStartToken += 1
        let token = pendingStartToken
        let work = DispatchWorkItem { [weak self] in
            guard let self, self.pendingStartToken == token else { return }
            self.pendingStart = nil
            guard let window = self.window,
                  window.isVisible, !window.isMiniaturized,
                  Self.isDark(window.effectiveAppearance) == direction.targetIsDark else { return }
            if NSWorkspace.shared.accessibilityDisplayShouldReduceMotion { return }
            self.startWave(direction: direction)
        }
        pendingStart = work
        let waiting = max(0, AppearanceWaveTiming.startDelay - AppearanceWaveTiming.snapshotLead)
        DispatchQueue.main.asyncAfter(deadline: .now() + waiting, execute: work)
    }

    private func cancelPendingStart() {
        pendingStart?.cancel()
        pendingStart = nil
        pendingStartToken += 1
    }

    private func startWave(direction: AppearanceWaveDirection) {
        guard let window, let content = window.contentView else { return }
        let frameView: NSView = content.superview ?? content

        // Every detected Light → Dark starts a fresh run to completion, never
        // inheriting a partially played overlay from an earlier cycle.
        cancelPendingStart()
        cancelWave()

        captureInProgress = true
        let previousAppearance = window.appearance

        // Render both endpoints with explicit stable appearances. The system
        // itself may still be cross-fading the live window; these two
        // cacheDisplay snapshots are what the wave actually paints, so all
        // keyframes stay clean Light and clean Dark.
        NSAnimationContext.beginGrouping()
        NSAnimationContext.current.duration = 0
        NSAnimationContext.current.allowsImplicitAnimation = false

        window.appearance = NSAppearance(named: .aqua)
        frameView.layoutSubtreeIfNeeded()
        frameView.displayIfNeeded()
        let lightImage = snapshot(of: frameView)

        window.appearance = NSAppearance(named: .darkAqua)
        frameView.layoutSubtreeIfNeeded()
        frameView.displayIfNeeded()
        let darkImage = snapshot(of: frameView)

        window.appearance = previousAppearance
        frameView.layoutSubtreeIfNeeded()
        NSAnimationContext.endGrouping()
        captureInProgress = false

        guard let lightImage, let darkImage else {
            triggerState.synchronize(isDark: Self.isDark(window.effectiveAppearance))
            return
        }

        // The overlay is its own borderless window above the main window. A
        // normal subview would inherit macOS's appearance cross-fade and fade
        // the snapshot itself; the child window displays fixed images only.
        let overlayWindow = NSWindow(
            contentRect: window.frame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlayWindow.isReleasedWhenClosed = false
        overlayWindow.isOpaque = false
        overlayWindow.backgroundColor = .clear
        overlayWindow.hasShadow = false
        overlayWindow.level = window.level
        overlayWindow.appearance = NSAppearance(named: .darkAqua)

        let overlay = AppearanceWaveOverlayView(
            frame: NSRect(origin: .zero, size: window.frame.size),
            lightImage: lightImage,
            darkImage: darkImage,
            direction: direction,
            ends: { [weak self] in self?.waveFinished() }
        )
        overlayWindow.contentView = overlay
        window.addChildWindow(overlayWindow, ordered: .above)
        self.overlayWindow = overlayWindow
        self.overlay = overlay

        // The target appearance is the state that triggered this run; do not
        // let the poll re-trigger on the same state while the 60 steps draw.
        triggerState.synchronize(isDark: direction.targetIsDark)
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
        removeOverlayWindow()
    }

    private func removeOverlayWindow() {
        if let window, let overlayWindow {
            window.removeChildWindow(overlayWindow)
        }
        overlayWindow?.orderOut(nil)
        overlayWindow = nil
    }

    private func waveFinished() {
        overlay = nil
        removeOverlayWindow()
        guard let window else { return }
        triggerState.synchronize(isDark: Self.isDark(window.effectiveAppearance))
    }
}
