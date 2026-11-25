#!/bin/zsh
# Build MiniMode.app (universal: Apple Silicon + Intel) into build/, and a zip into dist/.
set -e
cd "$(dirname "$0")/.."
VERSION=$(sed -n 's/^VERSION=//p' cli/minimode)
A=build/MiniMode.app
rm -rf build dist && mkdir -p "$A/Contents/MacOS" "$A/Contents/Resources" dist
T=$(mktemp -d)
swiftc -O -target arm64-apple-macos13  -o "$T/arm64"  App/main.swift
swiftc -O -target x86_64-apple-macos13 -o "$T/x86_64" App/main.swift
lipo -create -output "$A/Contents/MacOS/MiniMode" "$T/arm64" "$T/x86_64"
rm -rf "$T"
cp cli/minimode "$A/Contents/Resources/minimode" && chmod +x "$A/Contents/Resources/minimode"
cp assets/AppIcon.icns "$A/Contents/Resources/AppIcon.icns"
cat > "$A/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>MiniMode</string>
  <key>CFBundleDisplayName</key><string>MiniMode</string>
  <key>CFBundleIdentifier</key><string>app.minimode.MiniMode</string>
  <key>CFBundleExecutable</key><string>MiniMode</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>$VERSION</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHumanReadableCopyright</key><string>MIT License</string>
</dict></plist>
PLIST
codesign --force --deep -s - "$A"
ditto -c -k --keepParent "$A" "dist/MiniMode-$VERSION.zip"
echo "Built $A and dist/MiniMode-$VERSION.zip"
