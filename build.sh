#!/bin/zsh
# Builds Clack.app into ./build. Usage: ./build.sh [--install]
set -e
VERSION=${VERSION:-1.1.0}
BUNDLE_ID=${BUNDLE_ID:-io.github.alif-hassan.clack}
# Signing identity: "-" (ad-hoc) unless SIGN_ID is set to a Developer ID, e.g.
#   SIGN_ID="Developer ID Application: Your Name (TEAMID)" ./build.sh
SIGN_ID=${SIGN_ID:--}
cd "$(dirname "$0")"
APP=build/Clack.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

# Universal binary: Apple Silicon + Intel
for ARCH in arm64 x86_64; do
  xcrun swiftc -O -swift-version 5 -target "$ARCH-apple-macos14.0" \
    -framework AppKit -framework AVFoundation -framework SwiftUI -framework CoreAudio -framework ServiceManagement \
    Sources/*.swift -o "build/Clack-$ARCH"
done
lipo -create build/Clack-arm64 build/Clack-x86_64 -output "$APP/Contents/MacOS/Clack"
rm build/Clack-arm64 build/Clack-x86_64

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Clack</string>
  <key>CFBundleDisplayName</key><string>Clack</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleExecutable</key><string>Clack</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>CFBundleIconFile</key><string>Clack</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
  <key>LSMultipleInstancesProhibited</key><true/>
</dict>
</plist>
PLIST

cp Resources/Clack.icns "$APP/Contents/Resources/Clack.icns"
if [[ "$SIGN_ID" == "-" ]]; then
  codesign --force --deep --sign - "$APP"
else
  codesign --force --deep --options runtime --timestamp --sign "$SIGN_ID" "$APP"
fi
echo "Built $APP"

if [[ "$1" == "--install" ]]; then
  pkill -x Clack 2>/dev/null || true
  rm -rf /Applications/Clack.app
  cp -R "$APP" /Applications/
  echo "Installed to /Applications/Clack.app"
fi
