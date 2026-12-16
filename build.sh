#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product SceneStudio
bin_dir="$(swift build -c release --show-bin-path)"
app="dist/SceneStudio.app"

plutil -lint Info.plist
mkdir -p "$app/Contents/MacOS"
cp Info.plist "$app/Contents/Info.plist"
install -m 755 "$bin_dir/SceneStudio" "$app/Contents/MacOS/SceneStudio"
codesign --force --sign - "$app"
codesign --verify --strict --verbose "$app"
echo "已生成 $app"
