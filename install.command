#!/bin/bash
set -u

DIR="$(cd "$(dirname "$0")" && pwd)"
APP="$DIR/WordLens.app"
if [ ! -d "$APP" ]; then APP="$DIR/dist/WordLens.app"; fi
if [ ! -d "$APP" ]; then
  osascript -e 'display alert "找不到 WordLens.app" message "請把 install.command 和 WordLens.app 放在同一個資料夾。" as critical' 2>/dev/null || true
  echo "錯誤：找不到 WordLens.app"
  exit 1
fi

DEST="${WORDLENS_INSTALL_DIR:-/Applications/WordLens.app}"
CERT_NAME="${WORDLENS_CODESIGN_IDENTITY:-WordLens Local Signing}"

echo "==> 單詞鏡 WordLens 安裝程式"
echo "    來源：$APP"
echo "    目的地：${DEST}"

pkill -f "${DEST}/Contents/MacOS/WordLens" 2>/dev/null || true

AUTHORITY="$(codesign -dv --verbose=2 "$APP" 2>&1 | awk -F= '/^Authority=/{print $2; exit}')"
if [ -z "$AUTHORITY" ] || [ "$AUTHORITY" = "adhoc" ]; then
  # 原始碼自建版本通常是 ad-hoc；若本機有自簽憑證，補簽一次。
  if security find-certificate -c "$CERT_NAME" >/dev/null 2>&1; then
    echo "==> 以本機憑證補簽：$CERT_NAME"
    echo "    （macOS 可能詢問鑰匙圈存取，請按「永遠允許」）"
    if ! codesign --force --deep --sign "$CERT_NAME" --identifier com.local.wordlens "$APP" >/dev/null 2>&1; then
      echo "==> 警告：補簽失敗，維持 ad-hoc；輔助使用權限可能無法保留"
    fi
  else
    echo "==> 警告：這個 App 是 ad-hoc 簽名，且找不到本機憑證 $CERT_NAME"
    echo "    請改用 Release 的 prebuilt 版本，或先看 docs/CODE_SIGNING.md"
  fi
else
  echo "==> 簽名：${AUTHORITY}（已預先簽名，無需建立憑證）"
fi

codesign --verify --deep --strict "$APP" >/dev/null 2>&1 || echo "==> 警告：codesign 驗證未通過"

xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true

if ! ditto "$APP" "$DEST" 2>/dev/null; then
  echo "==> 需要管理員權限，請在系統對話框輸入密碼"
  osascript - "$APP" "$DEST" <<'APPLESCRIPT'
on run argv
  set src to item 1 of argv
  set dst to item 2 of argv
  do shell script "/bin/rm -rf " & quoted form of dst with administrator privileges
  do shell script "/usr/bin/ditto " & quoted form of src & " " & quoted form of dst with administrator privileges
end run
APPLESCRIPT
fi
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true

if [ "${OPEN_AFTER_INSTALL:-1}" = "1" ]; then
  open "$DEST" 2>/dev/null || true
  open "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility" 2>/dev/null || true
  osascript -e 'display dialog "單詞鏡已安裝到 /Applications。\n\n請在「系統設定 › 隱私權與安全性 › 輔助使用」勾選「單詞鏡」。\n\n如果清單沒有它：回到 WordLens 主視窗，按「需要輔助使用權限 ›」，再按「要求權限」讓系統登記。" buttons {"好"} default button 1 with title "WordLens 安裝完成"' 2>/dev/null || true
fi

echo "==> 完成：${DEST}"
echo "    如要移除：結束 App，刪除 ${DEST}，並在輔助使用清單移除。"
