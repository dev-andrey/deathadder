#!/bin/sh
# Builds DeathAdder.app (arm64, release, ad-hoc signed) in the repo root.
set -eu
cd "$(dirname "$0")/.."

swift build -c release --arch arm64
bin="$(swift build -c release --arch arm64 --show-bin-path)/DeathAdder"

app=DeathAdder.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Resources/Info.plist "$app/Contents/"
# Icon Composer bundle (edit in Icon Composer) -> Assets.car + fallback AppIcon.icns.
# macOS 26+ shows only .icon icons natively; anything else is drawn on a plate.
xcrun actool "$PWD/Resources/AppIcon.icon" --compile "$PWD/$app/Contents/Resources" --platform macosx \
  --minimum-deployment-target 14.0 --app-icon AppIcon --output-partial-info-plist "$(mktemp -d)/partial.plist" >/dev/null
cp "$bin" "$app/Contents/MacOS/"
codesign --force --sign - "$app"
echo "Built $app"
