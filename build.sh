#!/bin/bash
# Builds Jarvis.app, signs it and installs it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product Jarvis
app=build/Jarvis.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Jarvis" "$app/Contents/MacOS/Jarvis"
cp Info.plist "$app/Contents/Info.plist"
mkdir -p "$app/Contents/Resources"
cp icon/AppIcon.icns "$app/Contents/Resources/"

# A stable identity keeps macOS permissions across rebuilds.
identity=$(security find-identity -v -p codesigning | awk '/^ *1\)/ {print $2}')
codesign --force --sign "${identity:--}" "$app"

mkdir -p ~/Applications
rm -rf ~/Applications/Jarvis.app
cp -R "$app" ~/Applications/Jarvis.app
echo "Installed ~/Applications/Jarvis.app"
