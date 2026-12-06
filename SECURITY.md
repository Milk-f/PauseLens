# 安全政策 / Security Policy

## 支援版本

| 版本 | 支援 |
|---|---|
| 1.0.x | ✅ |

## 回報安全問題

請使用 GitHub 的 **Private vulnerability reporting**（Repository → Security → Advisories → Report a vulnerability）回報，不要在公開 issue 貼出可利用細節、API 金鑰或個人資料。

回報時請提供：macOS 版本、WordLens 版本、重現步驟、預期/實際行為。若涉及金鑰，請先撤銷該金鑰。

## 安全模型

WordLens 是一個本機 macOS App，沒有伺服器、沒有帳號系統、沒有自動更新。

### 權限

- 需要「輔助使用」（Accessibility）權限，用途**只有**讀取 TextEdit 目前選取的文字（`AXSelectedText`），以及為英翻中抽取所在句子而讀取目前文字檢視的內容；**只有選中的詞與該句子**會傳送，句子可關閉。
- 不會記錄鍵盤輸入、不會截圖、不會模擬滑鼠/鍵盤、不會控制其他 App。
- 輔助使用是強大的系統權限；請只從原始碼自行建置，或審查程式碼後再授權。

### 網絡

- 只會連線到使用者設定的 OpenAI 相容端點（預設 `https://api.deepseek.com/chat/completions`）。
- 傳送內容：選中的**單詞**；英翻中時另傳**所在句子**（可在主視窗或設定關閉「英翻中時結合所在句子」）。
- 不會傳送螢幕、檔案、瀏覽紀錄、鍵盤輸入或遙測資料。
- API 供應商如何處理資料，取決於該供應商的政策。

### 金鑰

- 金鑰來源（依序）：`WORDLENS_API_KEY` 環境變數 → 設定檔 `apiKeyName` 指定的環境變數 → `~/.dsh/.credentials.yaml` 的同名項目。
- App **不會**把金鑰寫入日誌、設定檔、錯誤訊息或網路以外的地方。
- 本儲存庫**不包含**任何 API 金鑰、憑證私鑰或個人憑證。`.gitignore` 已排除 `.build/`、`*.pem`、`*.p12`、`*.key`、日誌等。
- 若你需要自行簽名，`build.sh` 只使用你 Keychain 內的憑證，不會把私鑰複製到專案。

### 日誌

- 日誌位於 `~/Library/Logs/WordLens/wordlens.log`。
- 可能包含選中的詞彙與翻譯結果（方便除錯），但**不包含**金鑰或完整上下文（只記長度）。
- 如不希望保留，可刪除整個 `~/Library/Logs/WordLens`。

### 網絡端點

- 請使用 **HTTPS** 端點；若把 `baseURL` 改成 HTTP，API 金鑰與選字內容會以明文在網絡傳送（本機 `localhost` 除外）。
- 不要使用來源不明的預編譯 WordLens；本專案沒有官方預編譯版本，請自行建置或審查原始碼。

### 簽名與供應鏈

- 無第三方套件依賴，只使用 Apple 的 AppKit / Foundation / ApplicationServices。
- 專案使用本機自簽憑證簽名（ad-hoc 在 macOS 26/27 無法取得輔助使用）；憑證私鑰不會進入儲存庫。
- App 未經 Apple 公證（notarization），只適合自行建置/本機使用。

## 給貢獻者

- 不要提交 API 金鑰、`.build/`、`dist/`、日誌、憑證或個人路徑。
- 提交前執行：

```bash
git status
grep -RIn --exclude-dir=.git -E 'sk-[A-Za-z0-9]{8,}|BEGIN (RSA )?PRIVATE KEY|/Users/[A-Za-z0-9._-]+' .
```

- 若曾誤提交金鑰，請立即撤銷並改寫歷史（`git filter-repo`），不要只刪除檔案。
