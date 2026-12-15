#!/bin/bash
# N01 regression guard: the installer must remain the standard DMG drag-to-Applications flow.
# It must never reintroduce install.command, an admin-password prompt, or quarantine xattr.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
fail=0

fail_msg() {
  echo "N01 FAIL: $*" >&2
  fail=1
}

# 1) No installer scripts at the repository root.
for f in install.command install.sh; do
  if [ -e "$f" ]; then
    fail_msg "found forbidden installer file: $f"
  fi
done

# 2) No dangerous installer patterns in current scripts, docs, or CI config.
#    CHANGELOG is historical and intentionally excluded.
TARGETS=(build.sh package.sh README.md README.en.md SECURITY.md .github/workflows docs)
PATTERN='install\.command|with administrator privileges|xattr -[a-zA-Z]*[dr]|com\.apple\.quarantine'
if grep -RInE --exclude='CHANGELOG.md' "$PATTERN" "${TARGETS[@]}" 2>/dev/null; then
  fail_msg "found installer/admin/quarantine pattern in current source or docs"
fi

# 3) The release packaging must produce a drag-install DMG with an Applications symlink.
if ! grep -q 'ln -s /Applications' package.sh; then
  fail_msg "package.sh no longer creates the Applications symlink in the DMG"
fi
if grep -q 'install.command' package.sh; then
  fail_msg "package.sh still references install.command"
fi

# 4) The user-facing install instructions must describe the drag-install flow.
if ! grep -q 'Applications' README.md; then
  fail_msg "README install instructions no longer mention Applications"
fi

# 5) If a local release folder exists, it must be drag-install only.
if [ -d release ]; then
  if find release -maxdepth 2 -name 'install.command' -print -quit | grep -q .; then
    fail_msg "release/ contains install.command"
  fi
  if [ ! -L release/Applications ]; then
    fail_msg "release/Applications symlink is missing"
  fi
fi

if [ "$fail" -ne 0 ]; then
  exit 1
fi

echo "N01 OK: no installer script/admin helper; DMG Applications symlink and drag-install docs present."
