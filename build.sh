#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
APP="${1:-dist/ARC-Explorer.app}"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" .build
# Preserve the established icon. Bundle pinned editor runtimes when missing.
if [ ! -f Resources/CodeRuntime/node ]; then ./scripts/bundle-code.sh; fi
ditto Resources/Code "$APP/Contents/Resources/Code"
ditto Resources/CodeRuntime "$APP/Contents/Resources/CodeRuntime"
swift build --build-system native -c release --product ARC-Explorer
BIN_DIR=$(swift build --build-system native -c release --show-bin-path)
cp "$BIN_DIR/ARC-Explorer" "$APP/Contents/MacOS/ARC-Explorer"
for bundle in "$BIN_DIR"/*.bundle; do
 if [ -d "$bundle" ]; then ditto "$bundle" "$APP/Contents/Resources/$(basename "$bundle")"; fi
done
cp Vendor/SwiftTerm/LICENSE "$APP/Contents/Resources/SwiftTerm-LICENSE.txt"
swiftc -swift-version 5 -O -target arm64-apple-macosx15.0 -module-cache-path .build/module-cache Sources/Askpass.swift -o "$APP/Contents/Resources/ARCAskpass"
cp Resources/remote_agent.py "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ARC-Explorer</string>
<key>CFBundleIdentifier</key><string>edu.vt.arc-explorer</string>
<key>CFBundleName</key><string>ARC-Explorer</string>
<key>CFBundleDisplayName</key><string>ARC-Explorer</string>
<key>CFBundleShortVersionString</key><string>0.2.0</string>
<key>CFBundleVersion</key><string>5</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSMinimumSystemVersion</key><string>15.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSPrincipalClass</key><string>NSApplication</string>
<key>NSAppTransportSecurity</key><dict><key>NSAllowsLocalNetworking</key><true/></dict>
<key>NSHumanReadableCopyright</key><string>William Taggart · ARC-Explorer</string>
</dict></plist>
PLIST
if [ -f Resources/ARCExplorer.icns ]; then cp Resources/ARCExplorer.icns "$APP/Contents/Resources/"; /usr/libexec/PlistBuddy -c 'Add :CFBundleIconFile string ARCExplorer' "$APP/Contents/Info.plist"; fi
codesign --force --sign - "$APP/Contents/Resources/ARCAskpass"
codesign --force --sign - "$APP/Contents/Resources/CodeRuntime/node"
codesign --force --sign - "$APP/Contents/Resources/CodeRuntime/opencode"
codesign --force --sign - "$APP"
codesign --verify --deep --strict "$APP"
echo "Built $APP"
