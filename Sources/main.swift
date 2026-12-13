import AppKit
import Darwin
import Foundation

private func argumentValue(_ flag: String, in args: [String]) -> String? {
    guard let index = args.firstIndex(of: flag), index + 1 < args.count else { return nil }
    let value = args[index + 1]
    guard !value.hasPrefix("--") else { return nil }
    return value
}

func runTranslateCLI(word raw: String, context: String?) -> Int32 {
    let store = SettingsStore()
    guard let input = SelectionFilter.validate(raw, maxLatin: store.value.maxWordLength, targetPreference: store.value.targetLanguage) else {
        FileHandle.standardError.write(Data("ERROR: 沒有可翻譯的文字：\(raw)\n".utf8))
        return 2
    }

    let translator = Translator(store: store)
    let semaphore = DispatchSemaphore(value: 0)
    var output: String?
    var failure: TranslationError?

    translator.translate(input: input, context: context) { result in
        switch result {
        case .success(let result): output = result.text
        case .failure(let error): failure = error
        }
        semaphore.signal()
    }

    if semaphore.wait(timeout: .now() + 180) == .timedOut {
        Log.shared.flush()
        print("ERROR: timeout")
        return 3
    }
    Log.shared.flush()
    if let output {
        print("\(input.directionLabel)  \(input.text) → \(output)")
        return 0
    }
    print("ERROR: \(failure?.localizedDescription ?? "unknown")")
    return 1
}

func runPreviewCLI(language: String, output: String) -> Int32 {
    _ = NSApplication.shared
    NSApplication.shared.setActivationPolicy(.prohibited)

    let content: CardContent
    if language == "zh" {
        content = CardContent(direction: "中 → 英", source: "格式", result: "layout: 佈局", state: .success)
    } else if language == "text" {
        content = CardContent(
            direction: "英 → 中",
            source: "It was thoughtful of you to put them to sleep first.",
            result: "你先哄他們入睡，真是細心。",
            state: .success,
            kind: .text
        )
    } else if language == "ja" {
        content = CardContent(
            direction: "日 → 中",
            source: "ありがとう",
            result: "謝謝。",
            state: .success,
            kind: .text
        )
    } else {
        content = CardContent(direction: "英 → 中", source: "layout", result: "版面配置；佈局", state: .success)
    }

    guard let image = OverlayPreview.render(content: content, maxWidth: 560),
          let tiff = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiff),
          let png = bitmap.representation(using: .png, properties: [:]) else {
        print("ERROR: render failed")
        return 1
    }

    let url = URL(fileURLWithPath: output)
    do {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try png.write(to: url)
        print("wrote \(url.path)")
        return 0
    } catch {
        print("ERROR: \(error.localizedDescription)")
        return 1
    }
}

let arguments = CommandLine.arguments

if arguments.contains("--selftest") {
    exit(runSelfTest())
}

if arguments.contains("--diagnose") {
    let store = SettingsStore()
    print(Diagnostics.report(store: store))
    exit(0)
}

if let word = argumentValue("--translate", in: arguments) {
    exit(runTranslateCLI(word: word, context: argumentValue("--context", in: arguments)))
}

if let language = argumentValue("--preview", in: arguments) {
    exit(runPreviewCLI(language: language, output: argumentValue("--out", in: arguments) ?? "preview.png"))
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
