#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ${1:-} != --existing ]]; then bash macos/build.sh; fi
echo "Testing on $(uname -m)"
dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
dest="$dir/Applications 测试"
archive="$PWD/dist/TapMate-Stitch-macOS.zip"
install=(bash scripts/install-macos.sh --archive "$archive" --install-dir "$dest" --no-launch)
"${install[@]}"
exe="$dest/TapMate.app/Contents/MacOS/TapMate"
"$exe" --check "$dir/frames"
cp "$dir/frames/preview.png" "$PWD/dist/TapMate-Stitch-preview.png"
"$exe" --smoke "$dir/profile"
test -s "$dir/profile/progress.json"
cp "$dir/profile/progress.json" "$dir/original"
"${install[@]}"
if compgen -G "$dest/.TapMate-previous-*.app" >/dev/null; then echo 'Unnecessary backup.' >&2; exit 1; fi
touch "$dest/TapMate.app/old-build"
"${install[@]}"
test ! -e "$dest/TapMate.app/old-build"
test -e "$dest"/.TapMate-previous-*.app/old-build
cmp "$dir/original" "$dir/profile/progress.json"
test -x "$exe"
shasum -a 256 "$archive"
mkdir -p "$dir/conflict/TapMate.app"
touch "$dir/conflict/TapMate.app/sentinel"
if bash scripts/install-macos.sh --archive "$archive" --install-dir "$dir/conflict" --no-launch 2>/dev/null; then
    echo 'Conflicting app was overwritten.' >&2
    exit 1
fi
test -f "$dir/conflict/TapMate.app/sentinel"
echo 'PASS macOS install, launch, profile, upgrade and conflict handling'
