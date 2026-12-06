import AppKit
import ApplicationServices

protocol SelectionWatcherDelegate: AnyObject {
    func selectionWatcher(_ watcher: SelectionWatcher, didCapture word: ValidatedWord, context: String?)
    func selectionWatcherDidLoseSelection(_ watcher: SelectionWatcher)
}

/// 每 pollMs 讀一次目前選取；只在 TextEdit 前景（或 scope=all）時工作。
/// 選取改變時重設 3 秒 debounce，期滿再驗證、抓上下文、交給 delegate。
final class SelectionWatcher {
    weak var delegate: SelectionWatcherDelegate?
    private let store: SettingsStore
    private var timer: Timer?
    private var pending: DispatchWorkItem?
    private var lastText = ""
    private var running = false
    private var lastTrusted = AXIsProcessTrusted()

    init(store: SettingsStore) {
        self.store = store
    }

    func start() {
        guard !running else { return }
        running = true
        lastText = ""
        scheduleTimer()
        Log.shared.write("watcher started poll=\(store.value.pollMs)ms scope=\(store.value.scope) axTrusted=\(AXIsProcessTrusted())")
    }

    func stop() {
        guard running else { return }
        running = false
        timer?.invalidate()
        timer = nil
        cancelPending()
        lastText = ""
        Log.shared.write("watcher stopped")
    }

    func restart() {
        stop()
        start()
    }

    func captureNow() -> (word: ValidatedWord, context: String?)? {
        guard let element = AXFocus.element() else { return nil }
        guard let text = AXFocus.selectedText(element),
              let word = SelectionFilter.validate(text, maxLatin: store.value.maxWordLength) else {
            return nil
        }
        var context: String?
        if word.language == .en, store.value.useContext,
           let range = AXFocus.selectedRange(element) {
            context = ContextExtractor.context(
                element: element,
                range: range,
                maxChars: store.value.contextChars
            )
        }
        return (word, context)
    }

    private func scheduleTimer() {
        timer?.invalidate()
        let interval = Double(store.value.pollMs) / 1000.0
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            self?.poll()
        }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func poll() {
        let settings = store.value
        guard settings.enabled else { return }

        let trusted = AXIsProcessTrusted()
        if trusted != lastTrusted {
            lastTrusted = trusted
            Log.shared.write("axTrusted=\(trusted)")
        }
        guard trusted else {
            if !lastText.isEmpty {
                lastText = ""
                cancelPending()
                delegate?.selectionWatcherDidLoseSelection(self)
            }
            return
        }

        let front = NSWorkspace.shared.frontmostApplication
        let isTextEdit = front?.bundleIdentifier == "com.apple.TextEdit"
        let allowed = settings.scope == "all" || isTextEdit
        guard allowed else {
            if !lastText.isEmpty {
                lastText = ""
                cancelPending()
                delegate?.selectionWatcherDidLoseSelection(self)
            }
            return
        }

        guard let element = AXFocus.element(), let text = AXFocus.selectedText(element) else {
            if !lastText.isEmpty {
                lastText = ""
                cancelPending()
                delegate?.selectionWatcherDidLoseSelection(self)
            }
            return
        }

        guard text != lastText else { return }
        lastText = text
        cancelPending()
        delegate?.selectionWatcherDidLoseSelection(self)

        guard SelectionFilter.looksLikeCandidate(text) else {
            return
        }

        let expected = text
        let work = DispatchWorkItem { [weak self] in
            self?.fire(expected: expected, element: element)
        }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + .milliseconds(settings.debounceMs), execute: work)
    }

    private func fire(expected: String, element: AXUIElement) {
        pending = nil
        let settings = store.value
        guard settings.enabled else { return }

        let front = NSWorkspace.shared.frontmostApplication
        if settings.scope != "all", front?.bundleIdentifier != "com.apple.TextEdit" {
            return
        }

        guard let current = AXFocus.selectedText(element), current == expected else { return }
        guard let word = SelectionFilter.validate(current, maxLatin: settings.maxWordLength) else {
            Log.shared.write("filter reject len=\(current.count)")
            return
        }

        var context: String?
        if word.language == .en, settings.useContext,
           let range = AXFocus.selectedRange(element) {
            context = ContextExtractor.context(
                element: element,
                range: range,
                maxChars: settings.contextChars
            )
        }

        Log.shared.write("captured lang=\(word.language.rawValue) word=\(word.text) ctxLen=\(context?.count ?? 0)")
        delegate?.selectionWatcher(self, didCapture: word, context: context)
    }

    private func cancelPending() {
        pending?.cancel()
        pending = nil
    }
}
