#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")" && pwd)"
BUILD="$ROOT/.build"
APP="$ROOT/dist/PauseLens.app"
CACHE="$BUILD/module-cache"

# Universal binary by default; override with WORDLENS_ARCHS="arm64" for a quick native build.
ARCHS="${WORDLENS_ARCHS:-arm64 x86_64}"
if [[ -n "${WORDLENS_TARGET:-}" ]]; then
  ARCHS=""
fi

mkdir -p "$BUILD" "$CACHE" "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "==> Compiling (${WORDLENS_TARGET:-$ARCHS})"
BINARIES=()
if [[ -n "${WORDLENS_TARGET:-}" ]]; then
  OUT="$BUILD/PauseLens-single"
  swiftc -O -wmo \
    -target "$WORDLENS_TARGET" \
    -module-cache-path "$CACHE" \
    -framework AppKit \
    "$ROOT"/Sources/*.swift \
    -o "$OUT"
  BINARIES+=("$OUT")
else
  for ARCH in $ARCHS; do
    OUT="$BUILD/PauseLens-$ARCH"
    swiftc -O -wmo \
      -target "${ARCH}-apple-macosx14.0" \
      -module-cache-path "$CACHE" \
      -framework AppKit \
      "$ROOT"/Sources/*.swift \
      -o "$OUT"
    BINARIES+=("$OUT")
  done
fi

if [[ ${#BINARIES[@]} -gt 1 ]]; then
  lipo -create "${BINARIES[@]}" -output "$BUILD/PauseLens"
else
  cp "${BINARIES[0]}" "$BUILD/PauseLens"
fi

echo "==> Assembling bundle"
cp "$BUILD/PauseLens" "$APP/Contents/MacOS/PauseLens"
cp "$ROOT/Resources/Info.plist" "$APP/Contents/Info.plist"
cp "$ROOT/Resources/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
chmod +x "$APP/Contents/MacOS/PauseLens"

IDENTITY="${WORDLENS_CODESIGN_IDENTITY:-WordLens Local Signing}"
SIGN_ARGS=(--force --identifier com.local.wordlens)
if [[ "$IDENTITY" == Developer\ ID\ Application:* ]] || [[ "${WORDLENS_NOTARIZE:-0}" == "1" ]]; then
  # Developer ID/notarization requires hardened runtime + secure timestamp.
  SIGN_ARGS+=(--options runtime --timestamp)
fi
echo "==> Signing (identity: $IDENTITY, ad-hoc fallback)"
if codesign "${SIGN_ARGS[@]}" --sign "$IDENTITY" "$APP" 2>/dev/null; then
  SIGNED_WITH="$IDENTITY"
else
  echo "    warning: signing identity not found; falling back to ad-hoc"
  codesign --force --sign - --identifier com.local.wordlens "$APP"
  SIGNED_WITH="ad-hoc"
fi
codesign --verify --deep --strict "$APP"
echo "    signed with: $SIGNED_WITH"
echo "    archs: $(lipo -archs "$APP/Contents/MacOS/PauseLens")"

echo "==> Linting Info.plist"
plutil -lint "$APP/Contents/Info.plist"

echo "==> Built $APP"
