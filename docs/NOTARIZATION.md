# Developer ID 與公證（待辦）

目前 Release 是用本機自簽憑證簽名；App 拖進 `/Applications` 後仍要右鍵打開一次。**不是** Developer ID／notarized。

要讓一般使用者「雙擊即開、沒有 Gatekeeper 警告」，需要 Apple Developer Program（US$99/年）：

1. 建立 **Developer ID Application** 憑證並安裝到 Keychain。
2. 建立 notarytool profile（只需一次）：
   ```bash
   xcrun notarytool store-credentials "wordlens-notary" \
     --apple-id "you@example.com" --team-id "TEAMID" \
     --password "app-specific-password"
   ```
3. 用同一個 `package.sh` 完成「簽名 → 公證 → staple → 打包」：
   ```bash
   WORDLENS_CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
   WORDLENS_NOTARIZE=1 \
   NOTARY_PROFILE="wordlens-notary" \
   ./package.sh
   ```
   `build.sh` 會在 Developer ID 或 `WORDLENS_NOTARIZE=1` 時加上
   `--options runtime --timestamp`；`package.sh` 會在打包 **之前** 送出公證並 staple，
   不會在公證後重新簽名。

4. 驗證：
   ```bash
   codesign -dv --verbose=4 dist/PauseLens.app   # flags=0x10000(runtime)
   xcrun stapler validate dist/PauseLens.app
   spctl -a -vvv -t exec dist/PauseLens.app      # accepted, Notarized Developer ID
   spctl -a -vvv -t install dist/PauseLens.app
   ```
   應顯示 `accepted`、`source=Notarized Developer ID`。

在沒有 Developer ID 前，DMG 拖曳 + 右鍵打開是過渡方案；不要謊稱已公證。
