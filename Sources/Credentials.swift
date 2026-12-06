import Foundation

/// 金鑰來源，依優先序：Keychain（主視窗設定）→ WORDLENS_API_KEY → 指定名稱的環境變數 → DSH 憑證。
enum KeySource {
    case keychain
    case envOverride
    case envNamed(String)
    case dsh(String)
    case none

    func label(for name: String) -> String {
        switch self {
        case .keychain: return "Keychain（主視窗設定）"
        case .envOverride: return "環境變數 WORDLENS_API_KEY"
        case .envNamed: return "環境變數 \(name)"
        case .dsh: return "DSH 憑證（\(name)）"
        case .none: return "未設定"
        }
    }
}

/// 從環境變數、Keychain 或 DSH 憑證檔取得 API 金鑰。永不記錄金鑰內容。
enum Credentials {
    static var credentialsPath: String {
        if let p = ProcessInfo.processInfo.environment["WORDLENS_CREDENTIALS"], !p.isEmpty {
            return p
        }
        return ("~/.dsh/.credentials.yaml" as NSString).expandingTildeInPath
    }

    static func key(named name: String) -> String? {
        if let keychain = KeychainKey.load() {
            return keychain
        }
        if let override = ProcessInfo.processInfo.environment["WORDLENS_API_KEY"] {
            let trimmed = override.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        if let env = ProcessInfo.processInfo.environment[name] {
            let trimmed = env.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
        }
        guard let text = try? String(contentsOfFile: credentialsPath, encoding: .utf8) else {
            return nil
        }
        return parse(text: text, named: name)
    }

    static func source(named name: String) -> KeySource {
        if KeychainKey.load() != nil { return .keychain }
        if let override = ProcessInfo.processInfo.environment["WORDLENS_API_KEY"],
           !override.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .envOverride
        }
        if let env = ProcessInfo.processInfo.environment[name],
           !env.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return .envNamed(name)
        }
        if let text = try? String(contentsOfFile: credentialsPath, encoding: .utf8),
           parse(text: text, named: name) != nil {
            return .dsh(name)
        }
        return .none
    }

    /// 以行首 `NAME:` 形式解析，容忍 `refs:` 縮排、引號與前後空白。
    static func parse(text: String, named name: String) -> String? {
        let prefix = name + ":"
        for raw in text.split(separator: "\n", omittingEmptySubsequences: false) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            guard line.hasPrefix(prefix) else { continue }
            var value = String(line.dropFirst(prefix.count))
                .trimmingCharacters(in: .whitespaces)
            if value.count >= 2
                && ((value.hasPrefix("\"") && value.hasSuffix("\""))
                    || (value.hasPrefix("'") && value.hasSuffix("'"))) {
                value = String(value.dropFirst().dropLast())
            }
            value = value.trimmingCharacters(in: .whitespaces)
            if !value.isEmpty { return value }
        }
        return nil
    }

    static func hasKey(named name: String) -> Bool {
        key(named: name) != nil
    }
}
