# 發佈流程

## 產物

`./package.sh` 會產生：

- `dist/WordLens-<version>-universal.zip`：內含 `WordLens.app`、`README.md`、`LICENSE`
- `dist/WordLens-<version>.dmg`：App + `Applications` 捷徑 + README + LICENSE（標準拖曳安裝）
- 兩個檔案的 SHA-256

App 是 **universal binary**（arm64 + x86_64），並用本機自簽憑證簽名。
**不安裝腳本、不要求管理員密碼、不跑 `xattr`**；使用者把 App 拖進 `/Applications`，右鍵打開一次。

## 前置條件

- 本機 Keychain 內有 `WordLens Local Signing`（或設定 `WORDLENS_CODESIGN_IDENTITY`）。
- 一般使用者不需要憑證；只有發佈者需要，因為 `package.sh` 會拒絕 ad-hoc 簽名的 App。
- **同一把憑證必須用於之後所有版本**，否則使用者的 TCC 輔助使用授權與 Keychain 金鑰會失效。
- 憑證私鑰不要提交到 repo；請在 Keychain 或加密備份中保存。任何拿到私鑰的人都能簽出同身分 App，繼承使用者的 TCC 權限。

## 步驟

```bash
cd WordLens
./package.sh
```

`package.sh` 會：

1. `./build.sh` 編譯 universal binary 並簽名。
2. 檢查 `codesign` 的 `Authority` 不是 `adhoc`。
3. 組 `release/`（App + README + LICENSE）。
4. 產生 zip、DMG、SHA-256。

檢查 DMG：

```bash
hdiutil attach -nobrowse -readonly dist/WordLens-1.2.4.dmg
ls -la /Volumes/WordLens
hdiutil detach /Volumes/WordLens
```

發佈：

```bash
git tag -a v1.2.4 -m "WordLens 1.2.4"
git push origin v1.2.4
```

在 GitHub Release 上傳：

- `WordLens-1.2.4-universal.zip`
- `WordLens-1.2.4.dmg`
- 另可附上 source zip

Release notes 請列出 SHA-256、安裝步驟、已知限制（未 notarized）。

## 使用者安裝流程

1. 下載 DMG（或 zip）。
2. 打開 DMG，把 **WordLens** 拖進 `Applications`。
3. 到 `Applications`，右鍵 WordLens → 打開（Gatekeeper 第一次攔截）。
4. 在「系統設定 › 私隱與保安 › 輔助使用」勾選「單詞鏡」。
5. 到「設定 › AI 模型」填 API Key。

不需要執行腳本、不需要 `sudo`、不需要自建憑證。

## 為什麼不是 Developer ID／notarized

目前沒有 Apple Developer Program 的 **Developer ID Application** 憑證，所以：

- `spctl -a -vvv -t exec` 不會通過；
- 首次下載仍需右鍵打開（quarantine）；
- 這是過渡方案，不應謊稱已公證。

要根治，見 [NOTARIZATION.md](NOTARIZATION.md)：需要 Apple Developer Program（US$99/年），把 `WORDLENS_NOTARIZE=1` 與 `NOTARY_PROFILE` 傳給 `package.sh`，由它依序完成「簽名（hardened runtime + timestamp）→ 公證 → staple → 打包」。
