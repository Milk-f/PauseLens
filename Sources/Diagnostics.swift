import AppKit
import ApplicationServices

enum Diagnostics {
    static func report(store: SettingsStore) -> String {
        var lines: [String] = []
        let version = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String) ?? "dev"
        lines.append("WordLens diagnostics")
        lines.append("time: \(ISO8601DateFormatter().string(from: Date()))")
        lines.append("version: \(version)")
        lines.append("os: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        lines.append("axTrusted: \(AXIsProcessTrusted())")

        let front = NSWorkspace.shared.frontmostApplication
        lines.append("frontmost: \(front?.localizedName ?? "-") / \(front?.bundleIdentifier ?? "-")")

        let textEdit = NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.TextEdit").first
        lines.append("textEditRunning: \(textEdit != nil)")

        let settings = store.value
        let hasKey = Credentials.hasKey(named: settings.apiKeyName)
        lines.append("keyPresent(\(settings.apiKeyName)): \(hasKey)")
        let keySource = Credentials.source(named: settings.apiKeyName)
        lines.append("keySource(\(settings.apiKeyName)): \(keySource.label(for: settings.apiKeyName))")
        lines.append("configPath: \(AppSettings.configURL.path)")
        lines.append("config:")
        lines.append(settings.debugSummary())

        if let element = AXFocus.element() {
            lines.append("focused role: \(AXFocus.role(element) ?? "-") subrole: \(AXFocus.subrole(element) ?? "-")")
            lines.append("focused pid: \(AXFocus.pid(element).map(String.init) ?? "-")")
            lines.append("focused title: \(AXFocus.title(element) ?? "-")")
            let selected = AXFocus.selectedText(element)
            lines.append("selected length: \(selected?.count ?? -1)")
            if let selected { lines.append("selected preview: \(preview(selected))") }
            if let range = AXFocus.selectedRange(element) {
                lines.append("selected range: location=\(range.location) length=\(range.length)")
                if let context = ContextExtractor.context(element: element, range: range, maxChars: settings.contextChars) {
                    lines.append("context length: \(context.count)")
                    lines.append("context preview: \(preview(context))")
                }
            }
        } else {
            lines.append("focused element: unavailable")
        }

        lines.append("logPath: \(Log.shared.fileURL.path)")
        lines.append("recent log:")
        lines.append(contentsOf: Log.shared.recentLines(limit: 40))
        return lines.joined(separator: "\n")
    }

    static func writeAndReveal(store: SettingsStore) {
        let text = report(store: store)
        let url = Log.shared.directoryURL.appendingPathComponent("diagnose.txt")
        try? text.write(to: url, atomically: true, encoding: .utf8)
        Log.shared.write("diagnostics written to \(url.path)")
        NSWorkspace.shared.open(Log.shared.directoryURL)
    }

    private static func preview(_ text: String) -> String {
        let oneLine = text
            .replacingOccurrences(of: "\n", with: "⏎")
            .replacingOccurrences(of: "\r", with: "")
        return String(oneLine.prefix(120))
    }
}
