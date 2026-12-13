#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
cd "$ROOT"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Resources/Info.plist)"
RELEASE="$ROOT/release"
ZIP="$ROOT/dist/WordLens-${VERSION}-universal.zip"
DMG="$ROOT/dist/WordLens-${VERSION}.dmg"

echo "==> Building WordLens $VERSION (universal)"
./build.sh

SIGN_INFO="$(codesign -dv --verbose=2 dist/WordLens.app 2>&1 || true)"
AUTH="$(printf '%s\n' "$SIGN_INFO" | awk -F= '/^Authority=/{print $2; exit}')"
if [ -z "$AUTH" ] || [ "$AUTH" = "adhoc" ]; then
  echo "ERROR: release app 是 ad-hoc 簽名；請先建立/使用本機簽名憑證（見 docs/CODE_SIGNING.md），"
  echo "       否則使用者的 TCC 授權不會穩定。"
  exit 1
fi
echo "==> Signed by: $AUTH"
codesign --verify --deep --strict dist/WordLens.app
echo "==> Archs: $(lipo -archs dist/WordLens.app/Contents/MacOS/WordLens)"

if [[ "${WORDLENS_NOTARIZE:-0}" == "1" ]]; then
  if [[ "$AUTH" != Developer\ ID\ Application:* ]]; then
    echo "ERROR: WORDLENS_NOTARIZE=1 需要 Developer ID Application 簽名。"
    exit 1
  fi
  PROFILE="${NOTARY_PROFILE:?請設定 NOTARY_PROFILE（notarytool --keychain-profile 的名稱）}"
  TMPDIR_N="$(mktemp -d)"
  ditto -c -k --keepParent dist/WordLens.app "$TMPDIR_N/WordLens.zip"
  echo "==> Notarizing"
  xcrun notarytool submit "$TMPDIR_N/WordLens.zip" --keychain-profile "$PROFILE" --wait
  xcrun stapler staple dist/WordLens.app
  xcrun stapler validate dist/WordLens.app
  rm -rf "$TMPDIR_N"
fi

rm -rf "$RELEASE"
mkdir -p "$RELEASE"
ditto dist/WordLens.app "$RELEASE/WordLens.app"
cp README.md "$RELEASE/README.md"
cp LICENSE "$RELEASE/LICENSE"

rm -f "$ZIP" "$DMG"
(
  cd "$RELEASE"
  /usr/bin/zip -r -q "$ZIP" WordLens.app README.md LICENSE
)
# Standard drag-to-Applications DMG; no installer script, no admin password.
ln -s /Applications "$RELEASE/Applications"
hdiutil create -volname "WordLens" -srcfolder "$RELEASE" -ov -format UDZO "$DMG" >/dev/null
if [[ "${WORDLENS_NOTARIZE:-0}" == "1" ]]; then
  echo "==> Notarizing DMG"
  xcrun notarytool submit "$DMG" --keychain-profile "${NOTARY_PROFILE:?}" --wait
  xcrun stapler staple "$DMG"
  xcrun stapler validate "$DMG"
fi

echo "==> Built:"
shasum -a 256 "$ZIP" "$DMG"
ls -lh "$ZIP" "$DMG"
