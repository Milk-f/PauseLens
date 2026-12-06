# WordLens (單詞鏡)

A small macOS helper that translates a **single word** selected in TextEdit. Pause for 3 seconds and an AI translation card appears in the top-left corner of the screen.

- **Chinese → English**: `格式` → `layout: 佈局` (no context)
- **English → Chinese**: `layout` → `版面配置；佈局` (uses the surrounding sentence)

Only single words are handled; sentences, numbers, URLs and mixed-script selections are ignored. The card does not steal focus, never blocks typing, and hides automatically.

![Control window](docs/control-window.png)

![Translation card](docs/overlay-live.png)

TextEdit has no plugin API, so WordLens is a standalone app that reads the selected text through macOS Accessibility and renders a system-level overlay.

## Requirements

- macOS 14+ (tested on macOS 27.3)
- Network access
- Accessibility permission (one-time)
- Command Line Tools for building (`swiftc`), Xcode not required

## Build & install

```bash
git clone https://github.com/17205937578-beep/WordLens.git
cd WordLens
./build.sh
ditto dist/WordLens.app /Applications/WordLens.app
open /Applications/WordLens.app
```

Writing to `/Applications` requires admin rights; otherwise drag the app there in Finder, or use `~/Applications` (less reliable for Accessibility on macOS 26/27).

On macOS 26/27 the Accessibility list requires a **stable signing identity** and an app in `/Applications`. Ad-hoc signatures may never appear in the list. See [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md) (Chinese) for creating a local self-signed certificate; `build.sh` picks it up automatically.

## First run

### Accessibility

1. In the WordLens window, click **要求輔助使用權限** (Request Accessibility).
2. Click **手動開啟系統設定** (Open System Settings).
3. Go to **System Settings › Privacy & Security › Accessibility** and enable **單詞鏡**.
4. Return to TextEdit and select a word.

macOS 26/27 has no “+” button in this list and no longer shows the legacy prompt dialog; the app must request access first. Details: [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md).

### Model & API key (in the control window)

The control window has an **AI 模型與金鑰** section:

1. Pick a provider (DeepSeek / OpenAI / GLM / Custom); the API URL and model are filled in.
2. Edit the model/URL if needed and click **儲存 AI 設定** (applies immediately).
3. Enter a key and click **儲存金鑰** to store it in the macOS Keychain; **清除** removes it.

The key is never written to the config file or logs. Resolution order:

1. **Keychain (control-window setting)**
2. `WORDLENS_API_KEY` environment variable
3. the environment variable named by `apiKeyName` (default `DEEPSEEK_API_KEY`)
4. `DEEPSEEK_API_KEY` in `~/.dsh/.credentials.yaml` (DeepSeek Harness users)

GUI apps do not inherit shell exports; if you do not use Keychain, use `launchctl setenv WORDLENS_API_KEY "sk-..."` or the DSH credentials file. A Keychain key takes precedence, so clear it to fall back.

## Usage

Select a word in TextEdit and pause. The control window lets you change the provider/model/API URL (stored in the config file), save an API key to Keychain, enable/disable, change the delay (default 3 s), choose how long the card stays (default 10 s), and turn sentence context on/off. The menu-bar item “譯” may be hidden by Control Center or Bartender; the Dock icon and the control window always work.

## Configuration

`~/Library/Application Support/WordLens/config.json` is created on first launch. See the Chinese [README](README.md#設定) for the full table. Key options: `debounceMs`, `displayMs`, `useContext`, `scope`, `baseURL`, `model`, `apiKeyName`.

## CLI

```bash
dist/WordLens.app/Contents/MacOS/WordLens --selftest
dist/WordLens.app/Contents/MacOS/WordLens --translate "格式"
dist/WordLens.app/Contents/MacOS/WordLens --translate "layout" --context "The page layout is clean."
dist/WordLens.app/Contents/MacOS/WordLens --preview zh --out dist/preview-zh.png
dist/WordLens.app/Contents/MacOS/WordLens --diagnose
```

## Privacy & security

- Accessibility is used only to read the selected text and its sentence in TextEdit. No keystroke logging, screenshots or input injection.
- The selected word (and, for English→Chinese, the surrounding sentence) is sent to the API endpoint you configure. No telemetry, no server, no auto-update.
- A key entered in the control window is stored in the macOS Keychain; it is not written to the config file or logs.
- Logs live in `~/Library/Logs/WordLens/` and may contain selected words.
- Report vulnerabilities via the repository's private advisory. See [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE).
