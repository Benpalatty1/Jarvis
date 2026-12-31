#!/bin/bash
# Makes dist/Jarvis.zip, a copy to give to other people. Doesn't touch the installed Jarvis.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release --product Jarvis
rm -rf dist
folder=dist/Jarvis
app="$folder/Jarvis.app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/Jarvis" "$app/Contents/MacOS/Jarvis"
cp Info.plist "$app/Contents/Info.plist"
mkdir -p "$app/Contents/Resources"
cp icon/AppIcon.icns "$app/Contents/Resources/"
cp "READ ME FIRST.txt" "$folder/"

# Debug details hold this Mac's folder names, and the usual signature holds an email address.
strip -S -x "$app/Contents/MacOS/Jarvis"
codesign --force --sign - "$app"
if { strings - "$app/Contents/MacOS/Jarvis"; codesign -dvv "$app" 2>&1 | grep -v "^Executable="; cat "$folder/READ ME FIRST.txt"; } | grep -iE "/Users/|$(id -un)|Authority="; then
    echo "Personal details are still inside, so no zip was made." >&2
    exit 1
fi
ditto -c -k --norsrc --keepParent "$folder" dist/Jarvis.zip
echo "Made dist/Jarvis.zip"
