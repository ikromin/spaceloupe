#!/bin/bash
# Builds "dist/Spaceloupe.app" for Apple silicon and Intel Macs, and with --dmg also a disk image to share.
set -euo pipefail
cd "$(dirname "$0")/.."

version="$(cat VERSION)"
identity="Disk Usage Signing"
keychain="$HOME/Library/Keychains/disk-usage-signing.keychain-db"
app="dist/Spaceloupe.app"

binaries=()
for arch in arm64 x86_64; do
  options=(-c release --product Spaceloupe --triple "$arch-apple-macosx13.0" --scratch-path ".build/$arch")
  swift build "${options[@]}"
  binaries+=("$(swift build "${options[@]}" --show-bin-path)/Spaceloupe")
done

mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
rm -f "$app/Contents/MacOS/Spaceloupe"  # a fresh file, so a running copy is not changed underneath itself
lipo -create "${binaries[@]}" -output "$app/Contents/MacOS/Spaceloupe"
strip -S -x "$app/Contents/MacOS/Spaceloupe"  # debug symbols hold the path of this folder, and so your user name
iconutil -c icns Resources/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Resources/Header.png Resources/Logo.png "$app/Contents/Resources/"
cat > "$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>Spaceloupe</string>
  <key>CFBundleDisplayName</key><string>Spaceloupe</string>
  <key>CFBundleIdentifier</key><string>io.github.ikromin.spaceloupe</string>
  <key>CFBundleExecutable</key><string>Spaceloupe</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$version</string>
  <key>CFBundleVersion</key><string>$version</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST

if [ -f "$keychain" ]; then
  security unlock-keychain -p "$(cat "$HOME/.config/disk-usage-signing/keychain-password")" "$keychain"
  codesign --force --sign "$identity" --keychain "$keychain" "$app"
else
  echo "No signing certificate (see Scripts/make-signing-certificate.sh), so this build is signed for local use only."
  codesign --force --sign - "$app"
fi
codesign --verify --strict "$app"
echo "Built $PWD/$app"

if [ "${1:-}" = "--dmg" ]; then
  image="dist/Spaceloupe-$version.dmg"
  staging="$(mktemp -d)"
  chmod 755 "$staging"  # mktemp makes it private, and the disk image keeps that
  trap 'rm -rf "$staging"' EXIT
  cp -R "$app" "$staging/"
  ln -s /Applications "$staging/Applications"
  hdiutil create -quiet -ov -volname "Spaceloupe" -srcfolder "$staging" -fs HFS+ -format UDZO "$image"
  echo "Built $PWD/$image"
  shasum -a 256 "$image"
fi
