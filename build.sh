#!/bin/bash
# Builds and signs Notchcoon.app
set -euo pipefail
cd "$(dirname "$0")"
swift build -c release
bin="$(swift build -c release --show-bin-path)/Notchcoon"
mkdir -p Notchcoon.app/Contents/MacOS Notchcoon.app/Contents/Resources
cp Info.plist Notchcoon.app/Contents/Info.plist
cp Assets/AppIcon.icns Notchcoon.app/Contents/Resources/AppIcon.icns
cp "$bin" Notchcoon.app/Contents/MacOS/Notchcoon
if security find-certificate -c "Notchcoon Local Signing" > /dev/null 2>&1; then
    # Only this certificate can sign as Notchcoon, and the hardened runtime keeps other code from being loaded into it,
    # so no other program can use its permissions.
    codesign --force --options runtime --entitlements Notchcoon.entitlements --sign "Notchcoon Local Signing" Notchcoon.app
else
    if security find-certificate -c "Notchy Local Signing" > /dev/null 2>&1; then
        echo "Your certificate has the old name, so it is not used. Run \`make certificate\` again to sign with your own." >&2
    fi
    # shortcut: ad-hoc signature with a fixed identifier so permissions can survive rebuilds; any local program signed
    # with that identifier could use Notchcoon's permissions, run `make certificate` to close that gap
    codesign --force --sign - -r='designated => identifier "dev.notchcoon.app"' Notchcoon.app
fi
echo "Done: Notchcoon.app"
