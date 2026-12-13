import Foundation

enum WordLanguage: String {
    case zh
    case en

    var displayName: String { self == .zh ? "中" : "英" }
    var otherDisplayName: String { self == .zh ? "英" : "中" }
    var directionLabel: String { "\(displayName) → \(otherDisplayName)" }
}

enum SelectionKind: String {
    case word
    case text
}

struct SelectionInput: Equatable {
    let text: String
    let language: WordLanguage
    let kind: SelectionKind

    var directionLabel: String { language.directionLabel }
    var isWord: Bool { kind == .word }
}

/// 把任意選取文字正規化；不再限制單詞。句子、段落都會回傳 `.text`。
enum SelectionFilter {
    static let maxTextLength = 1000
    static let maxWordLengthDefault = 32

    static let edgeTrimSet = CharacterSet(charactersIn:
        " \t\r\n\"'“”‘’「」『』《》〈〉()（）[]【】,，.。;；:：!！?？、…")
    static let sentencePunctuation = CharacterSet(charactersIn: ".!?。！？;；,，:：、")
    static let particles: Set<Character> = ["的", "了", "嗎", "呢", "吧", "啊"]
    static let zhMaxLength = 6

    static func validate(_ raw: String, maxLatin: Int = maxWordLengthDefault) -> SelectionInput? {
        var s = raw
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        guard s.count <= maxTextLength else { return nil }
        guard !isURLOrEmail(s) else { return nil }

        var hanCount = 0
        var latinCount = 0
        for ch in s {
            if let scalar = ch.unicodeScalars.first, isHan(scalar) {
                hanCount += 1
            } else if isLatinCharacter(ch),
                      ch.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }) {
                latinCount += 1
            }
        }
        guard hanCount > 0 || latinCount > 0 else { return nil }

        let language: WordLanguage
        if hanCount > 0 && latinCount == 0 {
            language = .zh
        } else if latinCount > 0 && hanCount == 0 {
            language = .en
        } else {
            language = hanCount >= latinCount ? .zh : .en
        }

        let token = s
            .trimmingCharacters(in: edgeTrimSet)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let noWhitespace = token.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
        let noSentencePunctuation = token.rangeOfCharacter(from: sentencePunctuation) == nil

        if !token.isEmpty, noWhitespace, noSentencePunctuation {
            if isHanOnly(token), token.count <= zhMaxLength {
                let chars = Array(token)
                if chars.count <= 2 || !chars.contains(where: { particles.contains($0) }) {
                    return SelectionInput(text: token, language: .zh, kind: .word)
                }
            }
            if isLatinOnly(token), token.count <= maxLatin,
               token.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }) {
                return SelectionInput(text: token, language: .en, kind: .word)
            }
        }

        return SelectionInput(text: s, language: language, kind: .text)
    }

    /// 便宜的先導判斷：任何有文字內容的選取都值得啟動 debounce。
    static func looksLikeCandidate(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.count <= maxTextLength else { return false }
        guard !isURLOrEmail(s) else { return false }
        var hasContent = false
        for ch in s {
            if let scalar = ch.unicodeScalars.first, isHan(scalar) {
                hasContent = true
                break
            }
            if isLatinCharacter(ch),
               ch.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }) {
                hasContent = true
                break
            }
        }
        return hasContent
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
