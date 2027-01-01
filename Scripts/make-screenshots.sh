#!/bin/bash
# Makes the pictures in Docs/ from the real interface with made-up data, so they show nothing from this Mac.
set -euo pipefail
cd "$(dirname "$0")/.."

copy=".build/screenshots"
rm -rf "$copy/Sources"
mkdir -p "$copy" Docs
cp -R Package.swift Sources Tests "$copy/"
cat Scripts/screenshots/Node+Sample.swift >> "$copy/Sources/SpaceloupeCore/Node.swift"
cat Scripts/screenshots/AppModel+Sample.swift >> "$copy/Sources/Spaceloupe/AppModel.swift"
rm "$copy/Sources/Spaceloupe/SpaceloupeApp.swift"
cp Scripts/screenshots/main.swift "$copy/Sources/Spaceloupe/main.swift"
swift build --package-path "$copy" --product Spaceloupe

# The pictures are looked up next to the program, as they are inside the app.
program="$(swift build --package-path "$copy" --product Spaceloupe --show-bin-path)"
cp Resources/Header.png Resources/Logo.png "$program/"
CFFIXED_USER_HOME=/Users/alex "$program/Spaceloupe" "$PWD/Docs"
ls -l Docs
