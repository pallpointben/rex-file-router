#!/bin/bash
# Builds RexFileRouter.app into ~/Applications and registers the rexopen: URL scheme.
set -euo pipefail
cd "$(dirname "$0")"

app="$HOME/Applications/RexFileRouter.app"
lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp Info.plist "$app/Contents/Info.plist"
install -m 755 picker.sh "$app/Contents/Resources/picker.sh"
swiftc -O Sources/main.swift -o "$app/Contents/MacOS/RexFileRouter"
codesign --force -s - "$app"
"$lsregister" -f "$app"

echo "Installed $app"
