# PauseLens (單詞鏡)

A small macOS helper that translates **any text selected in any app**. Select text, pause for 3 seconds (configurable to 2 seconds or no delay), and an AI translation card appears in the top-left corner of the screen.

![Demo](docs/demo.gif)

- **Single word** → dictionary-style result (e.g. `格式` / `layout: 佈局`)
- **Sentence / paragraph** → full translation
- **Multi-language** → Japanese, Korean, Russian, Thai, French, German, Spanish and more are auto-detected and translated into Traditional Chinese
- No per-app setting: it works system-wide by default

## Features

- Works in **any app**: TextEdit, Safari, Chrome, Preview, Notes, Office…
- Handles words, phrases, sentences and paragraphs (up to 1000 characters)
- Auto-detects Japanese, Korean, Russian, Thai, French, German, Spanish, etc.
- Auto word/sentence mode; Chinese↔English words use a dictionary prompt
- Overlay stays on top without stealing focus; auto-hides, or stays pinned
- Click the card footer for a full selectable/scrollable result window
- `⌃⌥C` copies the pure translation, `⌃⌥P` pins/unpins, `Esc` closes the result window
- Only the footer intercepts mouse clicks; the rest of the card is click-through
- Completed results are kept even if the selection disappears; reopen via **Show last result**
- Long passages use a length-based token budget; truncated responses are retried, never cached
- Minimal main window; advanced options open in a docked Settings pane on the right, with a frosted-glass 收回 button to collapse it
- Collapsing Settings preserves unsaved fields and the main window position
- **Aictionary monochrome interface**: near-black canvas, white type, hairline rules and square controls, with a warm-paper light palette
- System light/dark appearance changes use a circular wave transition
- Trigger delay supports 2 / 3 / 5 seconds or **No delay** (fires as soon as text is detected)
- **Custom translation rules & glossary** under Settings › 翻譯規則 (style/domain instruction + `source => target` entries)
- API key stored in macOS Keychain; model / API URL configurable
- Output language: Auto / Traditional Chinese / English
- Secure text fields ignored; no keystroke logging, no screenshots
- 169 pure-function self-tests; no third-party dependencies, no telemetry
- Universal binary (Apple Silicon + Intel); prebuilt DMG drag-to-Applications install

## Requirements

- macOS 14+ (tested on macOS 27.3)
- Network access
- Accessibility permission (one-time; required by macOS)

## Install (end users)

1. Download `PauseLens-1.5.0.dmg` (recommended) or `PauseLens-1.5.0-universal.zip` from [Releases](https://github.com/Milk-f/PauseLens/releases/latest).
2. Open the DMG and drag **PauseLens** into `Applications`.
   - For the zip: unzip and drag `PauseLens.app` into `Applications`.
   - If you previously installed `WordLens.app`, quit and remove it before installing the new app.
3. In `Applications`, **right-click PauseLens → Open** (Gatekeeper asks once).
4. Enable **PauseLens** under **System Settings › Privacy & Security › Accessibility**.
5. Open **Settings › AI 模型** and enter your API key.

No installer script, no admin password, no `git clone`, no build, no manual certificate creation.

> The app is a **universal binary** signed with the project's local self-signed certificate. It is **not Developer ID / notarized**; the first launch still needs right-click → Open. A fully Gatekeeper-clean install requires the Apple Developer Program (US$99/year), see [docs/NOTARIZATION.md](docs/NOTARIZATION.md).

## Build from source (developers)

```bash
git clone https://github.com/Milk-f/PauseLens.git
cd PauseLens
./build.sh          # universal build; requires Command Line Tools
ditto dist/PauseLens.app /Applications/PauseLens.app
open /Applications/PauseLens.app
```

An ad-hoc signed self-build may not get a stable Accessibility grant on macOS 26/27; see [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md). To create release artifacts, run `./package.sh` (requires the local signing certificate).

## First run

### Accessibility

1. Click **需要輔助使用權限 ›** in the main window.
2. In **Settings › 權限與進階**, click **要求權限**, then **開啟系統設定**.
3. Enable **PauseLens** under **System Settings › Privacy & Security › Accessibility**.
4. Return to any app and select text.

macOS 26/27 has no “+” button in this list and no longer shows the legacy prompt; the app must request access first.

### Model & API key

Open **Settings › AI 模型**:

1. Pick a provider (DeepSeek / OpenAI / GLM / Custom); the API URL and model are filled in.
2. Edit the model/URL and click **儲存 AI 設定** (applies immediately).
3. Enter a key and click **儲存** to store it in the macOS Keychain; **清除** removes it.
4. **測試連線** checks the key/model.

The key is never written to the config file or logs. Resolution order:

1. **Keychain (Settings)**
2. `WORDLENS_API_KEY` environment variable
3. the environment variable named by `apiKeyName` (default `DEEPSEEK_API_KEY`)
4. `DEEPSEEK_API_KEY` in `~/.dsh/.credentials.yaml` (DeepSeek Harness users)

A Keychain key takes precedence; clear it to fall back.

## Usage

Select any text in any app and pause. The main window lets you enable/disable, see the AI model/key source, translate the current selection immediately, and open Settings. Settings has four tabs: **一般** (delay, display time, output language, context), **AI 模型** (provider/model/URL/key), **翻譯規則** (custom instruction & glossary), **權限與進階** (Accessibility, logs, diagnostics).

Output language defaults to **Auto**: Chinese→English, everything else→Traditional Chinese. You can force Traditional Chinese or English in Settings.

### Custom rules & glossary

Open **Settings › 翻譯規則**:

- **自訂翻譯指令**: style/domain notes such as "use formal academic Chinese" or "preserve code symbols".
- **術語表**: one entry per line, `source => target` (also `=`, `→`; `#` comments; max 200 entries).
- Press **儲存翻譯規則** to apply immediately; changing rules invalidates the cache.

The selected text is always sent inside JSON fields (`source_text` / `term` / `context`) and the system prompt explicitly marks those values as data, not instructions. Custom rules and the glossary are stored locally and are not logged.

## Configuration

`~/Library/Application Support/WordLens/config.json` is created on first launch. The folder name is kept from the previous name for upgrade compatibility. Key options: `debounceMs`, `displayMs`, `targetLanguage`, `useContext`, `baseURL`, `model`, `apiKeyName`. Selections over 1000 characters are ignored.

## CLI

```bash
dist/PauseLens.app/Contents/MacOS/PauseLens --selftest
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "格式"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "This is a sentence."
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "ありがとう"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "감사합니다"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "спасибо"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "สวัสดี"
dist/PauseLens.app/Contents/MacOS/PauseLens --preview ja --out dist/preview-ja.png
```

## Privacy & security

- Accessibility is used to read the selected text in the current app; for single words, the surrounding sentence may be read as context. Only the selected text (and that sentence) is sent to the API you configure.
- Language detection uses macOS NaturalLanguage **on-device**; no detection service is contacted.
- Custom instructions and the glossary live in the local config and are not logged; selected text is JSON-wrapped and system prompts mark it as data, not instructions.
- Secure text fields (`AXSecureTextField`) are ignored. No keystroke logging, screenshots or input injection.
- Long text is logged by length only, not content.
- Selections over 1000 characters are not sent.
- A key entered in Settings is stored in the macOS Keychain; it is not written to the config file or logs.
- No server, no account, no telemetry, no auto-update.
- The prebuilt app is signed with the project's local self-signed certificate, not notarized; drag it to Applications and right-click Open once. Report vulnerabilities via [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE).
