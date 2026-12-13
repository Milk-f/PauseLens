import Foundation
import NaturalLanguage

struct DetectedLanguage {
    let code: String

    var isChinese: Bool { LanguageCatalog.isChinese(code) }
}

enum LanguageCatalog {
    static func isChinese(_ code: String) -> Bool {
        code.hasPrefix("zh")
    }

    static func fullName(for code: String) -> String {
        switch code {
        case "zh-Hans", "zh-Hant", "zh": return "中文"
        case "en": return "英文"
        case "ja": return "日文"
        case "ko": return "韓文"
        case "ru": return "俄文"
        case "uk": return "烏克蘭文"
        case "bg": return "保加利亞文"
        case "sr": return "塞爾維亞文"
        case "mk": return "馬其頓文"
        case "kk": return "哈薩克文"
        case "th": return "泰文"
        case "fr": return "法文"
        case "de": return "德文"
        case "es": return "西班牙文"
        case "it": return "義大利文"
        case "pt": return "葡萄牙文"
        case "vi": return "越南文"
        case "id": return "印尼文"
        case "nl": return "荷蘭文"
        case "pl": return "波蘭文"
        case "tr": return "土耳其文"
        case "ar": return "阿拉伯文"
        case "he": return "希伯來文"
        case "hi": return "印地文"
        case "el": return "希臘文"
        default: return "外語"
        }
    }

    static func shortName(for code: String) -> String {
        switch code {
        case "zh-Hans", "zh-Hant", "zh": return "中"
        case "en": return "英"
        case "ja": return "日"
        case "ko": return "韓"
        case "ru": return "俄"
        case "uk": return "烏"
        case "bg": return "保"
        case "sr": return "塞"
        case "mk": return "馬"
        case "kk": return "哈"
        case "th": return "泰"
        case "fr": return "法"
        case "de": return "德"
        case "es": return "西"
        case "it": return "義"
        case "pt": return "葡"
        case "vi": return "越"
        case "id": return "印"
        case "nl": return "荷"
        case "pl": return "波"
        case "tr": return "土"
        case "ar": return "阿"
        case "he": return "希"
        case "hi": return "印地"
        case "el": return "希"
        default: return "外"
        }
    }

    static func target(for source: String, preference: String) -> String {
        let preferred: String
        switch preference {
        case "zh-Hant":
            preferred = "zh-Hant"
        case "en":
            preferred = "en"
        default:
            preferred = isChinese(source) ? "en" : "zh-Hant"
        }
        if preferred == source || (isChinese(preferred) && isChinese(source)) {
            if isChinese(source) { return "en" }
            if source == "en" { return "zh-Hant" }
        }
        return preferred
    }
}

enum LanguageDetector {
    static func detect(_ text: String) -> DetectedLanguage {
        let scalars = text.unicodeScalars
        let hasKana = scalars.contains { (0x3040...0x30FF).contains($0.value) || (0x31F0...0x31FF).contains($0.value) }
        let hasHangul = scalars.contains { (0x1100...0x11FF).contains($0.value) || (0x3130...0x318F).contains($0.value) || (0xAC00...0xD7AF).contains($0.value) }
        let hasThai = scalars.contains { (0x0E00...0x0E7F).contains($0.value) }
        let hasCyrillic = scalars.contains { (0x0400...0x04FF).contains($0.value) }
        let hasArabic = scalars.contains { (0x0600...0x06FF).contains($0.value) || (0x0750...0x077F).contains($0.value) }
        let hasHebrew = scalars.contains { (0x0590...0x05FF).contains($0.value) }
        let hasDevanagari = scalars.contains { (0x0900...0x097F).contains($0.value) }
        let hasGreek = scalars.contains { (0x0370...0x03FF).contains($0.value) }
        let hasHan = scalars.contains { SelectionFilter.isHan($0) }
        let hasLatin = scalars.contains { (0x0041...0x005A).contains($0.value) || (0x0061...0x007A).contains($0.value) || (0x00C0...0x024F).contains($0.value) }

        if hasKana { return DetectedLanguage(code: "ja") }
        if hasHangul { return DetectedLanguage(code: "ko") }
        if hasThai { return DetectedLanguage(code: "th") }
        if hasCyrillic {
            if let top = recognized(text), ["uk", "bg", "sr", "mk", "kk"].contains(top.code), top.confidence >= 0.6 {
                return DetectedLanguage(code: top.code)
            }
            return DetectedLanguage(code: "ru")
        }
        if hasArabic { return DetectedLanguage(code: "ar") }
        if hasHebrew { return DetectedLanguage(code: "he") }
        if hasDevanagari { return DetectedLanguage(code: "hi") }
        if hasGreek { return DetectedLanguage(code: "el") }

        if hasHan {
            // 漢字-only 的日文（日本語 0.58、東京 0.91）與中文（格式 0.21）分界；
            // 0.5 可救回 日本語，又不會誤傷常見中文詞。会社 0.32 屬真正歧義，保留中文。
            if let top = recognized(text), top.code == "ja", top.confidence >= 0.5 {
                return DetectedLanguage(code: "ja")
            }
            return DetectedLanguage(code: "zh-Hant")
        }

        if hasLatin {
            let digits = scalars.filter { CharacterSet.decimalDigits.contains($0) }.count
            if digits > 0, Double(digits) / Double(max(1, text.count)) >= 0.2 {
                return DetectedLanguage(code: "en")
            }
            guard let top = recognized(text) else {
                return DetectedLanguage(code: "en")
            }
            if top.code == "en" || top.confidence < 0.55 || text.count < 5 {
                return DetectedLanguage(code: "en")
            }
            // 印尼文／馬來文對短英文街名容易過度自信；低於 0.75 時視為英文。
            if ["id", "ms", "tl"].contains(top.code), top.confidence < 0.75 {
                return DetectedLanguage(code: "en")
            }
            return DetectedLanguage(code: top.code)
        }

        if let top = recognized(text) {
            return DetectedLanguage(code: top.code)
        }
        return DetectedLanguage(code: "und")
    }

    private static func recognized(_ text: String) -> (code: String, confidence: Double)? {
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(text)
        let hypotheses = recognizer.languageHypotheses(withMaximum: 1)
        guard let top = hypotheses.max(by: { $0.value < $1.value }) else { return nil }
        return (top.key.rawValue, top.value)
    }
}
