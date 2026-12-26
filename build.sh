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
if security find-certificate -c "Notchy Local Signing" > /dev/null 2>&1; then
    # Only this certificate can sign as Notchy, and the hardened runtime keeps other code from being loaded into it,
    # so no other program can use its permissions.
    codesign --force --options runtime --entitlements Notchy.entitlements --sign "Notchy Local Signing" Notchy.app
else
    # shortcut: ad-hoc signature with a fixed identifier so permissions can survive rebuilds; any local program signed
    # with that identifier could use Notchy's permissions, run `make certificate` to close that gap
    codesign --force --sign - -r='designated => identifier "dev.notchy.app"' Notchy.app
fi
echo "Done: Notchy.app"
