import AppKit
import ApplicationServices

/// 讀取目前焦點元素的 AX 選取資訊，並抽取所在句子作英翻中上下文。
enum ContextExtractor {
    static func sentence(in text: NSString, around range: NSRange, maxChars: Int) -> String? {
        let length = text.length
        guard length > 0, range.location != NSNotFound else { return nil }
        let selStart = max(0, min(range.location, length))
        let selEnd = max(selStart, min(range.location + range.length, length))

        var start = selStart
        while start > 0 {
            let c = text.character(at: start - 1)
            if isBoundary(c) { break }
            start -= 1
        }

        var end = selEnd
        while end < length {
            let c = text.character(at: end)
            end += 1
            if isBoundary(c) { break }
        }

        while start < end, isWhitespace(text.character(at: start)) { start += 1 }
        while end > start, isWhitespace(text.character(at: end - 1)) { end -= 1 }
        guard end > start else { return nil }

        if end - start > maxChars {
            let excess = (end - start) - maxChars
            start += excess / 2
            end -= excess - excess / 2
        }

        var s = text.substring(with: NSRange(location: start, length: end - start))
        s = s.replacingOccurrences(of: "\r", with: " ")
        s = s.replacingOccurrences(of: "\n", with: " ")
        s = s.replacingOccurrences(of: "\t", with: " ")
        s = s.trimmingCharacters(in: .whitespaces)
        return s.isEmpty ? nil : s
    }

    static func context(element: AXUIElement, range: NSRange, maxChars: Int) -> String? {
        if let full = AXFocus.value(of: element), full.utf16.count <= 500_000 {
            return sentence(in: full as NSString, around: range, maxChars: maxChars)
        }
        if let (partial, offset) = parameterizedString(element: element, around: range, span: maxChars) {
            let local = NSRange(location: max(0, range.location - offset), length: range.length)
            return sentence(in: partial as NSString, around: local, maxChars: maxChars)
        }
        return nil
    }

    private static func parameterizedString(element: AXUIElement, around range: NSRange, span: Int) -> (String, Int)? {
        let start = max(0, range.location - span)
        var cfRange = CFRange(location: start, length: range.length + span * 2)
        guard let axRange = AXValueCreate(.cfRange, &cfRange) else { return nil }
        var out: CFTypeRef?
        let err = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            axRange,
            &out
        )
        guard err == .success, let text = out as? String else { return nil }
        return (text, start)
    }

    private static func isBoundary(_ c: unichar) -> Bool {
        switch c {
        case 0x2E, 0x21, 0x3F, 0x3002, 0xFF01, 0xFF1F, 0x0A, 0x0D: // . ! ? 。 ！ ？ \n \r
            return true
        default:
            return false
        }
    }

    private static func isWhitespace(_ c: unichar) -> Bool {
        guard let scalar = Unicode.Scalar(c) else { return false }
        return CharacterSet.whitespacesAndNewlines.contains(scalar)
    }
}

/// 對 Accessibility API 的薄封裝，全部回傳 nil 而不丟錯。
enum AXFocus {
    static func trusted() -> Bool {
        AXIsProcessTrusted()
    }

    static func element() -> AXUIElement? {
        let system = AXUIElementCreateSystemWide()
        // 目標 App 若卡住（Electron renderer、遠端桌面），AX 呼叫會阻塞主執行緒數秒。
        // 把訊息逾時縮到 0.25 秒，寧可這一次讀不到，也不要讓整個 App 卡死。
        _ = AXUIElementSetMessagingTimeout(system, 0.25)
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &value)
        guard err == .success, let v = value, isAXElement(v) else { return nil }
        let element = (v as! AXUIElement)
        _ = AXUIElementSetMessagingTimeout(element, 0.25)
        return element
    }

    static func selectedText(_ element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXSelectedTextAttribute as CFString, &value)
        guard err == .success else { return nil }
        return value as? String
    }

    static func selectedRange(_ element: AXUIElement) -> NSRange? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &value)
        guard err == .success, let v = value, isAXValue(v) else { return nil }
        var range = CFRange()
        guard AXValueGetValue((v as! AXValue), .cfRange, &range) else { return nil }
        return NSRange(location: range.location, length: range.length)
    }

    static func value(of element: AXUIElement) -> String? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, kAXValueAttribute as CFString, &value)
        guard err == .success else { return nil }
        return value as? String
    }

    static func isSecure(_ element: AXUIElement) -> Bool {
        if subrole(element) == "AXSecureTextField" { return true }
        if role(element) == "AXSecureTextField" { return true }
        let roleDescription = stringAttribute(element, "AXRoleDescription")?.lowercased() ?? ""
        if roleDescription.contains("secure") || roleDescription.contains("password") {
            return true
        }
        return false
    }

    /// 有些 App 不提供 AXSelectedText，改用選取範圍 + 全文/參數化屬性取子字串。
    static func selectedTextFallback(_ element: AXUIElement) -> String? {
        guard let range = selectedRange(element), range.length > 0 else { return nil }
        if let full = value(of: element) {
            let ns = full as NSString
            if range.location + range.length <= ns.length {
                return ns.substring(with: range)
            }
        }
        var cfRange = CFRange(location: range.location, length: range.length)
        guard let axRange = AXValueCreate(.cfRange, &cfRange) else { return nil }
        var out: CFTypeRef?
        let err = AXUIElementCopyParameterizedAttributeValue(
            element,
            kAXStringForRangeParameterizedAttribute as CFString,
            axRange,
            &out
        )
        guard err == .success else { return nil }
        return out as? String
    }

    static func role(_ element: AXUIElement) -> String? {
        stringAttribute(element, kAXRoleAttribute)
    }

    static func subrole(_ element: AXUIElement) -> String? {
        stringAttribute(element, kAXSubroleAttribute)
    }

    static func title(_ element: AXUIElement) -> String? {
        stringAttribute(element, kAXTitleAttribute)
    }

    static func pid(_ element: AXUIElement) -> pid_t? {
        var pid: pid_t = 0
        guard AXUIElementGetPid(element, &pid) == .success else { return nil }
        return pid
    }

    static func stringAttribute(_ element: AXUIElement, _ name: String) -> String? {
        var value: CFTypeRef?
        let err = AXUIElementCopyAttributeValue(element, name as CFString, &value)
        guard err == .success else { return nil }
        return value as? String
    }

    private static func isAXElement(_ v: CFTypeRef) -> Bool {
        CFGetTypeID(v) == AXUIElementGetTypeID()
    }

    private static func isAXValue(_ v: CFTypeRef) -> Bool {
        CFGetTypeID(v) == AXValueGetTypeID()
    }
}
