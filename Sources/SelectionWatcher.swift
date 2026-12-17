import AppKit
import ApplicationServices

protocol SelectionWatcherDelegate: AnyObject {
    func selectionWatcher(_ watcher: SelectionWatcher, didCapture input: SelectionInput, context: String?)
    func selectionWatcherDidLoseSelection(_ watcher: SelectionWatcher)
}

/// 每 pollMs 讀一次系統焦點元素的選取文字，任何 App 都適用。
/// 選取改變時重設 debounce；密碼欄位與本 App 自己的視窗會被忽略。
final class SelectionWatcher {
    weak var delegate: SelectionWatcherDelegate?
    private let store: SettingsStore
    private let ownPid = ProcessInfo.processInfo.processIdentifier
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
        Log.shared.write("watcher started poll=\(store.value.pollMs)ms allApps axTrusted=\(AXIsProcessTrusted())")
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

    func captureNow() -> (input: SelectionInput, context: String?)? {
        guard AXIsProcessTrusted() else { return nil }
        guard let element = AXFocus.element(),
              let pid = AXFocus.pid(element),
              pid != ownPid,
              !AXFocus.isSecure(element) else {
            return nil
        }
        guard let raw = selectedText(of: element),
              let input = SelectionFilter.validate(raw, maxLatin: store.value.maxWordLength, targetPreference: store.value.targetLanguage) else {
            return nil
        }
        return (input, context(for: input, element: element))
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
            clearSelectionIfNeeded()
            return
        }

        guard let element = AXFocus.element(),
              let pid = AXFocus.pid(element),
              pid != ownPid,
              !AXFocus.isSecure(element) else {
            clearSelectionIfNeeded()
            return
        }

        let text = selectedText(of: element) ?? ""
        guard text != lastText else { return }
        lastText = text
        cancelPending()
        delegate?.selectionWatcherDidLoseSelection(self)

        guard SelectionFilter.looksLikeCandidate(text) else { return }

        let expected = text
        // 0 ms means no debounce delay. Fire immediately after detection rather
        // than scheduling a zero-millisecond work item; polling (pollMs) stays
        // unchanged and only applies before this point.
        if settings.debounceMs <= 0 {
            fire(expected: expected, element: element)
            return
        }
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

        guard let pid = AXFocus.pid(element), pid != ownPid, !AXFocus.isSecure(element) else {
            return
        }
        guard let current = selectedText(of: element), current == expected else { return }
        guard let input = SelectionFilter.validate(current, maxLatin: settings.maxWordLength, targetPreference: settings.targetLanguage) else {
            Log.shared.write("filter reject len=\(current.count)")
            return
        }

        let context = context(for: input, element: element)
        if input.isWord {
            Log.shared.write("captured kind=word \(input.sourceCode)->\(input.targetCode) word=\(input.text) ctxLen=\(context?.count ?? 0)")
        } else {
            Log.shared.write("captured kind=text \(input.sourceCode)->\(input.targetCode) len=\(input.text.count) ctxLen=\(context?.count ?? 0)")
        }
        delegate?.selectionWatcher(self, didCapture: input, context: context)
    }

    private func context(for input: SelectionInput, element: AXUIElement) -> String? {
        guard input.isWord, input.sourceCode == "en", input.targetCode == "zh-Hant", store.value.useContext,
              let range = AXFocus.selectedRange(element) else {
            return nil
        }
        return ContextExtractor.context(
            element: element,
            range: range,
            maxChars: store.value.contextChars
        )
    }

    private func selectedText(of element: AXUIElement) -> String? {
        if let text = AXFocus.selectedText(element), !text.isEmpty {
            return text
        }
        return AXFocus.selectedTextFallback(element)
    }

    private func clearSelectionIfNeeded() {
        guard !lastText.isEmpty else { return }
        lastText = ""
        cancelPending()
        delegate?.selectionWatcherDidLoseSelection(self)
    }

    private func cancelPending() {
        pending?.cancel()
        pending = nil
    }
}
