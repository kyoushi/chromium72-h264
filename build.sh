#!/usr/bin/env bash
# Build Chromium 72.0.3626.121 with H.264/AAC (proprietary codecs) on a modern
# x86_64 Linux system.
#
#   ./build.sh                 build everything into ./work
#   WORK=/path ./build.sh      use another work directory (needs ~40 GB free)
#   JOBS=2 ./build.sh          fewer parallel compile jobs (use if RAM is short)
#
# Safe to rerun: every step is skipped when already done, and the compile
# resumes where it stopped.
set -euo pipefail

VERSION=72.0.3626.121
# SHA-256 of Google's official source archive, from
# https://commondatastorage.googleapis.com/chromium-browser-official/chromium-$VERSION.tar.xz.hashes
TARBALL_SHA256=4c1e554ab606eab328e77f5a92d8244b26a10ffd15d7986d30eab95f37adbc1f

REPO="$(cd "$(dirname "$0")" && pwd)"
WORK="${WORK:-$REPO/work}"
JOBS="${JOBS:-3}"
SRC="$WORK/chromium-$VERSION"
OUT="$SRC/out/Release"
TARBALL="$WORK/chromium-$VERSION.tar.xz"
URL="https://commondatastorage.googleapis.com/chromium-browser-official/chromium-$VERSION.tar.xz"

step() { printf '\n==> %s\n' "$*"; }
die()  { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# ---------------------------------------------------------------------------
step "Checking prerequisites"
missing=()
for tool in python2 java ninja gperf bison clang clang++ curl xz patch sha256sum; do
  command -v "$tool" >/dev/null || missing+=("$tool")
done
# The pinned 2019 linker (lld) needs the old libxml2 ABI.
[[ "$(ldconfig -p)" == *"libxml2.so.2 "* ]] || missing+=("libxml2.so.2 (Arch: libxml2-legacy)")
python2 -c 'import ssl' 2>/dev/null || missing+=("python2 with ssl support")
if ((${#missing[@]})); then
  printf 'Missing: %s\n' "${missing[@]}" >&2
  die "install the prerequisites listed in README.md first"
fi
[[ "$(ninja -t list 2>/dev/null)" == *inputs* ]] || die "ninja >= 1.11 is required (needs '-t inputs')"

# The 2019 build scripts call `python` and expect Python 2.
mkdir -p "$WORK/bin"
ln -sf "$(command -v python2)" "$WORK/bin/python"
export PATH="$WORK/bin:$PATH"

# ---------------------------------------------------------------------------
step "Source archive"
mkdir -p "$WORK"
if [[ ! -d "$SRC" ]]; then
  if [[ ! -f "$TARBALL" ]] || ! echo "$TARBALL_SHA256  $TARBALL" | sha256sum -c --status; then
    echo "Downloading $URL (~690 MB)"
    curl -fL --retry 3 -C - -o "$TARBALL" "$URL"
  fi
  echo "$TARBALL_SHA256  $TARBALL" | sha256sum -c - || die "checksum mismatch: delete $TARBALL and retry"
  echo "Unpacking (~5 GB)"
  tar -xJf "$TARBALL" -C "$WORK"
else
  echo "Already unpacked: $SRC"
fi
cd "$SRC"

# ---------------------------------------------------------------------------
step "Applying patches for modern build tools"
for p in "$REPO"/patches/*.patch; do
  if patch -p1 -R --dry-run -s -f < "$p" >/dev/null 2>&1; then
    echo "already applied: $(basename "$p")"
  else
    patch -p1 -N < "$p"
  fi
done

# ---------------------------------------------------------------------------
step "Pinned toolchain (clang r346388 and Debian sysroot, checksum-verified by Chromium's scripts)"
python tools/clang/scripts/update.py
python build/linux/sysroot_scripts/install-sysroot.py --arch=amd64

# ---------------------------------------------------------------------------
step "GN (built from the archive's source with the system compiler)"
if [[ ! -x out/gn-bin/gn ]]; then
  mkdir -p out/gn-bin
  CC=clang CXX=clang++ AR=ar python tools/gn/bootstrap/bootstrap.py \
    --skip-generate-buildfiles -o out/gn-bin/gn
fi
out/gn-bin/gn --version

# ---------------------------------------------------------------------------
step "Configuring the build"
mkdir -p "$OUT"
cp "$REPO/config/args.gn" "$OUT/args.gn"
out/gn-bin/gn gen out/Release
for arg in proprietary_codecs ffmpeg_branding optimize_webui; do
  out/gn-bin/gn args out/Release --list="$arg" --short
done

# ---------------------------------------------------------------------------
step "Pre-generating headers"
# Chromium 72 has targets that include generated headers without declaring a
# dependency on them, so a build can fail depending on job order. Generating
# every header the chrome binary depends on first avoids that.
ninja -C out/Release -t inputs chrome \
  | grep -E '^gen/.*\.(h|hh|hpp|inc)$' | sort -u \
  | xargs -r ninja -C out/Release -j "$JOBS"

# ---------------------------------------------------------------------------
step "Compiling chrome with $JOBS jobs (several hours)"
nice -n 10 ninja -C out/Release -j "$JOBS" chrome

step "Done"
"$OUT/chrome" --version
echo "Binary: $OUT/chrome"
echo "Package it with: ./package.sh"
