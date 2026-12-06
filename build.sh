#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD="$ROOT/.build"
APP="$ROOT/dist/WordLens.app"
CACHE="$BUILD/module-cache"
ARCH="$(uname -m)"
TARGET="${WORDLENS_TARGET:-${ARCH}-apple-macosx14.0}"

mkdir -p "$BUILD" "$CACHE" "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Compiling"
swiftc -O -wmo \
  -target "$TARGET" \
  -module-cache-path "$CACHE" \
  -framework AppKit \
  "$ROOT"/Sources/*.swift \
  -o "$BUILD/WordLens"

echo "==> Assembling bundle"
cp "$BUILD/WordLens" "$APP/Contents/MacOS/WordLens"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
chmod +x "$APP/Contents/MacOS/WordLens"

IDENTITY="${WORDLENS_CODESIGN_IDENTITY:-WordLens Local Signing}"
echo "==> Signing (identity: $IDENTITY, ad-hoc fallback)"
if codesign --force --sign "$IDENTITY" --identifier com.local.wordlens "$APP" 2>/dev/null; then
  SIGNED_WITH="$IDENTITY"
else
  echo "    warning: signing identity not found; falling back to ad-hoc"
  codesign --force --sign - --identifier com.local.wordlens "$APP"
  SIGNED_WITH="ad-hoc"
fi
codesign --verify --deep --strict "$APP"
echo "    signed with: $SIGNED_WITH"

echo "==> Linting Info.plist"
plutil -lint "$APP/Contents/Info.plist"

echo "==> Built $APP"
