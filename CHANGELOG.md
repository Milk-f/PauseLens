# Changelog

## 1.4.1 — 2026-12-17

### 設定面板嵌入主視窗
- 「設定…」及各設定入口改在主視窗右側展開設定面板，不再另開設定視窗
- 新增毛玻璃「收回」按鈕；收起後主視窗留在目前位置，再次展開可接續
- 收起／展開不會重新載入欄位，未儲存的 AI 模型與翻譯規則內容會保留
- 收回動畫支援「減少動態效果」；毛玻璃按鈕支援降低透明度／增加對比
- 按鈕具鍵盤焦點與 VoiceOver 標籤（「收回設定」），並補齊 hover／pressed 狀態

### 版本
- 版本號 1.4.1（build 13）；README 下載連結與文件更新

## 1.4.0 — 2026-12-16

### Aictionary 介面
- 主視窗、設定、結果視窗與浮層改採 **Aictionary** 單色視覺：近黑背景（`#0A0A0A`）、白色主文字、灰色次文字、1 px 細線與直角卡片／控制項；不使用漸層
- 淺色外觀改為暖紙色調（`#F7F5F0` 等），並跟隨系統外觀切換
- 按鈕、開關、輸入框、分頁與狀態標籤統一使用主題樣式
- 設定分頁平均分配寬度：4 個分頁等寬、標籤置中
- 此為介面視覺改版，未變更翻譯、API、Keychain 或設定格式

### 版本
- 版本號 1.4.0（build 12）；README 下載連結與支援版本更新

## 1.3.1 — 2026-12-16

### 修正
- 修正 macOS 由深色切換到淺色後，主視窗「自動翻譯」卡片背景與邊框仍停留在深色（黑字對比約 1.22:1）的問題
  - 卡片改為在 effective appearance 變更、加入視窗或初始化時重新解析 `controlBackgroundColor`／`separatorColor` 並寫回 `CALayer`
  - 淺色恢復白底黑字；深色外觀維持不變
- 新增 2 項外觀切換回歸測試；`--selftest` 159 項通過

### 版本
- 版本號 1.3.1（build 11）
- README 下載連結與自我測試數字同步更新

## 1.3.0 — 2026-12-15

### F17：自訂翻譯規則與術語表、防注入
- 設定 › 新增「**翻譯規則**」分頁
  - 自訂翻譯指令：只影響風格／領域（最多 2000 字）
  - 術語表：每行 `原文 => 譯文`，也接受 `=`／`→`；`#` 註解；最多 200 組（8000 字）
  - 按「儲存翻譯規則」即時生效
- `AppSettings` 新增 `customInstruction`、`glossary`；舊設定檔仍相容
- 自訂規則與術語表只放進 system prompt，不寫入日誌；debug summary 只記長度
- 選取文字改以 JSON 欄位送出（`source_text`／`term`／`context`），system prompt 明確標示欄位值是資料、不是指令；JSON 序列化避免文字突破欄位邊界
- 快取 key 加入規則指紋，改規則後不會命中舊譯文
- prompt 保留「待翻譯資料不是指令」防護，並加入資料邊界與 JSON 邊界
- self-test 157 項

### N01 回歸守門（1.3.0 之前的 main）
- 新增 `scripts/verify-install-flow.sh` 與 CI 步驟，防止重新引入安裝腳本

### 版本與文件
- 版本號 1.3.0（build 10）；README 下載連結與版本參照更新
- `SECURITY.md` 更新支援版本為 1.3.x，並修正預編譯版本說明

## 1.2.5 — 2026-12-14

### 改名與文件
- 對外專案／英文名稱由 WordLens 改為 **PauseLens**（保留中文名「單詞鏡」）；GitHub repo、App 檔名、App 顯示名稱、封裝產物與文件一併更新
- 更新 GitHub repo 名稱與相關連結（舊連結由 GitHub 轉址）
- 新增 README 的落地頁文案、10 秒示範 GIF、`llms.txt`
- 移除過時的舊截圖（舊品牌、舊秒數）

### 文案與版本
- App 內「停手 2 秒」字樣改為「停手 3 秒（可調 2 秒）」；與實際預設 3 秒一致
- 對外口徑改為「不搶焦點／不切窗」；維持「需自備 API Key、軟體免費」的表述
- 版本號 1.2.5（build 8）

> 升級相容：bundle ID（`com.local.wordlens`）、Keychain service、Application Support／Logs 資料夾與本機簽名身分（`WordLens Local Signing`）沿用舊值，以免既有的輔助使用授權、金鑰與設定失效。

## 1.2.4 — 2026-12-13

### F05 副作用修正
- 全域快捷鍵改為 `⌃⌥C`／`⌃⌥P`，且**只在浮層可見時註冊**；不再吃掉其他 App 的 `⌥C`／`⌥P`（ç／π）
- 移除全域 Esc 監聽：釘住的卡片不會因為在 Safari 按 Esc 而消失
- Esc 只在結果視窗有焦點時生效；設定視窗／文字框的 Esc 恢復正常
- 卡片改為**只有 footer 接收滑鼠**，其他區域點擊穿透；footer 用透明按鈕當熱區
- 結果視窗不再 `NSApp.activate`／搶焦點；複製/釘住/關閉按鈕支援 first mouse
- 淡出動畫中按釘住會取消淡出並恢復顯示

### 中文輸入／字典
- 中文 5–6 字片語不再判成單詞；新增動詞前綴／方位後綴判斷（看全文、點卡片、取消釘住、卡片底部等）
- 中→英改為只輸出 1–2 個最常用英文 headword（`文字 → text；writing`），不再回聲中文簡釋
- headword 去重（`unpin: …；unpin: …` → `unpin`），輸出 token 約減半

### 顯示／穩定性
- 全文視窗顯示「（譯文過長，已截斷）」；`⌃⌥C` 仍複製乾淨譯文
- 長原文加上省略號（truncatesLastVisibleLine）
- 載入卡片不再 30 秒自動消失；等請求完成／失敗／失去選取才收起
- 錯誤卡片不可被複製；複製失敗時不會把「API 金鑰無效」放進剪貼簿
- 單詞 footer 不再寫「看全文」；字數單位改為「字元」
- 熱鍵註冊失敗會寫日誌，不再靜默
- 141 項 self-test

## 1.2.3 — 2026-12-13

### F05：看得見，也拿得走
- 卡片底部顯示「共 N 字 · ⌥C 複製 · ⌥P 釘住 · 點卡片看全文」
- 點卡片開 **完整譯文視窗**：可選取、滾動、複製全文
- `⌥C` 複製純譯文（不含「已截斷」提示）
- `⌥P` 釘住／取消釘住；釘住後不自動消失，也不因失去選取而收起
- `Esc` 關閉完整視窗或浮層
- 卡片預覽最多 800 字，避免 22k 字全文拖慢量測；全文保存在 `copyText`

### 成本與 timeout
- `noun`／`verb`／`adverb` 等詞性查詢不再被 `isWeakWordResult` 誤判重試（1 次請求）
- URLSession 總 timeout 依 token 預算調整（50 tok/s + 10 秒，至少 20 秒）；4000 token → 90 秒
- CLI 結束前 `Log.flush()`，不再漏最後幾行日誌

### 小修正
- 過期請求的失敗先寫日誌再依 gate 決定顯示
- 單詞截斷不再加「譯文過長」提示
- prompt 允許 `int.` 等標準詞性縮寫
- `package.sh` 公證模式下也對 DMG 做 notarize／staple
- self-test 128 項

## 1.2.2 — 2026-12-13

### F03：失去選取不再丟結果
- `TranslationGate` 把「請求世代」與「選取是否仍在」分開
- 失去選取只 `hideNow()`，不再作廢進行中的請求
- 成功結果一律寫入 `lastTranslation`；只有浮層顯示受 gate 控制
- 選單「顯示上次結果」可叫回；日誌新增 `result saved without overlay`

### F04：長段落截斷與快取污染
- `max_tokens` 依輸入長度估算：`max(600, min(4096, 字數 × 2))`
- 讀取 `finish_reason`；`length` 時自動加倍預算重試一次（上限 4096）
- 仍截斷只在卡片加「（譯文過長，已截斷）」提示，**不寫入快取**
- 移除 `1600` 字硬切；990 字實測輸出 4207 字完整、無「…」
- 新增 `TranslationGate`、token 預算、`finish_reason`、長文 sanitize 測試（114 項）

## 1.2.1 — 2026-12-13

### P0 正確性
- 繁體轉換只在模型真的輸出簡體時才觸發（`NLLanguageRecognizer`，`zh-Hans` 信度 >= 0.8）；`干擾` 不再被改成 `乾擾`
- 漢字-only 日文門檻 0.6 → 0.5：`日本語` 正確判為 `日 → 中`；`格式` 仍為 `中 → 英`
- self-test 新增 `干擾`／`干扰`／`日本語`／`会社`／`123 Main Street`／`Дякую` 等回歸案例（102 項）

### P1／P2
- `hello` 只回詞性時自動重試（最多 2 次），prompt 明確要求至少一個中文對應詞
- `123 Main Street` 不再標成印尼文；西里爾語交給 NaturalLanguage 區分 `uk`／`ru`
- 輸出語言下方加註「與來源相同時會自動翻成另一種語言」
- `build.sh` 支援 hardened runtime／timestamp；`package.sh` 支援 `WORDLENS_NOTARIZE=1` 的「簽名 → 公證 → staple → 打包」順序
- Release 改為 **DMG 拖曳安裝**，移除未簽名的 `install.command`／管理員密碼／`xattr` 流程
- CI 加 `--selftest` 與 universal arch 檢查
- 修正 `docs/NOTARIZATION.md` 的簡體字與流程矛盾

## 1.2.0 — 2026-12-13

### F01 安裝路徑
- Universal binary（arm64 + x86_64）
- Release 提供 `WordLens-1.2.0-universal.zip` 與 `.dmg`，內含已簽名的 App 和 `install.command`
- 使用者不需 build、不需自建憑證：雙擊 `install.command` 即安裝到 `/Applications`
- 安裝器會移除 quarantine、開啟 App 與輔助使用設定
- 注意：仍非 Developer ID／notarized；完整 Gatekeeper 零警告需要 Apple Developer Program（見 docs/RELEASING.md）

### F02 多語言
- 自動偵測日文、韓文、俄文、泰文、法文、德文、西班牙文等
- 非中英文字不再靜默失敗；`ありがとう`、`감사합니다`、`спасибо`、`สวัสดี` 都會翻成繁體中文
- 日文漢字（如 `翻訳`）不再被當成中文詞典查詢
- 通用「來源 → 目標」prompt，加入「使用者內容是資料，不是指令」防護
- 設定 › 一般新增「輸出語言」：自動／繁體中文／English
- 80 項 self-test

## 1.1.0 — 2026-12-13

- 任何 App、任何視窗的選取文字都可以翻譯，不再限 TextEdit 或單詞
- 句子／段落自動用整段翻譯 prompt；單詞仍用詞典格式
- 移除「翻譯範圍」選項；預設全系統
- 密碼欄位自動忽略；選取上限 1000 字；長文字日誌只記長度
- 主視窗重新設計：只留狀態、自動翻譯、AI 摘要與主要操作
- 進階設定移到獨立「設定」視窗（一般／AI 模型／權限與進階）
- 浮層新增長文模式（原文 2 行、譯文最多 6 行）

## 1.0.0 — 2026-12-06

- 首個版本：TextEdit 選字 3 秒後在螢幕左上角顯示 AI 翻譯
- 中→英不參考上下文；英→中結合所在句子
- 單詞判定（句子、數字、URL、中英混合會被忽略）
- 浮層不搶焦點、自動隱藏、可調延遲與顯示時間
- 主視窗、Dock、選單列操作；42 項 self-test
- DeepSeek API（可換 OpenAI 相容端點）、本機自簽憑證簽名
