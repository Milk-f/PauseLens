import Foundation

enum TranslationError: Error, LocalizedError, Equatable {
    case missingKey
    case unauthorized
    case insufficientBalance
    case rateLimited
    case server(Int)
    case network
    case timeout
    case badResponse

    var errorDescription: String? {
        switch self {
        case .missingKey: return "未設定 API 金鑰"
        case .unauthorized: return "API 金鑰無效"
        case .insufficientBalance: return "API 餘額不足"
        case .rateLimited: return "請求太頻繁，請稍後再試"
        case .server(let code): return "API 錯誤（\(code)）"
        case .network: return "網絡連線失敗"
        case .timeout: return "翻譯逾時"
        case .badResponse: return "翻譯結果格式異常"
        }
    }
}

final class Translator {
    private let store: SettingsStore
    private let session: URLSession
    private var cache: [String: (value: String, date: Date)] = [:]
    private let cacheLock = NSLock()

    init(store: SettingsStore) {
        self.store = store
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 15
        config.waitsForConnectivity = false
        config.httpAdditionalHeaders = ["Accept": "application/json"]
        session = URLSession(configuration: config)
    }

    func translate(text: String,
                   language: WordLanguage,
                   context: String?,
                   completion: @escaping (Result<String, TranslationError>) -> Void) {
        let settings = store.value
        let word = ValidatedWord(text: text, language: language)
        let effectiveContext = language == .en && settings.useContext
            ? context?.trimmingCharacters(in: .whitespacesAndNewlines)
            : nil
        let cacheKey = Self.cacheKey(word: word, context: effectiveContext)

        if let hit = cached(cacheKey) {
            Log.shared.write("cache hit lang=\(language.rawValue) word=\(text)")
            completion(.success(hit))
            return
        }

        guard let key = Credentials.key(named: settings.apiKeyName), !key.isEmpty else {
            Log.shared.write("API key missing name=\(settings.apiKeyName)")
            completion(.failure(.missingKey))
            return
        }

        guard let url = URL(string: settings.baseURL + "/chat/completions") else {
            completion(.failure(.badResponse))
            return
        }

        let body: [String: Any] = [
            "model": settings.model,
            "messages": Self.messages(for: word, context: effectiveContext),
            "temperature": 0.2,
            "max_tokens": 60,
            "stream": false
        ]
        guard let httpBody = try? JSONSerialization.data(withJSONObject: body) else {
            completion(.failure(.badResponse))
            return
        }

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 10
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        request.httpBody = httpBody

        Log.shared.write("API request lang=\(language.rawValue) word=\(text) ctxLen=\(effectiveContext?.count ?? 0) model=\(settings.model)")
        let started = Date()

        session.dataTask(with: request) { [weak self] data, response, error in
            guard let self else { return }
            let elapsed = Int(Date().timeIntervalSince(started) * 1000)

            if let error = error {
                let nsError = error as NSError
                let mapped: TranslationError = nsError.code == NSURLErrorTimedOut ? .timeout : .network
                Log.shared.write("API error word=\(text) \(nsError.domain)/\(nsError.code) \(elapsed)ms")
                completion(.failure(mapped))
                return
            }

            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                let mapped: TranslationError
                switch status {
                case 401: mapped = .unauthorized
                case 402: mapped = .insufficientBalance
                case 429: mapped = .rateLimited
                default: mapped = .server(status)
                }
                let snippet = data.flatMap { String(data: $0, encoding: .utf8) }?
                    .prefix(160) ?? ""
                Log.shared.write("API http \(status) word=\(text) \(elapsed)ms body=\(snippet)")
                completion(.failure(mapped))
                return
            }

            guard let content = Self.content(from: data),
                  let cleaned = Self.sanitize(content, for: word, convert: settings.convertToTraditional) else {
                Log.shared.write("API bad response word=\(text) \(elapsed)ms")
                completion(.failure(.badResponse))
                return
            }

            self.storeCache(cacheKey, cleaned)
            Log.shared.write("API ok word=\(text) result=\(cleaned) \(elapsed)ms")
            completion(.success(cleaned))
        }.resume()
    }

    // MARK: - 提示詞

    static let systemPromptZH = """
    你是繁體中文（香港）英漢詞典編輯。使用者會給你一個中文詞語。
    請給出最貼切的英文對應詞（1 至 2 個，意思必須不同），每個寫成「英文: 中文簡釋」，以「；」分隔。
    不要重複相同的中文簡釋；若只有一個貼切對應，只輸出一個。
    不要參考任何文章上下文；不要例句、解釋、引號、markdown。只輸出結果，例如：
    photo: 照片
    """

    static let systemPromptEN = """
    你是繁體中文（香港）英漢詞典編輯。使用者會給你一個英文單詞，以及它所在的句子（可能為空）。
    請給出該單詞在該句子語境下最貼切的繁體中文釋義（最多 2 個，以「；」分隔），可標註詞性（n./v./adj.）。
    不要英文單詞本身、例句、解釋、引號、markdown。只輸出結果，例如：格式
    若沒有句子，給最常見釋義。
    """

    static func messages(for word: ValidatedWord, context: String?) -> [[String: String]] {
        switch word.language {
        case .zh:
            return [
                ["role": "system", "content": systemPromptZH],
                ["role": "user", "content": "詞語：\(word.text)"]
            ]
        case .en:
            let ctx = context?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let user = ctx.isEmpty
                ? "單詞：\(word.text)"
                : "單詞：\(word.text)\n句子：\(ctx)"
            return [
                ["role": "system", "content": systemPromptEN],
                ["role": "user", "content": user]
            ]
        }
    }

    // MARK: - 回應處理

    static func content(from data: Data?) -> String? {
        guard let data,
              let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let choices = root["choices"] as? [[String: Any]],
              let message = choices.first?["message"] as? [String: Any],
              let content = message["content"] as? String else {
            return nil
        }
        return content
    }

    static func sanitize(_ raw: String, for word: ValidatedWord, convert: Bool = true) -> String? {
        var s = raw.replacingOccurrences(of: "\r\n", with: "\n")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }

        s = s.replacingOccurrences(of: "```", with: "")
        s = s.replacingOccurrences(of: "**", with: "")
        s = s.replacingOccurrences(of: "`", with: "")

        let prefixes = [
            "翻譯結果：", "翻譯結果:", "翻譯：", "翻譯:", "結果：", "結果:",
            "英文翻譯：", "中文翻譯：", "Translation:", "Result:"
        ]
        for prefix in prefixes where s.hasPrefix(prefix) {
            s = String(s.dropFirst(prefix.count)).trimmingCharacters(in: .whitespacesAndNewlines)
            break
        }

        if s.count >= 2, let first = s.first, let last = s.last,
           "\"'“”‘’".contains(first), "\"'“”‘’".contains(last) {
            s = String(s.dropFirst().dropLast()).trimmingCharacters(in: .whitespacesAndNewlines)
        }

        var lines = s.split(whereSeparator: { $0 == "\n" || $0 == "\r" })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        if lines.isEmpty { return nil }
        s = lines.joined(separator: "；")

        if word.language == .zh {
            var seen = Set<String>()
            var kept: [String] = []
            for part in s.split(separator: "；") {
                let entry = part.trimmingCharacters(in: .whitespaces)
                guard !entry.isEmpty else { continue }
                let gloss: String
                if let idx = entry.firstIndex(where: { $0 == ":" || $0 == "：" }) {
                    gloss = String(entry[entry.index(after: idx)...]).trimmingCharacters(in: .whitespaces)
                } else {
                    gloss = entry
                }
                if seen.contains(gloss) { continue }
                seen.insert(gloss)
                kept.append(entry)
            }
            s = kept.joined(separator: "；")
        }

        // 去掉模型多餘重複的原詞，例如「layout: 格式」或「格式：layout」
        let lower = s.lowercased()
        let sourceLower = word.text.lowercased()
        for separator in [": ", ":", "：", " → ", "->", " -> "] {
            let prefix = sourceLower + separator
            if lower.hasPrefix(prefix) {
                s = String(s.dropFirst(word.text.count + separator.count))
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                break
            }
        }

        while s.contains("  ") {
            s = s.replacingOccurrences(of: "  ", with: " ")
        }
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }

        if convert { s = traditionalize(s) }
        if s.count > 120 { s = String(s.prefix(120)) + "…" }
        return s
    }

    static func traditionalize(_ s: String) -> String {
        s.applyingTransform(StringTransform("Simplified-Traditional"), reverse: false) ?? s
    }

    // MARK: - 快取

    private static func cacheKey(word: ValidatedWord, context: String?) -> String {
        "\(word.language.rawValue)|\(word.text)|\(context?.hashValue ?? 0)"
    }

    private func cached(_ key: String) -> String? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        guard let entry = cache[key], Date().timeIntervalSince(entry.date) < 86_400 else { return nil }
        return entry.value
    }

    private func storeCache(_ key: String, _ value: String) {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        if cache.count > 500 { cache.removeAll() }
        cache[key] = (value, Date())
    }
}
