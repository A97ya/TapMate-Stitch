#!/bin/bash
set -euo pipefail
if [[ $(uname -s) != Darwin ]]; then echo 'Requires macOS 12 or later.' >&2; exit 1; fi
if [[ $(sw_vers -productVersion | cut -d. -f1) -lt 12 ]]; then echo 'macOS 12+ required.' >&2; exit 1; fi
target="$HOME/Applications"
archive=""
launch=1
while (($#)); do
    case "$1" in
        --archive) archive="$2"; shift 2 ;;
        --install-dir) target="$2"; shift 2 ;;
        --no-launch) launch=0; shift ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done
mkdir -p "$target"
work=$(mktemp -d "$target/.tapmate.XXXXXXXX")
dest="$target/TapMate.app"
backup=""
cleanup() {
    if [[ -n "$backup" && -d "$backup" && ! -e "$dest" ]]; then mv "$backup" "$dest"; fi
    rm -rf "$work"
}
trap cleanup EXIT
if [[ -z "$archive" ]]; then
    base='https://github.com/A97ya/TapMate-Stitch/releases/download/v1.1.1'
    archive="$work/TapMate-Stitch-macOS.zip"
    curl -fsSL --retry 2 "$base/TapMate-Stitch-macOS.zip" -o "$archive"
    curl -fsSL --retry 2 "$base/SHA256SUMS" -o "$work/SHA256SUMS"
    expected=$(awk '$2=="TapMate-Stitch-macOS.zip" {print $1}' "$work/SHA256SUMS")
    [[ -n "$expected" && "$(shasum -a 256 "$archive" | cut -d' ' -f1)" == "$expected" ]] || { echo 'SHA-256 mismatch.' >&2; exit 1; }
fi
ditto -x -k "$archive" "$work"
bundle="$work/TapMate.app"
identifier() { /usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' "$1/Contents/Info.plist"; }
[[ $(identifier "$bundle") == 'com.github.a97ya.tapmate-stitch' ]]
[[ $(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$bundle/Contents/Info.plist") == '1.1.1' ]]
codesign --verify --deep --strict "$bundle"
architectures=$(/usr/bin/file -b "$bundle/Contents/MacOS/TapMate")
[[ "$architectures" == *arm64* && "$architectures" == *x86_64* ]] || { echo 'Expected a universal app.' >&2; exit 1; }
if [[ -e "$dest" || -L "$dest" ]]; then
    if [[ -L "$dest" || $(identifier "$dest") != 'com.github.a97ya.tapmate-stitch' ]]; then
        echo "Refusing to replace a different application at $dest" >&2
        exit 1
    fi
    if diff -qr "$bundle" "$dest" >/dev/null; then
        echo "TapMate is already installed: $dest"
        if [[ $launch == 1 ]]; then open "$dest"; fi
        exit 0
    fi
    if pgrep -x TapMate >/dev/null; then echo 'Quit TapMate before upgrading.' >&2; exit 1; fi
    backup="$target/.TapMate-previous-$(uuidgen).app"
    mv "$dest" "$backup"
fi
mv "$bundle" "$dest"
echo "TapMate ready: $dest"
if [[ $launch == 1 ]]; then open "$dest"; fi
