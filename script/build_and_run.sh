#!/bin/bash
set -eo pipefail
cd "$(dirname "$0")/.."
app=".build/Lumi Image Studio.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -O -parse-as-library -target arm64-apple-macos14.0 App/*.swift Stores/*.swift Services/*.swift Views/*.swift -o "$app/Contents/MacOS/LumiImageStudio"
cp Resources/Lumi.icns "$app/Contents/Resources/"
cat >"$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0"?><plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>LumiImageStudio</string>
<key>CFBundleIconFile</key><string>Lumi.icns</string>
<key>CFBundleIdentifier</key><string>io.github.zongkilok.lumi</string>
<key>CFBundleName</key><string>Lumi Image Studio</string>
<key>CFBundleShortVersionString</key><string>1.1.0</string>
<key>CFBundleVersion</key><string>2</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
</dict></plist>
PLIST
codesign --force --sign - "$app"
case "$1" in
--build) exit 0;;
--debug) lldb "$app/Contents/MacOS/LumiImageStudio";;
--logs|--telemetry) open "$app"; log stream --predicate 'process == "LumiImageStudio"';;
--verify) open "$app"; sleep 2; pgrep -x LumiImageStudio;;
*) open "$app";;
esac
