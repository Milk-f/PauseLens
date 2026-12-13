# 發佈流程

## 產物

`./package.sh` 會產生：

- `dist/WordLens-<version>-universal.zip`：內含 `WordLens.app`、`install.command`、`README.md`、`LICENSE`
- `dist/WordLens-<version>.dmg`：同上內容的磁碟映像
- 兩個檔案的 SHA-256

App 是 **universal binary**（arm64 + x86_64），並用本機自簽憑證簽名。

## 前置條件

- 本機 Keychain 內有 `WordLens Local Signing`（或設定 `WORDLENS_CODESIGN_IDENTITY`）。
- 一般使用者不需要憑證；只有發佈者需要，因為 `package.sh` 會拒絕 ad-hoc 簽名的 App。
- **同一把憑證必須用於之後所有版本**，否則使用者的 TCC 輔助使用授權與 Keychain 金鑰會失效。
- 憑證私鑰不要提交到 repo；請在 Keychain 或加密備份中保存。

## 步驟

```bash
cd WordLens
./package.sh
```

`package.sh` 會：

1. `./build.sh` 編譯 universal binary。
2. 檢查 `codesign` 的 `Authority` 不是 `adhoc`。
3. 組 `release/`（App + 安裝器 + README + LICENSE）。
4. 產生 zip、dmg、SHA-256。

測試安裝器（不覆蓋 /Applications）：

```bash
WORDLENS_INSTALL_DIR=/tmp/wl-test/WordLens.app OPEN_AFTER_INSTALL=0 \
  release/install.command
```

發佈：

```bash
git tag -a v1.2.0 -m "WordLens 1.2.0"
git push origin v1.2.0
```

在 GitHub Release 上傳：

- `WordLens-1.2.0-universal.zip`
- `WordLens-1.2.0.dmg`
- 另可附上 source zip

Release notes 請列出 SHA-256、安裝步驟、已知限制（未 notarized）。

## 使用者安裝流程

1. 下載 zip／dmg。
2. 右鍵 `install.command` → 打開（Gatekeeper 第一次會攔）。
3. 輸入管理員密碼（如需要）。
4. 到「系統設定 › 私隱與保安 › 輔助使用」勾選「單詞鏡」。

`install.command` 會：

- 移除 App 的 quarantine；
- 若 App 是 ad-hoc（原始碼自建版）且本機有憑證，補簽一次；Release 版已預先簽名，不會動簽名；
- 複製到 `/Applications`；
- 開啟 App 與輔助使用設定。

## 為什麼不是 Developer ID／notarized

目前沒有 Apple Developer Program 的 **Developer ID Application** 憑證，所以：

- `spctl -a -vvv -t install` 不會通過；
- 首次下載仍需右鍵打開安裝器（quarantine）；
- 安裝器用 `xattr -dr com.apple.quarantine` 讓 App 可執行。

要根治，需要 Apple Developer Program（US$99/年）並：

1. 在 Apple Developer 建立 **Developer ID Application** 憑證。
2. 以 `codesign --options runtime --timestamp` 簽名（必要時加 hardened runtime）。
3. `xcrun notarytool submit ... --wait` 公證。
4. `xcrun stapler staple WordLens.app`。
5. 重新打包 zip／dmg；這樣 `spctl` 與 Gatekeeper 才會完全放行。

程式沒有 App Sandbox（Accessibility 需要），所以不需要 App Store，也不應為上架拿掉 AX。
