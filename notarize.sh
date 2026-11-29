#!/bin/zsh
# Notarizes and staples the DMG so it opens without Gatekeeper warnings.
# Needs an Apple Developer account and a Developer ID Application certificate.
#
# One-time setup (stores an app-specific password in your keychain):
#   xcrun notarytool store-credentials clack-notary --apple-id YOU@EXAMPLE.COM --team-id TEAMID
#
# Release:
#   SIGN_ID="Developer ID Application: Your Name (TEAMID)" ./build.sh
#   SIGN_ID="Developer ID Application: Your Name (TEAMID)" ./make_dmg.sh
#   ./notarize.sh
set -e
cd "$(dirname "$0")"
DMG=$(ls -t build/Clack-*.dmg | head -1)
xcrun notarytool submit "$DMG" --keychain-profile clack-notary --wait
xcrun stapler staple "$DMG"
echo "Notarized $DMG"
