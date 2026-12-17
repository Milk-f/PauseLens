import Foundation

struct AppSettings: Codable {
    var enabled: Bool = true
    var debounceMs: Int = 3000
    var displayMs: Int = 10000
    var pollMs: Int = 400
    var useContext: Bool = true
    var targetLanguage: String = "auto"   // "auto" | "zh-Hant" | "en"
    var contextChars: Int = 320
    var maxWordLength: Int = 32
    var convertToTraditional: Bool = true
    var margin: Double = 20
    var maxWidth: Double = 560
    var baseURL: String = "https://api.deepseek.com"
    var model: String = "deepseek-chat"
    var apiKeyName: String = "DEEPSEEK_API_KEY"
    /// 使用者自訂的翻譯風格／領域指令（可為空）。屬受信任設定，不進日誌。
    var customInstruction: String = ""
    /// 術語表：每行「原文 => 譯文」，也接受 = 或 →；屬受信任設定，不進日誌。
    var glossary: String = ""

    init() {}

    enum CodingKeys: String, CodingKey {
        case enabled, debounceMs, displayMs, pollMs, useContext, contextChars, targetLanguage
        case maxWordLength, convertToTraditional, margin, maxWidth, baseURL, model, apiKeyName
        case customInstruction, glossary
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()
        enabled = try c.decodeIfPresent(Bool.self, forKey: .enabled) ?? d.enabled
        debounceMs = try c.decodeIfPresent(Int.self, forKey: .debounceMs) ?? d.debounceMs
        displayMs = try c.decodeIfPresent(Int.self, forKey: .displayMs) ?? d.displayMs
        pollMs = try c.decodeIfPresent(Int.self, forKey: .pollMs) ?? d.pollMs
        useContext = try c.decodeIfPresent(Bool.self, forKey: .useContext) ?? d.useContext
        targetLanguage = try c.decodeIfPresent(String.self, forKey: .targetLanguage) ?? d.targetLanguage
        contextChars = try c.decodeIfPresent(Int.self, forKey: .contextChars) ?? d.contextChars
        maxWordLength = try c.decodeIfPresent(Int.self, forKey: .maxWordLength) ?? d.maxWordLength
        convertToTraditional = try c.decodeIfPresent(Bool.self, forKey: .convertToTraditional) ?? d.convertToTraditional
        margin = try c.decodeIfPresent(Double.self, forKey: .margin) ?? d.margin
        maxWidth = try c.decodeIfPresent(Double.self, forKey: .maxWidth) ?? d.maxWidth
        baseURL = try c.decodeIfPresent(String.self, forKey: .baseURL) ?? d.baseURL
        model = try c.decodeIfPresent(String.self, forKey: .model) ?? d.model
        apiKeyName = try c.decodeIfPresent(String.self, forKey: .apiKeyName) ?? d.apiKeyName
        customInstruction = try c.decodeIfPresent(String.self, forKey: .customInstruction) ?? d.customInstruction
        glossary = try c.decodeIfPresent(String.self, forKey: .glossary) ?? d.glossary
    }

    mutating func clamp() {
        // 0 means "no delay" (selected directly in the UI); every other value
        // keeps the historical 1000–10000 ms range, so existing behavior is preserved.
        if debounceMs != 0 {
            debounceMs = min(max(debounceMs, 1000), 10000)
        }
        displayMs = min(max(displayMs, 3000), 60000)
        pollMs = min(max(pollMs, 200), 2000)
        contextChars = min(max(contextChars, 80), 800)
        maxWordLength = min(max(maxWordLength, 8), 64)
        margin = min(max(margin, 0), 200)
        maxWidth = min(max(maxWidth, 240), 900)
        if !["auto", "zh-Hant", "en"].contains(targetLanguage) { targetLanguage = "auto" }
        if baseURL.isEmpty { baseURL = "https://api.deepseek.com" }
        while baseURL.hasSuffix("/") { baseURL.removeLast() }
        if model.isEmpty { model = "deepseek-chat" }
        if apiKeyName.isEmpty { apiKeyName = "DEEPSEEK_API_KEY" }
        if customInstruction.count > 2000 { customInstruction = String(customInstruction.prefix(2000)) }
        if glossary.count > 8000 { glossary = String(glossary.prefix(8000)) }
    }

    static var configURL: URL {
        if let p = ProcessInfo.processInfo.environment["WORDLENS_CONFIG"], !p.isEmpty {
            return URL(fileURLWithPath: p)
        }
        let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        return support.appendingPathComponent("WordLens", isDirectory: true)
            .appendingPathComponent("config.json")
    }

    static func load() -> AppSettings {
        var s: AppSettings
        if let data = try? Data(contentsOf: configURL),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            s = decoded
        } else {
            s = AppSettings()
        }
        s.clamp()
        return s
    }

    func save() {
        let url = AppSettings.configURL
        let dir = url.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? enc.encode(self) else { return }
        try? data.write(to: url, options: .atomic)
    }

    /// 對使用者顯示的設定摘要（不含任何金鑰）
    func debugSummary() -> String {
        """
        enabled=\(enabled) debounceMs=\(debounceMs) displayMs=\(displayMs) pollMs=\(pollMs)
        useContext=\(useContext) targetLanguage=\(targetLanguage) contextChars=\(contextChars) maxWordLength=\(maxWordLength)
        convertToTraditional=\(convertToTraditional) margin=\(margin) maxWidth=\(maxWidth)
        baseURL=\(baseURL) model=\(model) apiKeyName=\(apiKeyName)
        customInstructionChars=\(customInstruction.count) glossaryChars=\(glossary.count)
        """
    }
}

final class SettingsStore {
    private(set) var value: AppSettings

    init() {
        value = AppSettings.load()
    }

    func update(_ block: (inout AppSettings) -> Void) {
        var v = value
        block(&v)
        v.clamp()
        value = v
        v.save()
    }

    func reload() {
        value = AppSettings.load()
    }
}
