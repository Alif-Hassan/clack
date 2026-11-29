#!/bin/zsh
# Packages build/Clack.app into build/Clack-<version>.dmg with a drag-to-Applications layout.
# Usage: ./make_dmg.sh   (run ./build.sh first)
set -e
cd "$(dirname "$0")"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" build/Clack.app/Contents/Info.plist)
DMG="build/Clack-$VERSION.dmg"
STAGE=$(mktemp -d)
cp -R build/Clack.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -volname "Clack" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"
if [[ -n "$SIGN_ID" && "$SIGN_ID" != "-" ]]; then codesign --sign "$SIGN_ID" --timestamp "$DMG"; fi
echo "Built $DMG"
