# 單詞鏡 WordLens

[English](README.en.md) · [安全政策](SECURITY.md) · [簽名與權限](docs/CODE_SIGNING.md)

在 macOS 的 **TextEdit** 裡選取一個單詞，停手 **3 秒**後，螢幕左上角浮出一張 AI 翻譯卡。

- **中 → 英**：選「格式」→ `格式` / `layout: 佈局`（不參考上下文）
- **英 → 中**：選「layout」→ `layout` / `版面配置；佈局`（結合所在句子）

只處理**單一詞彙**；句子、數字、網址、中英混合一律不理會。浮層不搶焦點、不擋打字，選取消失或 10 秒後自動隱藏。

![主視窗](docs/control-window.png)

![翻譯浮層](docs/overlay-live.png)

> TextEdit 沒有插件 API，所以 WordLens 是一個獨立的 macOS 小工具：用系統的「輔助使用」權限讀取 TextEdit 的選取文字，再顯示系統級浮層。

## 功能

- 選字後自動翻譯，繁體中文輸出
- 英翻中會把所在句子送給模型作語境；中翻英不會
- 浮層固定螢幕左上角、不搶焦點、可自動隱藏
- 主視窗／Dock／選單列三種操作入口
- 主視窗可直接改供應商、模型、API URL、API Key（Keychain）
- 可調觸發延遲（1–10 秒）、顯示時間（3–60 秒）、上下文開關
- 支援任何 OpenAI 相容端點（預設 DeepSeek）
- 42 項純函式 self-test
- 無第三方依賴、無遙測

## 系統需求

- macOS 14 或以上（主要在 macOS 27.3 測試）
- 網路連線
- 輔助使用權限（只需授權一次）
- 建置需要 Command Line Tools 的 `swiftc`（不需要 Xcode）

## 安裝

```bash
git clone https://github.com/17205937578-beep/WordLens.git
cd WordLens
./build.sh
ditto dist/WordLens.app /Applications/WordLens.app
open /Applications/WordLens.app
```

> `/Applications` 需要管理員權限；沒有權限時可用 Finder 把 `dist/WordLens.app` 拖進去，或裝在 `~/Applications`（但 macOS 26/27 的輔助使用清單較難接受）。

> **重要**：macOS 26/27 的輔助使用清單偏好 `/Applications` 內的 `.app`，且需要穩定的簽名身分。若只用 ad-hoc 簽名，App 可能不會出現在清單。請先看 [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md) 建立本機自簽憑證，`build.sh` 會自動使用它。

## 首次設定

### 1. 輔助使用權限

1. 啟動 WordLens，主視窗按「**要求輔助使用權限**」。
2. 按「**手動開啟系統設定**」。
3. 到「系統設定 › 私隱與保安 › 輔助使用」，勾選「**單詞鏡**」。
4. 回到 TextEdit 選字。

macOS 26/27 的清單**沒有「+」按鈕**，也不會再顯示舊式對話框；必須先由 App 請求，系統才會登記。詳見 [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md)。

### 2. AI 模型與 API 金鑰（主視窗直接設定）

主視窗「AI 模型與金鑰」：

1. 選供應商（DeepSeek／OpenAI／GLM／自訂），會自動帶入 API URL 與模型。
2. 需要時修改模型／API URL，按「**儲存 AI 設定**」即時生效（不用重啟）。
3. 在 API Key 欄輸入金鑰，按「**儲存金鑰**」存進 macOS Keychain；按「**清除**」移除。

WordLens 不會把金鑰寫入設定檔或日誌。解析順序：

1. **Keychain（主視窗設定）**
2. 環境變數 `WORDLENS_API_KEY`
3. 設定檔 `apiKeyName` 指定的環境變數（預設 `DEEPSEEK_API_KEY`）
4. `~/.dsh/.credentials.yaml` 內的 `DEEPSEEK_API_KEY`（DeepSeek Harness 使用者）

如果 Keychain 有金鑰，它會優先；想改用 DSH 憑證就按「清除」。

GUI App 不會繼承 Terminal 的 `export`；不用 Keychain 時可以：

```bash
launchctl setenv WORDLENS_API_KEY "sk-..."
open /Applications/WordLens.app
```

或使用 DSH 憑證：

```
~/.dsh/.credentials.yaml
  refs:
    DEEPSEEK_API_KEY: sk-...
```

> 金鑰只在本機讀取；WordLens 不會上傳、記錄或備份它。

## 使用

1. 在 TextEdit 選取一個英文或中文**單詞**。
2. 停手 3 秒（可調）。
3. 左上角出現翻譯卡；最多顯示 10 秒（可調）。

主視窗可以：

- 啟用／暫停自動翻譯
- 調整觸發延遲、顯示時間
- 開關「英翻中時結合所在句子」
- 改供應商／模型／API URL，以及把 API Key 存入 Keychain
- 「立即翻譯目前選取」跳過等待
- 開啟日誌／執行診斷

選單列「譯」可能被 macOS 26/27 的控制中心或 Bartender 隱藏；不影響使用，Dock 圖示與主視窗仍可操作。

## 設定

`~/Library/Application Support/WordLens/config.json`（首次啟動自動建立；主視窗的 AI 設定也會寫回這裡）

| 欄位 | 預設 | 說明 |
|---|---|---|
| `enabled` | `true` | 是否啟用 |
| `debounceMs` | `3000` | 選取停止後多久觸發（1000–10000） |
| `displayMs` | `10000` | 浮層顯示時間（3000–60000） |
| `pollMs` | `400` | 輪詢選取的間隔（200–2000） |
| `scope` | `"textedit"` | `"textedit"` 或 `"all"` |
| `useContext` | `true` | 英翻中是否把所在句子送給 API |
| `contextChars` | `320` | 上下文最多字元數 |
| `maxWordLength` | `32` | 英文單詞最大長度 |
| `convertToTraditional` | `true` | 輸出統一轉繁體 |
| `margin` | `20` | 浮層與螢幕邊緣距離 |
| `maxWidth` | `560` | 浮層最大寬度 |
| `baseURL` | `https://api.deepseek.com` | OpenAI 相容端點 |
| `model` | `deepseek-chat` | 模型 |
| `apiKeyName` | `DEEPSEEK_API_KEY` | 金鑰名稱 |

## 命令列

```bash
# 純函式測試（42 項）
dist/WordLens.app/Contents/MacOS/WordLens --selftest

# 直接翻譯（會呼叫 API）
dist/WordLens.app/Contents/MacOS/WordLens --translate "格式"
dist/WordLens.app/Contents/MacOS/WordLens --translate "layout" \
  --context "The page layout is clean."

# 輸出浮層預覽 PNG
dist/WordLens.app/Contents/MacOS/WordLens --preview zh --out dist/preview-zh.png
dist/WordLens.app/Contents/MacOS/WordLens --preview en --out dist/preview-en.png

# 診斷（印出 AX／設定／日誌）
dist/WordLens.app/Contents/MacOS/WordLens --diagnose
```

## 隱私與安全

- WordLens 需要「輔助使用」權限：讀取 TextEdit 的選取文字，以及為抽取語境而讀取目前文字檢視的內容；**只有選中的詞與所在句子**會傳送（句子可關閉）。不記錄鍵盤、不截圖、不控制其他 App。
- 會把**選中的單詞**送到你設定的 API；英翻中時另送**所在句子**（可關閉）。
- 金鑰可存 macOS Keychain（主視窗「儲存金鑰」），不寫入設定檔或日誌。
- 沒有伺服器、沒有帳號、沒有遙測、沒有自動更新。
- 日誌在 `~/Library/Logs/WordLens/`，可能含選中的詞；不影響使用时可刪除。
- 完整說明與漏洞回報方式：[SECURITY.md](SECURITY.md)。

## 開發

```
WordLens/
  Sources/
    main.swift             參數與程式入口
    AppDelegate.swift      選單列、主視窗、流程組裝
    ControlWindow.swift    權限／API／設定主視窗
    SelectionWatcher.swift AX 輪詢與 debounce
    SelectionFilter.swift  單詞判定
    ContextExtractor.swift 句子抽取與 AX 封裝
    Translator.swift       API／提示詞／清理／快取
    OverlayPanel.swift     浮層與預覽渲染
    AppSettings.swift      設定
    Credentials.swift      金鑰解析
    Diagnostics.swift      診斷報告
    Log.swift              檔案日誌
    Tests.swift            self-test
  Resources/Info.plist
  Resources/AppIcon.icns
  docs/
  build.sh
```

- 只用 Command Line Tools 的 `swiftc`，不需要 Xcode。
- 簽名身分可用 `WORDLENS_CODESIGN_IDENTITY` 覆寫；不存在時退回 ad-hoc。
- 建置產物在 `.build/`、`dist/`，已被 `.gitignore` 排除；**不要把憑證或金鑰放入專案**。

## 疑難排解

| 症狀 | 處理 |
|---|---|
| 選字後完全沒反應 | 主視窗看權限是否已授權；看 `~/Library/Logs/WordLens/wordlens.log` |
| 系統設定清單沒有「單詞鏡」 | 見 [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md)；macOS 26/27 沒有「+」可按 |
| 選單列沒有「譯」 | 控制中心／Bartender 可能隱藏；用 Dock 圖示或主視窗 |
| 顯示「API 金鑰無效」 | 主視窗看「金鑰來源」；更新 Keychain 金鑰／`WORDLENS_API_KEY`／DSH 憑證 |
| 顯示「API 餘額不足」 | 檢查 API 帳戶餘額 |
| 換位置／重建後失效 | 確認簽名憑證與 `/Applications` 路徑相同；必要時 `tccutil reset Accessibility com.local.wordlens` 後重新授權 |
| 想完全移除 | 結束 App，刪 `/Applications/WordLens.app`、`~/Library/Application Support/WordLens`、`~/Library/Logs/WordLens`，並在輔助使用清單移除 |

## 授權

[MIT](LICENSE)。版權持有人可依需要改成你的名字／組織。

## English

WordLens is a small macOS helper that shows an AI translation card in the top-left corner after you select a **single word** in TextEdit and pause for 3 seconds. Chinese→English does not use context; English→Chinese uses the surrounding sentence. It is a menu-bar/desktop app because TextEdit has no plugin API.

See [README.en.md](README.en.md) for the English quick start.
