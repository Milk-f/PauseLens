import Foundation

enum WordLanguage: String {
    case zh
    case en

    var displayName: String { self == .zh ? "中" : "英" }
    var otherDisplayName: String { self == .zh ? "英" : "中" }

    var directionLabel: String { "\(displayName) → \(otherDisplayName)" }
}

struct ValidatedWord: Equatable {
    let text: String
    let language: WordLanguage
}

/// 判斷「這是不是一個可以翻譯的單詞」。啟發式：只接受單一英文詞或 1–6 個漢字。
enum SelectionFilter {
    static let edgeTrimSet = CharacterSet(charactersIn:
        " \t\r\n\"'“”‘’「」『』《》〈〉()（）[]【】,，.。;；:：!！?？、…")
    static let cjkPunctuation = CharacterSet(charactersIn:
        "，。！？；：、（）「」『』《》〈〉…—·")
    static let particles: Set<Character> = ["的", "了", "嗎", "呢", "吧", "啊"]

    static let zhMaxLength = 6

    static func validate(_ raw: String, maxLatin: Int = 32) -> ValidatedWord? {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        s = s.trimmingCharacters(in: edgeTrimSet)
        s = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty else { return nil }
        // 快速上限，避免處理整份文件
        guard s.count <= max(maxLatin, zhMaxLength) + 16 else { return nil }
        guard s.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return nil }
        guard s.rangeOfCharacter(from: .decimalDigits) == nil else { return nil }
        guard s.rangeOfCharacter(from: cjkPunctuation) == nil else { return nil }

        var hasHan = false
        var hasLatin = false
        var hasLetter = false
        var hasOther = false

        for ch in s {
            if let scalar = ch.unicodeScalars.first, isHan(scalar) {
                hasHan = true
            } else if isLatinCharacter(ch) {
                hasLatin = true
                if ch.unicodeScalars.contains(where: { CharacterSet.letters.contains($0) }) {
                    hasLetter = true
                }
            } else {
                hasOther = true
            }
        }

        if hasOther || (hasHan && hasLatin) { return nil }
        if hasHan {
            let chars = Array(s)
            guard chars.count <= zhMaxLength else { return nil }
            if chars.count >= 4, chars.contains(where: { particles.contains($0) }) { return nil }
            return ValidatedWord(text: s, language: .zh)
        }
        if hasLatin {
            guard hasLetter, s.count <= maxLatin else { return nil }
            return ValidatedWord(text: s, language: .en)
        }
        return nil
    }

    /// 便宜的先導判斷：值不值得啟動 3 秒計時器（完整驗證在計時器觸發時做）。
    static func looksLikeCandidate(_ raw: String) -> Bool {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !s.isEmpty, s.count <= 40 else { return false }
        guard s.rangeOfCharacter(from: .whitespacesAndNewlines) == nil else { return false }
        guard s.rangeOfCharacter(from: .decimalDigits) == nil else { return false }
        guard s.rangeOfCharacter(from: CharacterSet(charactersIn: "，。！？；：、")) == nil else { return false }
        return true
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
}
