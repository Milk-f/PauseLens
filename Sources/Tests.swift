import AppKit
import Foundation

private var passed = 0
private var failed = 0

private func check(_ name: String, _ condition: Bool) {
    if condition {
        passed += 1
    } else {
        failed += 1
        print("FAIL: \(name)")
    }
}

func runSelfTest() -> Int32 {
    _ = NSApplication.shared
    NSApplication.shared.setActivationPolicy(.prohibited)

    // 單詞／句子判定
    check("layout is en word", SelectionFilter.validate("layout")?.kind == .word)
    check("layout language", SelectionFilter.validate("layout")?.language == .en)
    check("well-being is word", SelectionFilter.validate("well-being")?.text == "well-being")
    check("don't is word", SelectionFilter.validate("don't")?.text == "don't")
    check("café is word", SelectionFilter.validate("café")?.text == "café")
    check("trailing comma trimmed", SelectionFilter.validate("layout,")?.text == "layout")
    check("quoted zh trimmed", SelectionFilter.validate("\"格式\"")?.text == "格式")
    check("zh period trimmed", SelectionFilter.validate("格式。")?.text == "格式")
    check("sentence accepted as text", SelectionFilter.validate("This is a sentence.")?.kind == .text)
    check("zh phrase accepted as text", SelectionFilter.validate("我選擇的文字")?.kind == .text)
    check("zh compound is word", SelectionFilter.validate("應用程式")?.language == .zh)
    check("digits rejected", SelectionFilter.validate("123") == nil)
    check("url rejected", SelectionFilter.validate("http://example.com") == nil)
    check("mixed becomes text", SelectionFilter.validate("layout 格式")?.kind == .text)
    check("empty rejected", SelectionFilter.validate("   ") == nil)
    check("acronym accepted", SelectionFilter.validate("AI")?.language == .en)
    check("single letter accepted", SelectionFilter.validate("a")?.kind == .word)
    check("long text rejected", SelectionFilter.validate(String(repeating: "a", count: 1001)) == nil)

    // 先導判斷
    check("candidate word", SelectionFilter.looksLikeCandidate("layout"))
    check("candidate sentence", SelectionFilter.looksLikeCandidate("This is a sentence."))
    check("candidate digits", !SelectionFilter.looksLikeCandidate("123"))

    // 句子抽取（單詞模式用）
    let paragraph = "The page layout is clean. Next sentence here!" as NSString
    let layoutRange = paragraph.range(of: "layout")
    let sentence = ContextExtractor.sentence(in: paragraph, around: layoutRange, maxChars: 320)
    check("context sentence", sentence == "The page layout is clean.")
    let theRange = paragraph.range(of: "The")
    let firstSentence = ContextExtractor.sentence(in: paragraph, around: theRange, maxChars: 320)
    check("context first sentence", firstSentence == "The page layout is clean.")
    let longText = String(repeating: "word ", count: 200) as NSString
    let longRange = NSRange(location: 500, length: 4)
    let limited = ContextExtractor.sentence(in: longText, around: longRange, maxChars: 50)
    check("context limited length", (limited?.count ?? 999) <= 50)

    // 提示詞：單詞
    let zhWord = SelectionInput(text: "格式", language: .zh, kind: .word)
    let enWord = SelectionInput(text: "layout", language: .en, kind: .word)
    let zhMessages = Translator.messages(for: zhWord, context: "這段不應被使用")
    check("zh user message", zhMessages[1]["content"] == "詞語：格式")
    check("zh system prompt has no context placeholder", zhMessages[0]["content"]?.contains("句子") == false)
    let enMessages = Translator.messages(for: enWord, context: "The page layout is clean.")
    check("en user message", enMessages[1]["content"] == "單詞：layout\n句子：The page layout is clean.")

    // 提示詞：句子
    let enText = SelectionInput(text: "This is a sentence.", language: .en, kind: .text)
    let zhText = SelectionInput(text: "這是一句話。", language: .zh, kind: .text)
    let enTextMessages = Translator.messages(for: enText, context: nil)
    check("text en prompt", enTextMessages[0]["content"]?.contains("繁體中文") == true)
    check("text en user", enTextMessages[1]["content"]?.hasPrefix("文字：") == true)
    let zhTextMessages = Translator.messages(for: zhText, context: nil)
    check("text zh prompt", zhTextMessages[0]["content"]?.contains("英文") == true)

    // 回應清理
    check("sanitize quotes", Translator.sanitize("\"格式\"", for: enWord) == "格式")
    check("sanitize prefix", Translator.sanitize("翻譯結果：格式", for: enWord) == "格式")
    check("sanitize multiline word", Translator.sanitize("格式\n佈局", for: enWord) == "格式；佈局")
    check("sanitize duplicate source", Translator.sanitize("layout: 格式", for: enWord) == "格式")
    check("sanitize empty", Translator.sanitize("   ", for: enWord) == nil)
    check("sanitize keeps dictionary format", Translator.sanitize("layout: 佈局", for: zhWord)?.contains("layout") == true)
    check("sanitize text keeps paragraphs", Translator.sanitize("Hello.\n\nWorld.", for: enText)?.contains("\n") == true)
    check("traditional conversion", Translator.traditionalize("字体").contains("體"))

    // 設定夾制
    var settings = AppSettings()
    settings.debounceMs = 50
    settings.displayMs = 999_999
    settings.pollMs = 10
    settings.maxWidth = 5000
    settings.clamp()
    check("clamp debounce", settings.debounceMs == 1000)
    check("clamp display", settings.displayMs == 60000)
    check("clamp poll", settings.pollMs == 200)
    check("clamp width", settings.maxWidth == 900)

    // 憑證解析
    let yaml = "refs:\n  DEEPSEEK_API_KEY: sk-test123\n  GLM_API_KEY: 'abc'\n"
    check("credential parse", Credentials.parse(text: yaml, named: "DEEPSEEK_API_KEY") == "sk-test123")
    check("credential parse quoted", Credentials.parse(text: yaml, named: "GLM_API_KEY") == "abc")
    check("credential missing", Credentials.parse(text: yaml, named: "NOPE") == nil)

    // 浮層尺寸與預覽
    let wordCard = CardView(maxWidth: 560)
    wordCard.configure(CardContent(direction: "中 → 英", source: "格式", result: "layout: 佈局", state: .success))
    let wordSize = wordCard.measure()
    check("word card width in range", wordSize.width >= 240 && wordSize.width <= 560)
    check("word card height positive", wordSize.height > 70)

    let textCard = CardView(maxWidth: 560)
    textCard.configure(CardContent(
        direction: "英 → 中",
        source: "It was thoughtful of you to put them to sleep first.",
        result: "你先讓它們睡著，真是設想周到。",
        state: .success,
        kind: .text
    ))
    let textSize = textCard.measure()
    check("text card width in range", textSize.width >= 240 && textSize.width <= 560)
    check("text card height positive", textSize.height > 80)

    check(
        "preview render",
        OverlayPreview.render(
            content: CardContent(direction: "英 → 中", source: "layout", result: "版面配置；佈局", state: .success),
            maxWidth: 560
        ) != nil
    )

    print("selftest: \(passed) passed, \(failed) failed")
    return failed == 0 ? 0 : 1
}
