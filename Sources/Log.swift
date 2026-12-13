import Foundation

/// 簡單的檔案日誌。刻意不記錄 API 金鑰；句子上下文只記長度。
final class Log {
    static let shared = Log()

    let directoryURL: URL
    let fileURL: URL

    private let queue = DispatchQueue(label: "com.local.wordlens.log")
    private let formatter: DateFormatter

    private init() {
        if let custom = ProcessInfo.processInfo.environment["WORDLENS_LOG_DIR"], !custom.isEmpty {
            directoryURL = URL(fileURLWithPath: custom, isDirectory: true)
        } else {
            let library = FileManager.default.urls(for: .libraryDirectory, in: .userDomainMask)[0]
            directoryURL = library.appendingPathComponent("Logs/WordLens", isDirectory: true)
        }
        fileURL = directoryURL.appendingPathComponent("wordlens.log")
        formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss.SSS"
        formatter.locale = Locale(identifier: "en_US_POSIX")

        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        rotateIfNeeded()
    }

    func write(_ message: String) {
        let line = "[\(formatter.string(from: Date()))] \(message)\n"
        if ProcessInfo.processInfo.environment["WORDLENS_VERBOSE"] == "1" {
            FileHandle.standardError.write(Data(line.utf8))
        }
        queue.async { [fileURL] in
            guard let data = line.data(using: .utf8) else { return }
            if let handle = try? FileHandle(forWritingTo: fileURL) {
                defer { try? handle.close() }
                _ = try? handle.seekToEnd()
                try? handle.write(contentsOf: data)
            } else {
                try? data.write(to: fileURL)
            }
        }
    }

    /// Wait for queued writes; CLI paths call this before exit.
    func flush() {
        queue.sync {}
    }

    func recentLines(limit: Int) -> [String] {
        guard let text = try? String(contentsOf: fileURL, encoding: .utf8) else { return [] }
        let lines = text.split(separator: "\n", omittingEmptySubsequences: true).map(String.init)
        return Array(lines.suffix(limit))
    }

    private func rotateIfNeeded() {
        let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path)
        let size = (attrs?[.size] as? NSNumber)?.intValue ?? 0
        guard size > 2_000_000 else { return }
        let old = directoryURL.appendingPathComponent("wordlens.log.1")
        try? FileManager.default.removeItem(at: old)
        try? FileManager.default.moveItem(at: fileURL, to: old)
    }
}
