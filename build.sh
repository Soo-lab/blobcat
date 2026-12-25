#!/bin/sh
# Builds BlobCat.app next to this script. Extra arguments go to `swift build`.
set -eu
cd "$(dirname "$0")"

swift build -c release --product BlobCat "$@"
BIN="$(swift build -c release --show-bin-path "$@")/BlobCat"

rm -rf BlobCat.app
mkdir -p BlobCat.app/Contents/MacOS
cp "$BIN" BlobCat.app/Contents/MacOS/BlobCat
cat > BlobCat.app/Contents/Info.plist <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>local.blobcat</string>
  <key>CFBundleName</key><string>BlobCat</string>
  <key>CFBundleExecutable</key><string>BlobCat</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1</string>
  <key>LSMinimumSystemVersion</key><string>13.0</string>
  <key>LSUIElement</key><true/>
  <key>CFBundleIconFile</key><string>BlobCat</string>
</dict></plist>
PLIST
# The icon is drawn by the app itself, from the pet's own art.
ICONS="$(mktemp -d)"
mkdir -p BlobCat.app/Contents/Resources
BlobCat.app/Contents/MacOS/BlobCat --render-icon "$ICONS/BlobCat.iconset"
iconutil -c icns -o BlobCat.app/Contents/Resources/BlobCat.icns "$ICONS/BlobCat.iconset"
rm -rf "$ICONS"
# The `pet` command is the app binary under another name.
mkdir -p BlobCat.app/Contents/Resources/bin
ln -s ../../MacOS/BlobCat BlobCat.app/Contents/Resources/bin/pet
codesign --force --sign - BlobCat.app
echo "Built $(pwd)/BlobCat.app"
echo "pet command: $(pwd)/BlobCat.app/Contents/Resources/bin/pet"
