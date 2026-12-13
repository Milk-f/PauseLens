import Foundation

struct ProviderPreset {
    let title: String
    let baseURL: String
    let model: String
    let keyName: String
}

enum Providers {
    static let presets: [ProviderPreset] = [
        ProviderPreset(title: "DeepSeek（推薦）", baseURL: "https://api.deepseek.com",
                       model: "deepseek-chat", keyName: "DEEPSEEK_API_KEY"),
        ProviderPreset(title: "OpenAI", baseURL: "https://api.openai.com/v1",
                       model: "gpt-4o-mini", keyName: "OPENAI_API_KEY"),
        ProviderPreset(title: "GLM／智譜", baseURL: "https://open.bigmodel.cn/api/paas/v4",
                       model: "glm-4-flash", keyName: "GLM_API_KEY"),
        ProviderPreset(title: "自訂", baseURL: "", model: "", keyName: "")
    ]

    static func preset(for baseURL: String) -> ProviderPreset? {
        presets.first { !$0.baseURL.isEmpty && $0.baseURL == baseURL }
    }

    static func displayName(for baseURL: String) -> String {
        preset(for: baseURL)?.title ?? "自訂"
    }
}
