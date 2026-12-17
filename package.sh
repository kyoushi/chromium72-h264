#!/usr/bin/env bash
# Package the built browser into a portable tarball with an installer.
#   ./package.sh            -> dist/chromium-72-h264-linux-x64.tar.xz
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$REPO/work}"
OUT="$WORK/chromium-72.0.3626.121/out/Release"
[[ -x "$OUT/chrome" ]] || { echo "No build found at $OUT; run ./build.sh first" >&2; exit 1; }

STAGE="$(mktemp -d)"; trap 'rm -rf "$STAGE"' EXIT
P="$STAGE/chrome72"
mkdir -p "$P/72/chrome-linux"
cd "$OUT"
cp -a chrome *.pak icudtl.dat natives_blob.bin snapshot_blob.bin v8_context_snapshot.bin \
      libEGL.so libGLESv2.so locales swiftshader "$P/72/chrome-linux/"
strip "$P/72/chrome-linux/chrome"
echo "Chromium 72.0.3626.121 (built from source with H.264/AAC)" > "$P/72/VERSION"
install -m755 "$REPO/scripts/chrome-version" "$REPO/scripts/install.sh" "$P/"

mkdir -p "$REPO/dist"
tar -C "$STAGE" -cf - chrome72 | xz -T0 -6 > "$REPO/dist/chromium-72-h264-linux-x64.tar.xz"
cd "$REPO/dist" && sha256sum chromium-72-h264-linux-x64.tar.xz | tee chromium-72-h264-linux-x64.tar.xz.sha256
