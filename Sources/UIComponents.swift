import AppKit

enum UIComponents {
    static func label(_ text: String,
                      size: CGFloat = 12,
                      weight: NSFont.Weight = .regular,
                      color: NSColor = .labelColor) -> NSTextField {
        let label = NSTextField(labelWithString: text)
        label.font = AictionaryTheme.font(size, weight: weight)
        label.textColor = color
        label.lineBreakMode = .byTruncatingTail
        return label
    }

    static func wrappingLabel(_ text: String,
                              size: CGFloat = 12,
                              weight: NSFont.Weight = .regular,
                              color: NSColor = .secondaryLabelColor,
                              width: CGFloat) -> NSTextField {
        let label = NSTextField(wrappingLabelWithString: text)
        label.font = AictionaryTheme.font(size, weight: weight)
        label.textColor = color
        label.preferredMaxLayoutWidth = width
        label.widthAnchor.constraint(equalToConstant: width).isActive = true
        return label
    }

    static func row(_ views: [NSView], spacing: CGFloat = 8, alignment: NSLayoutConstraint.Attribute = .centerY) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.spacing = spacing
        row.alignment = alignment
        return row
    }

    static func column(_ views: [NSView], spacing: CGFloat = 10, alignment: NSLayoutConstraint.Attribute = .leading) -> NSStackView {
        let column = NSStackView(views: views)
        column.orientation = .vertical
        column.spacing = spacing
        column.alignment = alignment
        return column
    }

    static func spacer() -> NSView {
        let spacer = NSView()
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)
        spacer.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return spacer
    }

    static func fieldLabel(_ text: String, width: CGFloat = 64) -> NSTextField {
        let label = label(text, size: 11.5, color: AictionaryTheme.muted)
        label.alignment = .right
        label.widthAnchor.constraint(equalToConstant: width).isActive = true
        return label
    }

    static func textField(_ placeholder: String, width: CGFloat) -> NSTextField {
        let field = AField(frame: .zero)
        field.placeholderString = placeholder
        field.font = AictionaryTheme.font(12.5)
        field.widthAnchor.constraint(equalToConstant: width).isActive = true
        return field
    }

    static func button(_ title: String, target: AnyObject?, action: Selector, primary: Bool = false) -> NSButton {
        return AButton(title: title, target: target, action: action, kind: primary ? .primary : .secondary)
    }

    static func inlineButton(_ title: String, target: AnyObject?, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: target, action: action)
        button.bezelStyle = .inline
        button.controlSize = .small
        button.font = .systemFont(ofSize: 11)
        button.isBordered = false
        return button
    }

    static func link(_ title: String, color: NSColor = .secondaryLabelColor, target: AnyObject?, action: Selector) -> NSButton {
        let button = NSButton(title: title, target: target, action: action)
        button.isBordered = false
        button.attributedTitle = NSAttributedString(
            string: title,
            attributes: [
                .font: AictionaryTheme.font(11.5, weight: .medium),
                .foregroundColor: color,
                .underlineStyle: NSUnderlineStyle.single.rawValue
            ]
        )
        return button
    }

    static func card(_ content: NSView, width: CGFloat) -> NSView {
        let card = AppearanceAwareCardView()
        card.layer?.cornerRadius = 0
        card.layer?.borderWidth = 1
        card.translatesAutoresizingMaskIntoConstraints = false
        card.widthAnchor.constraint(equalToConstant: width).isActive = true
        content.translatesAutoresizingMaskIntoConstraints = false
        card.addSubview(content)
        NSLayoutConstraint.activate([
            content.leadingAnchor.constraint(equalTo: card.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: card.trailingAnchor, constant: -14),
            content.topAnchor.constraint(equalTo: card.topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: card.bottomAnchor, constant: -12)
        ])
        return card
    }
}

/// CALayer 的 CGColor 是解析當下外觀後的靜態快照，不會像 NSColor 一樣跟著
/// 淺色／深色外觀自動更新。這個卡片必須在 effective appearance 改變時，
/// 重新把動態 NSColor 解析為 CGColor 並寫回 layer，否則由深色切到淺色後
/// 背景與邊框會停留在深色數值（淺色背景下變成黑底黑字）。
final class AppearanceAwareCardView: NSView {
    override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
        applyAppearanceColors()
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        wantsLayer = true
        applyAppearanceColors()
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        applyAppearanceColors()
    }

    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        applyAppearanceColors()
    }

    /// 在卡片自己的 effective appearance 下解析動態顏色，再寫入 layer。
    /// 必須以 performAsCurrentDrawingAppearance 包住，避免拿到 app 目前的
    /// 別的 appearance 下的解析結果。
    func applyAppearanceColors() {
        effectiveAppearance.performAsCurrentDrawingAppearance {
            layer?.backgroundColor = AictionaryTheme.color(AictionaryTheme.panel, for: effectiveAppearance)
            layer?.borderColor = AictionaryTheme.color(AictionaryTheme.line, for: effectiveAppearance)
            layer?.cornerRadius = 0
        }
    }
}
