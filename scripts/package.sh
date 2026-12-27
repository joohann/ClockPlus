#!/usr/bin/env bash
# Builds a shareable DMG: build/<executableName>-<version>.dmg (with a link to /Applications),
# then writes and signs appcast.xml for Sparkle.
# Notarises only when config.json has a Developer ID and a notaryProfile.
set -euo pipefail
cd "$(dirname "$0")/.."

source scripts/lib.sh
APP_NAME=$(cfg appName)
EXE=$(cfg executableName)
VERSION=$(cfg version)
IDENTITY=$(cfg signing.identity)
PROFILE=$(cfg signing.notaryProfile)
ACCOUNT=$(cfg update.keyAccount)

[[ -n "$(cfg update.publicKey)" ]] || { echo "update.publicKey is missing in config.json; no release without a key." >&2; exit 1; }
[[ -n "$ACCOUNT" ]] || { echo "update.keyAccount is missing in config.json (the Keychain account of the EdDSA key)." >&2; exit 1; }
NOTES=$(awk -v v="## $VERSION" '$0 == v {on=1; next} /^## / {on=0} on' CHANGELOG.md)
[[ -n "$NOTES" ]] || { echo "CHANGELOG.md has no section '## $VERSION'." >&2; exit 1; }

scripts/build.sh
APP="build/$APP_NAME.app"
DMG="build/$EXE-$VERSION.dmg"
STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT

cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$DMG"
hdiutil create -quiet -volname "$APP_NAME" -srcfolder "$STAGE" -fs HFS+ -format UDZO "$DMG"

if [[ "$IDENTITY" == "Developer ID"* ]]; then
  codesign --force --timestamp --sign "$IDENTITY" "$DMG"
  if [[ -n "$PROFILE" ]]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
fi

echo "Package: $DMG ($(du -h "$DMG" | cut -f1))"

# Appcast for Sparkle: the DMG is signed with the EdDSA key in the Keychain, then the feed itself.
SPARKLE=$(sparkle_dir)
ENCLOSURE=$("$SPARKLE/bin/sign_update" --account "$ACCOUNT" "$DMG")
cat > appcast.xml <<XML
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>$APP_NAME</title>
    <sparkle:bundleIdentifier>$(cfg bundleId)</sparkle:bundleIdentifier>
    <item>
      <title>$APP_NAME $VERSION</title>
      <pubDate>$(LC_ALL=C date -u "+%a, %d %b %Y %H:%M:%S +0000")</pubDate>
      <sparkle:version>$VERSION</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$(cfg minimumMacOS)</sparkle:minimumSystemVersion>
      <sparkle:fullReleaseNotesLink>$(expand "$(cfg update.releaseNotesUrl)" "$VERSION")</sparkle:fullReleaseNotesLink>
      <description sparkle:format="markdown"><![CDATA[$NOTES
]]></description>
      <enclosure url="$(expand "$(cfg update.downloadUrl)" "$VERSION")" type="application/octet-stream" $ENCLOSURE/>
    </item>
  </channel>
</rss>
XML
"$SPARKLE/bin/sign_update" --account "$ACCOUNT" appcast.xml
echo "Appcast: appcast.xml"
[[ "$IDENTITY" != "Developer ID"* ]] && echo "Note: not notarised. Recipients must allow the app once."
exit 0
