#!/usr/bin/env bash
# Installs Chromium 72.0.3626.121 (with H.264/AAC) for the current user.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
DEST="${CHROME_VERSIONS_DIR:-$HOME/.local/share/chrome-versions}"
mkdir -p "$DEST/72" "$HOME/.local/bin"
rm -rf "$DEST/72/chrome-linux"
cp -a "$HERE/72/chrome-linux" "$HERE/72/VERSION" "$DEST/72/"
install -m755 "$HERE/chrome-version" "$HOME/.local/bin/chrome-version"
echo "Installed: $(cat "$DEST/72/VERSION")"
missing=$(ldd "$DEST/72/chrome-linux/chrome" | grep 'not found' || true)
if [ -n "$missing" ]; then
  echo "WARNING: missing system libraries (install them with your package manager):"
  echo "$missing"
fi
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) echo "Note: add ~/.local/bin to your PATH";; esac
echo "Run: chrome-version 72"
