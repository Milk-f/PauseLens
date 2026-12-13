# WordLens (單詞鏡)

A small macOS helper that translates **any text selected in any app**. Select text, pause for 2 seconds, and an AI translation card appears in the top-left corner of the screen.

- **Single word** → dictionary-style result (e.g. `格式` / `layout: 佈局`)
- **Sentence / paragraph** → full translation
- **Multi-language** → Japanese, Korean, Russian, Thai, French, German, Spanish and more are auto-detected and translated into Traditional Chinese
- No per-app setting: it works system-wide by default

![Main window](docs/control-window.png)

![Settings](docs/settings-window.png)

![Full result window](docs/result-window.png)

![Word card](docs/overlay-live.png)

![Sentence card](docs/overlay-text.png)

![Japanese card](docs/overlay-ja.png)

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
- Minimal main window; advanced options live in a separate Settings window
- API key stored in macOS Keychain; model / API URL configurable
- Output language: Auto / Traditional Chinese / English
- Secure text fields ignored; no keystroke logging, no screenshots
- 141 pure-function self-tests; no third-party dependencies, no telemetry
- Universal binary (Apple Silicon + Intel); prebuilt DMG drag-to-Applications install

## Requirements

- macOS 14+ (tested on macOS 27.3)
- Network access
- Accessibility permission (one-time; required by macOS)

## Install (end users)

1. Download `WordLens-1.2.4.dmg` (recommended) or `WordLens-1.2.4-universal.zip` from [Releases](https://github.com/Milk-f/WordLens/releases/latest).
2. Open the DMG and drag **WordLens** into `Applications`.
   - For the zip: unzip and drag `WordLens.app` into `Applications`.
3. In `Applications`, **right-click WordLens → Open** (Gatekeeper asks once).
4. Enable **單詞鏡** under **System Settings › Privacy & Security › Accessibility**.
5. Open **Settings › AI 模型** and enter your API key.

No installer script, no admin password, no `git clone`, no build, no manual certificate creation.

> The app is a **universal binary** signed with the project's local self-signed certificate. It is **not Developer ID / notarized**; the first launch still needs right-click → Open. A fully Gatekeeper-clean install requires the Apple Developer Program (US$99/year), see [docs/NOTARIZATION.md](docs/NOTARIZATION.md).

## Build from source (developers)

```bash
git clone https://github.com/Milk-f/WordLens.git
cd WordLens
./build.sh          # universal build; requires Command Line Tools
ditto dist/WordLens.app /Applications/WordLens.app
open /Applications/WordLens.app
```

An ad-hoc signed self-build may not get a stable Accessibility grant on macOS 26/27; see [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md). To create release artifacts, run `./package.sh` (requires the local signing certificate).

## First run

### Accessibility

1. Click **需要輔助使用權限 ›** in the main window.
2. In **Settings › 權限與進階**, click **要求權限**, then **開啟系統設定**.
3. Enable **單詞鏡** under **System Settings › Privacy & Security › Accessibility**.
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

Select any text in any app and pause. The main window lets you enable/disable, see the AI model/key source, translate the current selection immediately, and open Settings. Settings has three tabs: **一般** (delay, display time, output language, context), **AI 模型** (provider/model/URL/key), **權限與進階** (Accessibility, logs, diagnostics).

Output language defaults to **Auto**: Chinese→English, everything else→Traditional Chinese. You can force Traditional Chinese or English in Settings.

## Configuration

`~/Library/Application Support/WordLens/config.json` is created on first launch. Key options: `debounceMs`, `displayMs`, `targetLanguage`, `useContext`, `baseURL`, `model`, `apiKeyName`. Selections over 1000 characters are ignored.

## CLI

```bash
dist/WordLens.app/Contents/MacOS/WordLens --selftest
dist/WordLens.app/Contents/MacOS/WordLens --translate "格式"
dist/WordLens.app/Contents/MacOS/WordLens --translate "This is a sentence."
dist/WordLens.app/Contents/MacOS/WordLens --translate "ありがとう"
dist/WordLens.app/Contents/MacOS/WordLens --translate "감사합니다"
dist/WordLens.app/Contents/MacOS/WordLens --translate "спасибо"
dist/WordLens.app/Contents/MacOS/WordLens --translate "สวัสดี"
dist/WordLens.app/Contents/MacOS/WordLens --preview ja --out dist/preview-ja.png
```

## Privacy & security

- Accessibility is used to read the selected text in the current app; for single words, the surrounding sentence may be read as context. Only the selected text (and that sentence) is sent to the API you configure.
- Language detection uses macOS NaturalLanguage **on-device**; no detection service is contacted.
- Secure text fields (`AXSecureTextField`) are ignored. No keystroke logging, screenshots or input injection.
- Long text is logged by length only, not content.
- Selections over 1000 characters are not sent.
- A key entered in Settings is stored in the macOS Keychain; it is not written to the config file or logs.
- No server, no account, no telemetry, no auto-update.
- The prebuilt app is signed with the project's local self-signed certificate, not notarized; drag it to Applications and right-click Open once. Report vulnerabilities via [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE).
