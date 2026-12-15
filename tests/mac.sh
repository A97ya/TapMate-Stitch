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
"$exe" --smoke "$dir/profile"
test -s "$dir/profile/progress.json"
cp "$dir/profile/progress.json" "$dir/original"
"${install[@]}"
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
