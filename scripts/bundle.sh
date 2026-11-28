#!/bin/sh
# Builds DeathAdder.app (arm64, release, ad-hoc signed) in the repo root.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --arch arm64
bin="$(swift build -c release --arch arm64 --show-bin-path)/DeathAdder"

app=DeathAdder.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp Resources/Info.plist "$app/Contents/"
cp "$bin" "$app/Contents/MacOS/"
codesign --force --sign - "$app"
echo "Built $app"
