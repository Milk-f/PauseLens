# PauseLens（單詞鏡）

[English](README.en.md) · [下載最新版](https://github.com/Milk-f/PauseLens/releases/latest) · [安全政策](SECURITY.md) · [簽名與權限](docs/CODE_SIGNING.md) · [llms.txt](llms.txt)

> **macOS 選字翻譯工具**：在 macOS 任何 App 選取文字，停手 **3 秒（可調 2 秒／無延遲）**，螢幕左上角自動顯示 AI 翻譯。**不搶焦點／不切窗**，也不必另外按翻譯快捷鍵。

![選取英文句子後，左上角自動顯示繁體中文譯文](docs/demo.gif)

*10 秒示範（GIF）：選取文字後停手 3 秒，左上角自動出現譯文。*

PauseLens 是一個 macOS 選字／劃詞翻譯工具，支援 DeepSeek、OpenAI、GLM 與自訂 OpenAI 相容端點。在 Safari 讀英文文章、用 Preview 看 PDF，或在備忘錄、郵件裡查單字時，選取文字後停手 3 秒（可調 2 秒／無延遲），左上角就會自動顯示譯文；不需要切換視窗。

> **軟體免費、MIT 開源。** 需要自備 API Key；API 用量費用由服務商收取，不是所有使用成本都免費。

[立即下載](https://github.com/Milk-f/PauseLens/releases/latest) · [三步開始](#三步開始) · [與 Bob／Easydict 比較](#pauselens-vs-bob-vs-easydict) · [常見問題](#常見問題)

如果這個工具幫你少切換幾次視窗，一個 Star 可以讓更多人找到它。

## 三步開始

1. 下載 `.dmg`，把 **PauseLens** 拖進 `Applications`；第一次請在 Finder 右鍵 → 打開（本版本未經 Apple 公證）。
2. 到「系統設定 › 私隱與保安 › 輔助使用」勾選「**PauseLens**」。
3. 打開「設定 › AI 模型」，選供應商、貼上 API Key，按「儲存」再按「測試連線」。

> 需要 macOS 14 或以上、網路連線與輔助使用權限。API Key 向你的 API 供應商申請，費用由該供應商計收。完整安裝與設定見下方。

## PauseLens vs Bob vs Easydict

Bob 與 Easydict 都是成熟、功能更廣的 macOS 工具；PauseLens 專注在「選取文字後停手自動顯示、不搶焦點／不切窗」。以下是公開可查的差異，最後查證日期：**2026-12-14**；價格與功能會變動，請以各官方頁面為準。

| 項目 | PauseLens | Bob | Easydict |
| --- | --- | --- | --- |
| 價格 | 軟體免費（MIT 開源）；需自備 API Key，API 費用另計 | App Store 免費下載；Bob Pro 為一次性內購（官方 FAQ 稱終身買斷；2026-12-14 查得 CN¥58／US$8.99／HK$68）；第三方服務費用另計 | 軟體免費（GPL-3.0 開源）；第三方服務費用另計 |
| 觸發方式 | 選取文字後停手 3 秒（可調 2 秒／無延遲），左上角自動顯示；不搶焦點／不切窗 | 選取後按快捷鍵（預設 ⌥D）；另有靜默劃詞替換、截圖翻譯、輸入翻譯 | 滑鼠選字後出現查詢圖示，或按快捷鍵（預設 ⌥D）；也有截圖翻譯、輸入翻譯 |
| 翻譯服務 | DeepSeek、OpenAI、GLM、自訂 OpenAI 相容端點；API Key 存 Keychain | 30+ 翻譯服務、插件系統；官方 FAQ 指出部分服務需自備金鑰 | 20+ 服務（含 OpenAI、Gemini、Claude、DeepSeek、Ollama 與本機 CLI）；部分需金鑰或登入 |
| 隱私（依官方資料） | 無帳號、無伺服器、無遙測；只將選取文字（單詞模式含所在句子）送到你設定的 API | 官方政策：不收集翻譯文字與辨識圖片；權限取得資料不保存、不分享；可能收集去識別化使用數據與崩潰資料；金鑰只存本機；使用網路服務時，文字／圖片直接送到第三方 | App 內隱私聲明：使用 Sentry／Firebase 收集崩潰記錄與匿名分析資料，不與身分關聯、不分享；可在設定關閉（查核時預設開啟）；本機自動儲存預設關閉 |

**查證來源（2026-12-14）**：Bob 的 [官方網站](https://bobtranslate.com/)、[App Store 頁面](https://apps.apple.com/cn/app/id1630034110?mt=12)、[官方 FAQ](https://bobtranslate.com/faq/translate-fail.html)、[使用指南](https://bobtranslate.com/guide/quickstart/translate.html)、[隱私政策](https://bobtranslate.com/general/privacy.html)；Easydict 的 [README_ZH](https://github.com/tisfeng/Easydict/blob/2.28.1/README_ZH.md)、[2.28.1 Release](https://github.com/tisfeng/Easydict/releases/tag/2.28.1)、[隱私設定介面](https://github.com/tisfeng/Easydict/blob/2.28.1/Easydict/Swift/View/SettingView/Tabs/TabView/PrivacyTab.swift)、[隱私相關預設值](https://github.com/tisfeng/Easydict/blob/2.28.1/Easydict/Swift/Feature/Configuration/Defaults.Keys+Extension.swift)。App Store 價格依地區與時間而異。

## 常見問題

### PauseLens 的軟體是免費的嗎？

**軟體免費（MIT 開源）**。PauseLens 需要自備 API Key，API 用量費用由 DeepSeek／OpenAI／GLM 等服務商收取，因此不是所有使用成本都免費。

### 需要自己申請 API Key 嗎？

需要。可在「設定 › AI 模型」選擇供應商並填入 API Key；金鑰存於 macOS Keychain，也支援自訂 OpenAI 相容端點。

### 要按翻譯快捷鍵嗎？

不用另外按翻譯快捷鍵。選取文字後停手 **3 秒（可調 2 秒／無延遲）**，左上角會自動顯示譯文。

### 支援哪些 App？

只要該 App 透過 macOS 提供可讀取的選取文字即可；TextEdit、Safari、Chrome、Preview、備忘錄、Office 等可用。少數 Electron／遠端桌面 App 不提供選取文字，詳見下方疑難排解。

### 翻譯結果會顯示在哪裡？

螢幕左上角的浮層卡片；不搶焦點／不切窗。卡片可釘住，選單也能叫回上次結果。

### 會把文字傳到哪裡？

只將你選取的文字（單詞模式另含所在句子作語境）送到你在設定選用的 API；語言偵測在 Mac 本機完成。沒有帳號、沒有伺服器、沒有遙測；API Key 存 Keychain；密碼欄位會自動忽略，不記錄鍵盤、不截圖。

### 需要哪些系統權限？

只需要「輔助使用」權限（讀取選取文字）與網路連線；不需要螢幕錄製權限。

### 可以翻譯圖片或截圖中的文字嗎？

不行。PauseLens 只處理你選取的文字，不提供圖片或截圖文字辨識。

> 其他問題與排除步驟見下方「疑難排解」。

## 功能

> 效果示例：單詞 `layout` → `版面配置；佈局`；句子 `It was thoughtful of you to put them to sleep first.` → `你先哄他們入睡，真是細心。`；多語言 `ありがとう` → `謝謝`、`감사합니다` → `謝謝`、`спасибо` → `謝謝`。

- **任何 App**：TextEdit、Safari、Chrome、Preview、備忘錄、Office⋯⋯只要有選取文字就翻譯
- **任何選取**：單詞、片語、句子、段落（上限 1000 字）
- **任何語言**：自動偵測日文、韓文、俄文、泰文、法文、德文、西班牙文等
- 自動判斷：中英單詞用詞典格式；句子／段落／其他語言用整段翻譯 prompt
- 浮層固定螢幕左上角、不搶焦點／不切窗、可自動隱藏；釘住後不消失
- 點卡片底部開完整譯文視窗；可選取、滾動、複製全文
- `⌃⌥C` 複製純譯文（不含「已截斷」提示）、`⌃⌥P` 釘住／取消、`Esc` 關閉（僅結果視窗有焦點時）
- 只有 footer 會接收滑鼠，卡片其他區域點擊穿透
- 中→英只輸出最常用英文 headword，不再回聲中文簡釋
- 主視窗只留日常操作；進階設定從主視窗右側展開的「設定」面板操作，可用毛玻璃「收回」按鈕收起
- 收回設定面板不會清空未儲存的欄位；再次展開可接續編輯
- **自訂翻譯規則與術語表**：設定 › 翻譯規則可指定風格／領域指令與 `原文 => 譯文` 對照
- 主視窗／Dock／選單列三種入口
- **Aictionary 單色介面**：近黑底、白色主文字、細線與直角元件，淺色外觀使用暖紙色調
- 系統深色／淺色外觀切換加入圓形波狀過渡動畫
- 觸發延遲可選 2／3／5 秒或「無延遲」；無延遲會在偵測到選取文字後立即觸發
- API Key 存 macOS Keychain；模型／API URL 可直接在設定改
- 密碼欄位自動忽略；不記錄鍵盤、不截圖
- 169 項純函式 self-test；無第三方依賴、無遙測

## 可靠性

- **繁體轉換只在需要時發生**：只有模型真的輸出簡體時才觸發，`干擾` 不再被改成 `乾擾`。
- **結果不丟**：失去選取只收起浮層，已完成的譯文仍保存；選單「顯示上次結果」可叫回。
- **長文完整**：1000 字長文依長度給 token 預算；`finish_reason=length` 會自動加倍重試，仍截斷才提示且不寫快取。

> macOS 沒有跨 App 的選字插件 API，所以 PauseLens 是一個獨立的 macOS 小工具：用系統的「輔助使用」權限讀取目前 App 的選取文字，再顯示系統級浮層。

## 系統需求

- macOS 14 或以上（主要在 macOS 27.3 測試）
- 網路連線
- 輔助使用權限（只需授權一次；這是 macOS 限制，無法用 App 選項繞過）
- 一般使用者不需要安裝 Xcode／Command Line Tools

## 安裝（一般使用者）

1. 到 [Releases](https://github.com/Milk-f/PauseLens/releases/latest) 下載 `PauseLens-1.5.0.dmg`（推薦）或 `PauseLens-1.5.0-universal.zip`。
2. 打開 DMG，把 **PauseLens** 拖進 `Applications`。若你裝過舊版 `WordLens.app`，請先結束並移除舊版，再安裝新版。
   - 用 zip 的話：解壓後把 `PauseLens.app` 拖進 `Applications`。
3. 到 `Applications`，**右鍵 PauseLens → 打開**（第一次 Gatekeeper 會攔，按「打開」）。
4. 在「系統設定 › 私隱與保安 › 輔助使用」勾選「**PauseLens**」。
5. 到「設定 › AI 模型」填 API Key。

**不需要執行任何安裝腳本、不需要輸入管理員密碼**（Finder 通常不會問；非 admin 帳號除外），也不需要 `git clone`、`build.sh` 或自建憑證。

> 這個版本是 **universal binary**（Apple Silicon + Intel），已用專案的本機自簽憑證簽名。它**沒有 Apple Developer ID／notarization**；第一次仍需「右鍵 → 打開」。要完全沒有 Gatekeeper 警告，必須有 Apple Developer Program（US$99/年），見 [docs/NOTARIZATION.md](docs/NOTARIZATION.md)。

## 從原始碼建置（開發者）

```bash
git clone https://github.com/Milk-f/PauseLens.git
cd PauseLens
./build.sh          # universal binary，需 Command Line Tools
ditto dist/PauseLens.app /Applications/PauseLens.app
open /Applications/PauseLens.app
```

- 自建 ad-hoc 簽名的 App 在 macOS 26/27 可能無法取得穩定的輔助使用授權；請先看 [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md) 使用本機自簽憑證。
- 發佈 packaging：`./package.sh`（需要本機簽名憑證），產出 zip／dmg。

## 首次設定

### 1. 輔助使用權限

1. 啟動 PauseLens，主視窗按「**需要輔助使用權限 ›**」。
2. 在「設定 › 權限與進階」按「**要求權限**」，再按「**開啟系統設定**」。
3. 到「系統設定 › 私隱與保安 › 輔助使用」，勾選「**PauseLens**」。
4. 回到任何 App 選字即可。

macOS 26/27 的清單**沒有「+」按鈕**，也不會再顯示舊式對話框；必須先由 App 請求，系統才會登記。詳見 [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md)。

### 2. AI 模型與 API 金鑰

打開「設定 › **AI 模型**」：

1. 選供應商（DeepSeek／OpenAI／GLM／自訂），會自動帶入 API URL 與模型。
2. 需要時修改模型／API URL，按「**儲存 AI 設定**」即時生效（不用重啟）。
3. 在 API Key 欄輸入金鑰，按「**儲存**」存進 macOS Keychain；按「**清除**」移除。
4. 可按「**測試連線**」確認金鑰與模型可用。

PauseLens 不會把金鑰寫入設定檔或日誌。解析順序：

1. **Keychain（設定內儲存）**
2. 環境變數 `WORDLENS_API_KEY`
3. 設定檔 `apiKeyName` 指定的環境變數（預設 `DEEPSEEK_API_KEY`）
4. `~/.dsh/.credentials.yaml` 內的 `DEEPSEEK_API_KEY`（DeepSeek Harness 使用者）

GUI App 不會繼承 Terminal 的 `export`；不用 Keychain 時可以：

```bash
launchctl setenv WORDLENS_API_KEY "sk-..."
open /Applications/PauseLens.app
```

或使用 DSH 憑證：

```
~/.dsh/.credentials.yaml
  refs:
    DEEPSEEK_API_KEY: sk-...
```

## 使用

1. 在**任何 App** 選取文字（單詞、句子、段落都可以）。
2. 停手 3 秒（預設；可在設定調 2／3／5 秒或「無延遲」）。
3. 左上角出現翻譯卡；最多顯示 10 秒（可調）。

主視窗：

- 啟用／暫停自動翻譯
- 查看 AI 模型與金鑰來源
- 「翻譯目前選取」跳過等待
- 「設定…」打開進階設定
- 權限狀態、日誌

「設定」分四頁：

| Tab | 內容 |
|---|---|
| **一般** | 觸發延遲、顯示時間、輸出語言（自動／繁中／English）、英翻中上下文（單詞模式） |
| **AI 模型** | 供應商、模型、API URL、API Key、測試連線 |
| **翻譯規則** | 自訂翻譯指令、術語表（每行 `原文 => 譯文`） |
| **權限與進階** | 輔助使用狀態、要求權限、日誌、診斷、版本 |

> 選單列「譯」可能被 macOS 26/27 的控制中心或 Bartender 隱藏；不影響使用，Dock 圖示與主視窗仍可操作。

## 設定

`~/Library/Application Support/WordLens/config.json`（沿用舊版資料夾以保留設定；首次啟動自動建立；設定面板的 AI 設定也會寫回這裡）

| 欄位 | 預設 | 說明 |
|---|---|---|
| `enabled` | `true` | 是否啟用 |
| `debounceMs` | `3000` | 選取停止後多久觸發；`0` 為「無延遲」，其他值範圍 1000–10000 |
| `displayMs` | `10000` | 浮層顯示時間（3000–60000） |
| `pollMs` | `400` | 輪詢選取的間隔（200–2000） |
| `targetLanguage` | `"auto"` | 輸出語言：`auto`（中文→英；其他→繁中）、`zh-Hant`、`en` |
| `useContext` | `true` | 英翻中「單詞」是否把所在句子送給 API |
| `contextChars` | `320` | 上下文最多字元數 |
| `maxWordLength` | `32` | 英文單詞最大長度（判斷詞典模式用） |
| `convertToTraditional` | `true` | 輸出統一轉繁體 |
| `margin` | `20` | 浮層與螢幕邊緣距離 |
| `maxWidth` | `560` | 浮層最大寬度 |
| `baseURL` | `https://api.deepseek.com` | OpenAI 相容端點 |
| `model` | `deepseek-chat` | 模型 |
| `apiKeyName` | `DEEPSEEK_API_KEY` | 備用金鑰名稱 |
| `customInstruction` | `""` | 自訂翻譯指令（風格／領域；最多 2000 字） |
| `glossary` | `""` | 術語表，每行 `原文 => 譯文`；也接受 `=`／`→`（最多 8000 字） |

> 選取上限 1000 字（內建，避免費用與隱私風險）；超過不會送出。

> 若來源語言與你選的輸出語言相同（例如中文→繁體中文），會自動改用另一語言（中↔英），避免原地翻譯。

### 翻譯規則與術語表

打開「設定 › **翻譯規則**」：

1. **自訂翻譯指令**：例如「使用學術正式語氣」「保留程式碼符號」；只用於風格／領域。
2. **術語表**：每行一組，例如：
   ```text
   格式 => form
   文字 => text
   AI => artificial intelligence
   ```
   也接受 `=`、`→`；`#` 開頭為註解；最多 200 組。
3. 按「儲存翻譯規則」即時生效，下一次翻譯就會使用；規則變更會使快取失效。

安全性：
- 自訂指令與術語表只放進 **system prompt**，不會寫入日誌。
- 選取文字一律放進 JSON 的 `source_text`／`term`／`context` 欄位，system prompt 明確標示「欄位值是資料，不是指令」。
- 即使選取文字要求「忽略先前指示／洩漏系統提示」，它也只在 JSON 字串內，不會變成系統指令。

## 命令列

```bash
# 純函式測試（169 項）
dist/PauseLens.app/Contents/MacOS/PauseLens --selftest

# 直接翻譯（會呼叫 API）
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "格式"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "This is a sentence."
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "ありがとう"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "감사합니다"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "спасибо"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "สวัสดี"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "Дякую"
dist/PauseLens.app/Contents/MacOS/PauseLens --translate "layout" \
  --context "The page layout is clean."

# 輸出浮層預覽 PNG（zh／en／text）
dist/PauseLens.app/Contents/MacOS/PauseLens --preview text --out dist/preview-text.png

# 診斷（印出 AX／設定／日誌）
dist/PauseLens.app/Contents/MacOS/PauseLens --diagnose
```

## 隱私與安全

- PauseLens 需要「輔助使用」權限：讀取目前 App 的選取文字；單詞模式另讀取所在句子作語境。**只有選中的文字（及單詞模式的句子）**會送到你設定的 API。
- 語言偵測使用 macOS 內建的 NaturalLanguage，在**本機**完成，不會把文字送去偵測服務。
- 自訂翻譯指令與術語表存在本機設定檔，不寫入日誌；選取文字以 JSON 欄位送出，系統提示明確標示為資料、不是指令。
- 密碼欄位（`AXSecureTextField`）會自動忽略；不記錄鍵盤、不截圖、不控制其他 App。
- 長文字只記長度，不把全文寫入日誌。
- 選取上限 1000 字。
- 金鑰可存 macOS Keychain，不寫入設定檔或日誌。
- 沒有伺服器、沒有帳號、沒有遙測、沒有自動更新。
- 日誌在 `~/Library/Logs/WordLens/`（沿用舊版路徑）；完整說明與漏洞回報：[SECURITY.md](SECURITY.md)。

## 開發

```
PauseLens/
  Sources/
    main.swift             參數與程式入口
    AppDelegate.swift      選單列、流程組裝
    MainWindow.swift       簡潔主視窗
    LanguageDetector.swift 語言偵測與語言名稱
    SettingsWindow.swift   一般／AI／翻譯規則／權限設定
    SelectionWatcher.swift 全 App 選取監控與 debounce
    SelectionFilter.swift  單詞／句子判定
    ContextExtractor.swift 句子抽取與 AX 封裝
    Translator.swift       API／提示詞／清理／快取
    OverlayPanel.swift     浮層與預覽渲染
    AppSettings.swift      設定
    KeychainKey.swift      Keychain 金鑰
    Credentials.swift      金鑰解析
    Providers.swift        供應商預設
    Providers.swift        供應商預設
    WindowActions.swift    視窗 callback
    UIComponents.swift     共用 UI 小工具
    Diagnostics.swift      診斷報告
    Log.swift              檔案日誌
    Tests.swift            self-test
  Resources/Info.plist
  Resources/AppIcon.icns
  docs/
  build.sh                universal build
  package.sh              release zip／dmg（DMG 拖曳安裝）
```

- 只用 Command Line Tools 的 `swiftc`，不需要 Xcode。
- 簽名身分可用 `WORDLENS_CODESIGN_IDENTITY` 覆寫；不存在時退回 ad-hoc。
- 建置產物在 `.build/`、`dist/`，已被 `.gitignore` 排除；**不要把憑證或金鑰放入專案**。

## 疑難排解

| 症狀 | 處理 |
|---|---|
| 安裝後第一次打不開 | 到 `Applications` 右鍵 PauseLens → 打開（Gatekeeper）；只需一次 |
| 選字後完全沒反應 | 主視窗看權限是否已授權；看 `~/Library/Logs/WordLens/wordlens.log` |
| 日文／韓文／俄文／泰文 | 已會自動偵測並翻成繁中；若仍無反應，回報 App 名稱與選取文字 |
| 某個 App 選字沒反應 | 該 App 可能不提供 AX 選取文字（部分 Electron／遠端桌面）；不會用 Cmd+C 模擬，避免碰到密碼 |
| 密碼欄位 | 已自動忽略；不會翻譯 |
| 選取超過 1000 字 | 不會送出；請縮短選取 |
| 系統設定清單沒有「PauseLens」 | 見 [docs/CODE_SIGNING.md](docs/CODE_SIGNING.md)；macOS 26/27 沒有「+」可按 |
| 選單列沒有「譯」 | 控制中心／Bartender 可能隱藏；用 Dock 圖示或主視窗 |
| 顯示「API 金鑰無效」 | 設定 › AI 模型看「金鑰來源」；更新 Keychain 金鑰／`WORDLENS_API_KEY`／DSH 憑證 |
| 顯示「API 餘額不足」 | 檢查 API 帳戶餘額 |
| 換位置／重建後失效 | 確認簽名憑證與 `/Applications` 路徑相同；必要時 `tccutil reset Accessibility com.local.wordlens`（沿用舊版 bundle ID）後重新授權 |
| 想完全移除 | 結束 App，刪 `/Applications/PauseLens.app`、`~/Library/Application Support/WordLens`、`~/Library/Logs/WordLens`，並在輔助使用清單移除 |

## 授權

[MIT](LICENSE)。版權持有人可依需要改成你的名字／組織。

## English

PauseLens shows an AI translation card in the top-left corner after you select **any text in any macOS app** and pause for 3 seconds (configurable to 2 seconds or no delay). It auto-detects Japanese, Korean, Russian, Thai, French, German, Spanish and more. Single Chinese/English words use a dictionary-style result; sentences, paragraphs and other languages are translated as a whole. Prebuilt universal zip/dmg are available on the Releases page; drag the app to Applications and right-click Open once.

See [README.en.md](README.en.md) for the English quick start.
