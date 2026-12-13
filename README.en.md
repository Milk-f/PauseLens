# WordLens (單詞鏡)

A small macOS helper that translates **any text selected in any app**. Select text, pause for 2 seconds, and an AI translation card appears in the top-left corner of the screen.

- **Single word** → dictionary-style result (e.g. `格式` / `layout: 佈局`)
- **Sentence / paragraph** → full translation (e.g. `It was thoughtful of you...` → `你先哄他們入睡，真是細心。`)
- Chinese→English does not use context; English→Chinese uses the surrounding sentence for single words
- No per-app setting: it works system-wide by default

![Main window](docs/control-window.png)

![Settings](docs/settings-window.png)

![Word card](docs/overlay-live.png)

![Sentence card](docs/overlay-text.png)

## Features

- Works in **any app**: TextEdit, Safari, Chrome, Preview, Notes, Office…
- Handles words, phrases, sentences and paragraphs (up to 1000 characters)
- Auto-detects word vs. sentence and uses the right prompt
- Overlay stays on top without stealing focus; auto-hides
- Minimal main window; advanced options live in a separate Settings window
- API key stored in macOS Keychain; model / API URL configurable in Settings
- Secure text fields are ignored; no keystroke logging, no screenshots
- 50 pure-function self-tests; no third-party dependencies, no telemetry

## Requirements

- macOS 14+ (tested on macOS 27.3)
- Network access
- Accessibility permission (one-time; required by macOS)
- Command Line Tools for building (`swiftc`), Xcode not required

## Build & install

```bash
git clone https://github.com/17205937578-beep/WordLens.git
cd WordLens
./build.sh
ditto dist/WordLens.app /Applications/WordLens.app
open /Applications/WordLens.app
```

Writing to `/Applications` requires admin rights. On macOS 26/27 the Accessibility list requires a stable signing identity and an app in `/Applications`; see [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md). `build.sh` uses your local self-signed certificate automatically.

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

GUI apps do not inherit shell exports; use `launchctl setenv WORDLENS_API_KEY "sk-..."` or the DSH credentials file if you do not use Keychain. A Keychain key takes precedence; clear it to fall back.

## Usage

Select any text in any app and pause. The main window lets you enable/disable, see the AI model/key source, translate the current selection immediately, and open Settings. Settings has three tabs: **一般** (delay, display time, context), **AI 模型** (provider/model/URL/key), **權限與進階** (Accessibility, logs, diagnostics).

The menu-bar item “譯” may be hidden by Control Center or Bartender; the Dock icon and main window always work.

## Configuration

`~/Library/Application Support/WordLens/config.json` is created on first launch. Key options: `debounceMs`, `displayMs`, `useContext`, `baseURL`, `model`, `apiKeyName`. Selections over 1000 characters are ignored.

## CLI

```bash
dist/WordLens.app/Contents/MacOS/WordLens --selftest
dist/WordLens.app/Contents/MacOS/WordLens --translate "格式"
dist/WordLens.app/Contents/MacOS/WordLens --translate "This is a sentence."
dist/WordLens.app/Contents/MacOS/WordLens --translate "layout" --context "The page layout is clean."
dist/WordLens.app/Contents/MacOS/WordLens --preview text --out dist/preview-text.png
dist/WordLens.app/Contents/MacOS/WordLens --diagnose
```

## Privacy & security

- Accessibility is used to read the selected text in the current app; for single words, the surrounding sentence may be read as context. Only the selected text (and that sentence) is sent to the API you configure.
- Secure text fields (`AXSecureTextField`) are ignored. No keystroke logging, screenshots or input injection.
- Long text is logged by length only, not content.
- Selections over 1000 characters are not sent.
- A key entered in Settings is stored in the macOS Keychain; it is not written to the config file or logs.
- No server, no account, no telemetry, no auto-update.
- Logs live in `~/Library/Logs/WordLens/`. Report vulnerabilities via [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE).
