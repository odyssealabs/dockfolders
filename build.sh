#!/bin/zsh
# Compile l'app de gestion : build/DockFolders.app
set -euo pipefail
cd "${0:A:h}"

# À augmenter quand le comportement des dossiers change :
# ceux du Dock seront alors signalés comme à mettre à jour.
version=1

app="build/DockFolders.app"
rm -rf "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"

xcrun --sdk macosx swiftc -O -swift-version 6 -parse-as-library \
  -target "$(uname -m)-apple-macos26.0" \
  Sources/**/*.swift -o "$app/Contents/MacOS/DockFolders"

cp Ressources/AppIcon.icns "$app/Contents/Resources/"

plist="$app/Contents/Info.plist"
plutil -create xml1 "$plist"
plutil -insert CFBundleIdentifier -string local.dockfolders.manager "$plist"
plutil -insert CFBundleName -string DockFolders "$plist"
plutil -insert CFBundleExecutable -string DockFolders "$plist"
plutil -insert CFBundleIconFile -string AppIcon "$plist"
plutil -insert CFBundlePackageType -string APPL "$plist"
plutil -insert CFBundleShortVersionString -string "$version" "$plist"
plutil -insert CFBundleVersion -string "$version" "$plist"
plutil -insert LSMinimumSystemVersion -string 26.0 "$plist"
plutil -insert NSHighResolutionCapable -bool true "$plist"
# Sans cela, macOS donne les noms d'apps en anglais (« Calendar » au lieu de « Calendrier »).
plutil -insert CFBundleDevelopmentRegion -string fr "$plist"
plutil -insert CFBundleAllowMixedLocalizations -bool true "$plist"

codesign --force --sign - "$app"
echo "OK : $PWD/$app"
