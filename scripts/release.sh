#!/usr/bin/env bash
# Publishes the version in config.json:
#   1. checks: clean git tree on main, repository set, release not there yet, gh logged in
#   2. scripts/package.sh: build, sign, notarise (when set up), DMG, appcast.xml
#   3. GitHub release v<version> with the DMG and the CHANGELOG section as notes
#   4. commits and pushes appcast.xml, so installed apps see the update
# The DMG must be online before the appcast points to it, hence this order.
set -euo pipefail
cd "$(dirname "$0")/.."

source scripts/lib.sh
APP_NAME=$(cfg appName)
EXE=$(cfg executableName)
VERSION=$(cfg version)
REPO=$(cfg repository)
TAG="v$VERSION"

fail() { echo "$1" >&2; exit 1; }
[[ "$REPO" == */* && "$REPO" != "OWNER/REPO" ]] || fail "repository in config.json is not set."
command -v gh >/dev/null || fail "The GitHub CLI (gh) is not installed."
gh auth status >/dev/null 2>&1 || fail "gh is not logged in: run 'gh auth login'."
[[ "$(git branch --show-current)" == main ]] || fail "Release from main."
[[ -z "$(git status --porcelain)" ]] || fail "Commit your changes first (including the version and CHANGELOG)."
! gh release view "$TAG" --repo "$REPO" >/dev/null 2>&1 || fail "$TAG already exists on $REPO."

scripts/package.sh
DMG="build/$EXE-$VERSION.dmg"
NOTES=$(awk -v v="## $VERSION" '$0 == v {on=1; next} /^## / {on=0} on' CHANGELOG.md)

read -r -p "Publish $APP_NAME $VERSION to github.com/$REPO? [y/N] " answer
[[ "$answer" == [yY] ]] || fail "Stopped; nothing published. The DMG and appcast.xml are in place for a later run."

git push origin main
gh release create "$TAG" "$DMG" --repo "$REPO" --target main --title "$APP_NAME $VERSION" --notes "$NOTES"
git add appcast.xml
git commit -m "Appcast for $VERSION"
git push origin main
echo "Released $APP_NAME $VERSION: https://github.com/$REPO/releases/tag/$TAG"
