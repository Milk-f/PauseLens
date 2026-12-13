# Developer ID 與公證（待辦）

目前 Release 是用本機自簽憑證簽名，並由 `install.command` 移除 quarantine；**不是** Developer ID／notarized。

要讓一般使用者「雙擊即開、沒有 Gatekeeper 警告」，需要 Apple Developer Program（US$99/年）：

1. 建立 **Developer ID Application** 憑證並安裝到 Keychain。
2. 簽名：
   ```bash
   codesign --force --deep --options runtime --timestamp \
     --sign "Developer ID Application: Your Name (TEAMID)" \
     --identifier com.local.wordlens dist/WordLens.app
   ```
3. 公證：
   ```bash
   ditto -c -k --keepParent dist/WordLens.app /tmp/WordLens.zip
   xcrun notarytool submit /tmp/WordLens.zip \
     --apple-id "you@example.com" --team-id "TEAMID" \
     --password "app-specific-password" --wait
   xcrun stapler staple dist/WordLens.app
   ```
4. 重新 `./package.sh`（會用 Developer ID 簽名）並上傳 zip／dmg。
5. 驗證：
   ```bash
   spctl -a -vvv -t install dist/WordLens.app
   ```
   應显示 `accepted`、`source=Notarized Developer ID`。

在沒有 Developer ID 前，`install.command` 是過渡方案；不要謊稱已公證。
