#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
app=dist/GlintIsland.app
codesign --verify --deep --strict "$app"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
ditto "$app" "$stage/GlintIsland.app"
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname 'Glint Island' -fs HFS+ -srcfolder "$stage" -format UDZO dist/GlintIsland.dmg
cd dist
hdiutil verify -quiet GlintIsland.dmg
shasum -a 256 GlintIsland.dmg | tee SHA256SUMS
