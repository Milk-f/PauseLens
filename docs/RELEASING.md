# 發佈流程

## 產物

`./package.sh` 會產生：

- `dist/PauseLens-<version>-universal.zip`：內含 `PauseLens.app`、`README.md`、`LICENSE`
- `dist/PauseLens-<version>.dmg`：App + `Applications` 捷徑 + README + LICENSE（標準拖曳安裝）
- 上述兩個檔案的 SHA-256

發佈時另備 `dist/PauseLens-<version>-source.zip`（用 `git archive` 由 tag 產生，見下方）。

App 是 **universal binary**（arm64 + x86_64），並用本機自簽憑證簽名。
**不安裝腳本、不要求管理員密碼、不跑 `xattr`**；使用者把 App 拖進 `/Applications`，右鍵打開一次。

## 前置條件

- 本機 Keychain 內有 `WordLens Local Signing`（或設定 `WORDLENS_CODESIGN_IDENTITY`）。
- 為保留舊版使用者的 TCC 權限、Keychain 金鑰與設定，bundle ID（`com.local.wordlens`）、簽名身分（`WordLens Local Signing`）與資料夾 `~/Library/Application Support/WordLens`／`~/Library/Logs/WordLens` 沿用舊值。
- 一般使用者不需要憑證；只有發佈者需要，因為 `package.sh` 會拒絕 ad-hoc 簽名的 App。
- **同一把憑證必須用於之後所有版本**，否則使用者的 TCC 輔助使用授權與 Keychain 金鑰會失效。
- 憑證私鑰不要提交到 repo；請在 Keychain 或加密備份中保存。任何拿到私鑰的人都能簽出同身分 App，繼承使用者的 TCC 權限。

## 步驟

```bash
cd PauseLens
./package.sh
```

CI 會執行 `scripts/verify-install-flow.sh`：若重新加入安裝腳本、管理員密碼提示、quarantine xattr，或 DMG 缺少 `Applications` 捷徑，建置會失敗。

`package.sh` 會：

1. `./build.sh` 編譯 universal binary 並簽名。
2. 檢查 `codesign` 的 `Authority` 不是 `adhoc`。
3. 組 `release/`（App + README + LICENSE）。
4. 產生 zip、DMG、SHA-256。

檢查 DMG：

```bash
hdiutil attach -nobrowse -readonly dist/PauseLens-1.5.0.dmg
ls -la /Volumes/PauseLens
hdiutil detach /Volumes/PauseLens
```

發佈：

```bash
git tag -a v1.5.0 -m "PauseLens 1.5.0"
git push origin v1.5.0
```

在 GitHub Release 上傳：

- `PauseLens-1.5.0-universal.zip`
- `PauseLens-1.5.0.dmg`
- `PauseLens-1.5.0-source.zip`

source zip 可用下列指令產生（先 commit、再對 tag 產生）：

```bash
git archive --format=zip --prefix=PauseLens-1.5.0/ -o dist/PauseLens-1.5.0-source.zip v1.5.0
```

Release notes 請列出 SHA-256、安裝步驟、已知限制（未 notarized）。

## 使用者安裝流程

1. 下載 DMG（或 zip）。
2. 打開 DMG，把 **PauseLens** 拖進 `Applications`。若已安裝舊版 `WordLens.app`，請先結束並移除舊版。
3. 到 `Applications`，右鍵 PauseLens → 打開（Gatekeeper 第一次攔截）。
4. 在「系統設定 › 私隱與保安 › 輔助使用」勾選「PauseLens」。
5. 到「設定 › AI 模型」填 API Key。

不需要執行腳本、不需要 `sudo`、不需要自建憑證。

## 為什麼不是 Developer ID／notarized

目前沒有 Apple Developer Program 的 **Developer ID Application** 憑證，所以：

- `spctl -a -vvv -t exec` 不會通過；
- 首次下載仍需右鍵打開（quarantine）；
- 這是過渡方案，不應謊稱已公證。

要根治，見 [NOTARIZATION.md](NOTARIZATION.md)：需要 Apple Developer Program（US$99/年），把 `WORDLENS_NOTARIZE=1` 與 `NOTARY_PROFILE` 傳給 `package.sh`，由它依序完成「簽名（hardened runtime + timestamp）→ 公證 → staple → 打包」。
