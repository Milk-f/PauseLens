# macOS 簽名與輔助使用權限

> **一般使用者**：不需要看這份文件。請下載 Release 的 DMG，把 App 拖進 `/Applications`，到 `Applications` 右鍵 App → 打開（第一次 Gatekeeper 攔截）。預編譯版已由發佈者用本機自簽憑證簽名；不需要執行腳本或建立憑證。
>
> 以下說明給**自行建置／開發者**，以及為什麼 macOS 26/27 需要穩定的簽名身分。

## 為什麼 ad-hoc 不行

macOS 15（Sequoia）起、特別是 macOS 26（Tahoe）之後，TCC（私隱權限）對輔助使用的判斷變嚴格：

- **需要穩定的簽名身分**：每次 build 都用 ad-hoc 會讓 TCC 覺得是「另一個 binary」，權限會重置，甚至不會出現在清單。
- **需要 `.app` bundle**：macOS 26/27 的輔助使用清單會拒絕裸 Mach-O；必須是 bundle，TCC 才會用 bundle ID 記錄。
- **清單沒有「+」**：macOS 26/27 的「私隱與保安 › 輔助使用」不再提供手動加入；必須由 App 呼叫 `AXIsProcessTrustedWithOptions` 讓系統登記。
- **放到 `/Applications`**：macOS 26/27 對 `/Applications` 內的 bundle 接受度最好。

## 建立本機自簽憑證（一次）

1. 打開「鑰匙圈存取」（Keychain Access）。
2. 選單：**鑰匙圈存取 › 憑證輔助程式 › 建立憑證…**
3. 填寫：
   - 名稱：`WordLens Local Signing`
   - 身分識別類型：**自簽根憑證**
   - 憑證類型：**程式碼簽署**
4. 建立。
5. 確認憑證存在：

```bash
security find-certificate -c "WordLens Local Signing" 2>&1 | head -3
```

> 名稱不一定要用 `WordLens Local Signing`；可用環境變數指定：
> `WORDLENS_CODESIGN_IDENTITY="你的憑證名稱" ./build.sh`

## 建置與簽名

```bash
./build.sh
codesign -dv --verbose=2 dist/PauseLens.app 2>&1 | grep -E 'Authority|Identifier'
```

預期看到：

```
Authority=WordLens Local Signing
Identifier=com.local.wordlens
```

若憑證不存在，`build.sh` 會退回 ad-hoc 簽名；這樣在 macOS 26/27 可能無法授權，只適合開發預覽。

## 安裝到 /Applications

```bash
ditto dist/PauseLens.app /Applications/PauseLens.app
open /Applications/PauseLens.app
```

發佈流程與公證步驟見 [RELEASING.md](RELEASING.md) 與 [NOTARIZATION.md](NOTARIZATION.md)。

## 授權輔助使用

macOS 26/27 不再彈出舊式「Open System Settings」對話框，流程是：

1. 啟動 PauseLens，主視窗按「**需要輔助使用權限 ›**」。
2. 在「設定 › 權限與進階」按「**要求權限**」。
3. 按「**開啟系統設定**」。
4. 到「系統設定 › 私隱與保安 › 輔助使用」，勾選「**PauseLens**」。
5. 回到任何 App 選字。

如果清單空白：

- 關閉 System Settings 再開。
- 重新啟動 PauseLens，再到「設定 › 權限與進階」按一次「要求權限」。
- 確認 App 在 `/Applications`，且 `codesign -dv` 顯示 `Authority=WordLens Local Signing`（不是 `adhoc`）。
- 檢查是否有 Bartender 等選單列管理器把圖標隱藏（不影響權限，只影響選單列圖示）。

## 重建與權限保留

- 使用**同一個憑證**、**同一個 bundle ID**、**同一個 `/Applications` 路徑**重建，權限通常會保留。
- 移動 App、改用 ad-hoc、換憑證、改 bundle ID，會讓 TCC 視為新 App，需要重新授權。
- 若權限卡住，可重置該 App 的記錄：

```bash
tccutil reset Accessibility com.local.wordlens
```

然後重新啟動 App，再走一次授權流程。

## 常見問題

| 症狀 | 處理 |
|---|---|
| 清單沒有「PauseLens」 | 確認不是 ad-hoc、在 `/Applications`、且已在「設定 › 權限與進階」按「要求權限」 |
| 勾選後仍無效 | 結束 App 再開；必要時 `tccutil reset` 後重試 |
| 重建後失效 | 確認新 build 的 `Authority` 與之前相同 |
| 選單列沒有「譯」 | 由 Bartender／控制中心管理，見 README 疑難排解 |
