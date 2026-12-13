import Foundation

enum SelectionKind: String {
    case word
    case text
}

struct SelectionInput: Equatable {
    let text: String
    let sourceCode: String
    let targetCode: String
    let kind: SelectionKind

    var isWord: Bool { kind == .word }
    var sourceName: String { LanguageCatalog.fullName(for: sourceCode) }
    var targetName: String { LanguageCatalog.fullName(for: targetCode) }
    var directionLabel: String {
        "\(LanguageCatalog.shortName(for: sourceCode)) → \(LanguageCatalog.shortName(for: targetCode))"
    }
}

/// 把任意選取文字正規化，並自動偵測來源語言。單詞只有在中↔英時用詞典模式。
enum SelectionFilter {
    static let maxTextLength = 1000
    static let maxWordLengthDefault = 32

    static let edgeTrimSet = CharacterSet(charactersIn:
        " \t\r\n\"'“”‘’「」『』《》〈〉()（）[]【】,，.。;；:：!！?？、…")
    static let sentencePunctuation = CharacterSet(charactersIn: ".!?。！？;；,，:：、")
    static let particles: Set<Character> = ["的", "了", "嗎", "呢", "吧", "啊"]
    static let zhMaxLength = 4
    static let phrasePrefixes = ["看", "點", "按", "選", "開", "關", "複製", "取消", "展開", "收起",
                                  "翻譯", "設定", "儲存", "刪除", "新增", "查看", "點擊", "輕觸",
                                  "長按", "拖曳", "滑動", "載入", "執行", "返回", "輸入", "顯示",
                                  "隱藏", "已", "未", "正在", "把", "將", "被", "請"]
    static let phraseSuffixes = ["底部", "頂部", "左側", "右側", "中間", "上方", "下方",
                                  "全文", "內容", "功能", "選項", "畫面", "視窗", "按鈕"]

    static func validate(_ raw: String,
                         maxLatin: Int = maxWordLengthDefault,
                         targetPreference: String = "auto") -> SelectionInput? {
        var s = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        guard s.count <= maxTextLength else { return nil }
        guard !isURLOrEmail(s) else { return nil }
        guard containsLetter(s) else { return nil }

        let source = LanguageDetector.detect(s).code
        let target = LanguageCatalog.target(for: source, preference: targetPreference)

        let token = s
            .trimmingCharacters(in: edgeTrimSet)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let noWhitespace = token.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
        let noSentencePunctuation = token.rangeOfCharacter(from: sentencePunctuation) == nil

        if noWhitespace, noSentencePunctuation, !token.isEmpty {
            if source == "en", target == "zh-Hant", isLatinOnly(token), token.count <= maxLatin,
               token.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }) {
                return SelectionInput(text: token, sourceCode: source, targetCode: target, kind: .word)
            }
            if LanguageCatalog.isChinese(source), target == "en", isHanOnly(token), token.count <= zhMaxLength {
                let chars = Array(token)
                // 3–4 字中文常是片語／UI 標籤；用動詞前綴或方位／內容後綴避免把「看全文」「點卡片」當單詞。
                let looksPhrase = chars.count > 1 && (
                    phrasePrefixes.contains(where: { token.hasPrefix($0) }) ||
                    phraseSuffixes.contains(where: { token.hasSuffix($0) })
                )
                if !looksPhrase && (chars.count <= 2 || !chars.contains(where: { particles.contains($0) })) {
                    return SelectionInput(text: token, sourceCode: source, targetCode: target, kind: .word)
                }
            }
        }

        return SelectionInput(text: s, sourceCode: source, targetCode: target, kind: .text)
    }

    static func looksLikeCandidate(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.count <= maxTextLength else { return false }
        guard !isURLOrEmail(s) else { return false }
        return containsLetter(s)
    }

    static func containsLetter(_ s: String) -> Bool {
        s.unicodeScalars.contains { CharacterSet.letters.contains($0) }
    }

    static func isURLOrEmail(_ s: String) -> Bool {
        let lower = s.lowercased()
        if lower.hasPrefix("http://") || lower.hasPrefix("https://") || lower.hasPrefix("www.") {
            return true
        }
        if s.contains("@"), !s.contains(" "), s.contains(".") {
            return true
        }
        return false
    }

    static func isHan(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x3400...0x4DBF, 0x4E00...0x9FFF, 0xF900...0xFAFF, 0x20000...0x2FA1F:
            return true
        default:
            return false
        }
    }

    static func isLatinCharacter(_ ch: Character) -> Bool {
        if ch == "'" || ch == "-" || ch == "’" { return true }
        for scalar in ch.unicodeScalars {
            switch scalar.value {
            case 0x0041...0x005A, 0x0061...0x007A, 0x00C0...0x024F,
                 0x1E00...0x1EFF, 0x0300...0x036F:
                continue
            default:
                return false
            }
        }
        return !ch.unicodeScalars.isEmpty
    }

    private static func isHanOnly(_ s: String) -> Bool {
        for ch in s {
            guard let scalar = ch.unicodeScalars.first, isHan(scalar) else { return false }
        }
        return !s.isEmpty
    }

    private static func isLatinOnly(_ s: String) -> Bool {
        for ch in s {
            guard isLatinCharacter(ch) else { return false }
        }
        return !s.isEmpty
    }
}
