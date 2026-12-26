#!/bin/bash
# Builds and signs Notchy.app
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
bin="$(swift build -c release --show-bin-path)/Notchy"
mkdir -p Notchy.app/Contents/MacOS Notchy.app/Contents/Resources
cp Info.plist Notchy.app/Contents/Info.plist
cp Assets/AppIcon.icns Notchy.app/Contents/Resources/AppIcon.icns
cp "$bin" Notchy.app/Contents/MacOS/Notchy
# shortcut: ad-hoc signature with a fixed identifier so permissions can survive rebuilds; any local program signed
# with that identifier could use Notchy's permissions, so use a Developer ID to distribute or to close that gap
codesign --force --sign - -r='designated => identifier "dev.notchy.app"' Notchy.app
echo "Done: Notchy.app"
