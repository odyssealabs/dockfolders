#!/bin/zsh
# Compile l'app puis crée build/DockFolders.dmg, avec le raccourci vers Applications.
set -euo pipefail
cd "${0:A:h}"

./build.sh

dmg="build/DockFolders.dmg"
content=$(mktemp -d)
trap 'rm -rf "$content"' EXIT

ditto build/DockFolders.app "$content/DockFolders.app"
ln -s /Applications "$content/Applications"

hdiutil create -quiet -ov -volname DockFolders -srcfolder "$content" -format ULFO "$dmg"
hdiutil verify -quiet "$dmg"
echo "OK : $PWD/$dmg"
