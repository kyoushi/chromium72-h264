# chromium72-h264

Build **Chromium 72.0.3626.121 with H.264 and AAC** on a modern x86_64 Linux system, and switch between browser versions with a small launcher.

Chromium 72.0.3626.121 is the browser version reported by many Vizio SmartCast TVs (2017–2021 models), so this build is useful for testing web video players against that engine on a desktop.

## Why build it

- Google's **Chrome for Testing** builds only go back to version 113.
- Google's archived **Chromium snapshots** for version 72 exist, but they are built without proprietary codecs: no H.264, no AAC. That rules out testing MP4 or HLS (via hls.js) playback.
- Old **Google Chrome 72 installers** are no longer hosted by Google.

So this repo builds the official 72.0.3626.121 source with Chrome's codec configuration turned on.

## Requirements

- x86_64 Linux, **~40 GB** free disk, **8 GB+ RAM** (11 GB worked with 3 jobs)
- About **4–5 hours** of compiling on 4 cores

Build tools (package names are for Arch Linux; most are in the official repositories, `python2` and `openssl-1.1` are in the AUR):

| Tool | Why |
|---|---|
| `python2` (with SSL, built against `openssl-1.1`) | Chromium 72's build scripts are Python 2 |
| `jre8-openjdk-headless` | Closure Compiler for Mojo's JavaScript bindings |
| `ninja` (1.11 or newer), `gperf`, `bison`, `clang` | Build runner, code generators, and the compiler used to build GN |
| `libxml2-legacy` (`libxml2.so.2`) | Needed by the pinned 2019 linker |
| `curl`, `xz`, `patch` | Download, unpack and patch the source |

The browser itself is compiled with Chromium's **own pinned toolchain** (clang r346388) against its **Debian sysroot**, both downloaded and checksum-verified by Chromium's scripts. Your system compiler is only used to build GN.

## Build

```sh
./build.sh                 # everything goes into ./work
JOBS=2 ./build.sh          # if the compile or final link runs out of memory
WORK=/big/disk ./build.sh  # put the ~40 GB work directory elsewhere
```

`build.sh` is safe to rerun: completed steps are skipped and the compile resumes where it stopped. It:

1. Checks the prerequisites.
2. Downloads Google's official source archive (~690 MB) and verifies its SHA-256.
3. Applies the patches in `patches/`.
4. Fetches the pinned clang and Debian sysroot.
5. Builds GN from the archive's source.
6. Configures the build with `config/args.gn`.
7. Pre-generates all generated headers (see below).
8. Compiles `chrome`.

## Install and run

```sh
./package.sh                                          # -> dist/chromium-72-h264-linux-x64.tar.xz
tar xJf dist/chromium-72-h264-linux-x64.tar.xz && ./chrome72/install.sh
chrome-version 72 https://example.com
```

The package can be copied to other x86_64 Linux machines (glibc 2.16+ and the usual desktop libraries Chrome needs). `install.sh` installs for the current user only and warns about any missing system libraries.

To present as a Vizio TV:

```sh
chrome-version 72 --user-agent="Mozilla/5.0 (X11; Linux armv7l) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/72.0.3626.121 Safari/537.36 CrKey/1.0.999999 VIZIO SmartCast(Conjure/MTKC-4.6.447.5 FW/1.20.18.1-7 Model/V505-H9)"
```

### The `chrome-version` launcher

`scripts/chrome-version` runs any major version in its own install folder and profile under `~/.local/share/chrome-versions/<version>/`:

```sh
chrome-version 80          # first run downloads a Chromium snapshot for that version
chrome-version --list
chrome-version --remove 80
```

Versions it downloads itself are Google's Chromium snapshots, so they have **no H.264/AAC**. Use this repo's build for 72.

Versions below 96 run with `--no-sandbox`, because their sandbox predates syscalls that current glibc uses and hangs on modern systems. Use these builds for testing only, not for browsing.

## What had to be fixed for 2026-era tools

| Problem | Fix |
|---|---|
| gperf 3.2+ emits its own fallthrough attribute next to Chromium's `FALLTHROUGH;`, which clang rejects | `patches/0001-gperf-drop-duplicate-fallthrough.patch` |
| Newer bison makes the XPath parser `#include` a header name that Chromium's wrapper renames | `patches/0002-bison-fix-header-include.patch` |
| The source archive has no Node.js binary, which is needed to bundle internal WebUI pages | `optimize_webui = false` in `config/args.gn` (pages still work, unbundled) |
| Some Chromium 72 targets include generated headers without declaring the dependency, so the build fails depending on job order | `build.sh` generates every header `chrome` depends on before compiling |
| Pinned `lld` needs `libxml2.so.2`; Closure Compiler needs Java | Listed as prerequisites |

## Verified

The build from these steps reports `Chromium 72.0.3626.121`, and in it:

- `canPlayType` and `MediaSource.isTypeSupported` return true for H.264 (Baseline and High), AAC and MP3.
- A real H.264 High + AAC MP4 plays: frames and audio decode with no errors.
- Native HLS (`application/vnd.apple.mpegurl`) is **not** supported, same as real desktop Chrome 72. Use hls.js.

Note: these scripts collect the steps of a build that was done step by step. `build.sh` has been rerun against that finished build, and the patches tested against untouched source files, but a complete from-scratch run of `build.sh` has not been done yet.

## Limits for TV testing

This reproduces Chrome 72's JavaScript engine, media APIs and player behavior. It decodes video **in software**, while TVs decode on their MediaTek or Sigma chips. Hardware decode errors (`MEDIA_ERR_DECODE`, profile or level limits) still need a real TV.

## Licensing

Chromium is BSD-licensed; the patches here are derived from Chromium files. **H.264 and AAC are patent-licensed codecs.** Google's licenses cover Google Chrome, not builds you make yourself. This repo therefore publishes only scripts and patches, no browser binaries. Think twice before distributing a built package.
