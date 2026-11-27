#!/bin/zsh
# Builds Sprout.app (universal: Apple silicon + Intel).
#   scripts/build.sh            → build/Sprout.app
#   scripts/build.sh --install  → also installs to /Applications and opens it
#   scripts/build.sh --dmg      → also creates build/Sprout-<version>.dmg
set -euo pipefail
cd "$(dirname "$0")/.."

INSTALL=0; DMG=0
for arg in "$@"; do
  case "$arg" in
    --install) INSTALL=1 ;;
    --dmg) DMG=1 ;;
    *) echo "Unknown option: $arg (use --install and/or --dmg)" >&2; exit 1 ;;
  esac
done

VERSION=1.0.0
APP_ID=local.sprout.app
APP=build/Sprout.app
APPEX="$APP/Contents/PlugIns/SproutFinder.appex"
OBJ=build/obj
MIN=13.0

rm -rf "$APP" "$OBJ"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$APPEX/Contents/MacOS" "$OBJ"

compile() { # name, out, extra flags…, sources…
  local name=$1 out=$2; shift 2
  for arch in arm64 x86_64; do
    swiftc -O -whole-module-optimization -target "$arch-apple-macos$MIN" -module-name "$name" -Xlinker -w "$@" \
      -o "$OBJ/$name-$arch"
  done
  lipo -create "$OBJ/$name-arm64" "$OBJ/$name-x86_64" -output "$out"
}

echo "▸ Compiling app…"
compile Sprout "$APP/Contents/MacOS/Sprout" -parse-as-library Sources/Shared/*.swift Sources/App/*.swift

echo "▸ Compiling Finder extension…"
compile SproutFinder "$APPEX/Contents/MacOS/SproutFinder" -parse-as-library -application-extension \
  -framework FinderSync -Xlinker -e -Xlinker _NSExtensionMain \
  Sources/Shared/*.swift Sources/FinderExtension/*.swift

echo "▸ Icon…"
ICONSET="$OBJ/AppIcon.iconset"
mkdir -p "$ICONSET"
"$APP/Contents/MacOS/Sprout" --render-icon "$OBJ/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$OBJ/icon.png" --out "$ICONSET/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$OBJ/icon.png" --out "$ICONSET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>Sprout</string>
  <key>CFBundleDisplayName</key><string>Sprout</string>
  <key>CFBundleIdentifier</key><string>$APP_ID</string>
  <key>CFBundleExecutable</key><string>Sprout</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>$MIN</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSHumanReadableCopyright</key><string>Adds New File to Finder's right-click menu.</string>
</dict>
</plist>
PLIST

cat > "$APPEX/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>SproutFinder</string>
  <key>CFBundleDisplayName</key><string>Sprout</string>
  <key>CFBundleIdentifier</key><string>$APP_ID.FinderExtension</string>
  <key>CFBundleExecutable</key><string>SproutFinder</string>
  <key>CFBundlePackageType</key><string>XPC!</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
  <key>LSMinimumSystemVersion</key><string>$MIN</string>
  <key>NSExtension</key>
  <dict>
    <key>NSExtensionAttributes</key><dict/>
    <key>NSExtensionPointIdentifier</key><string>com.apple.FinderSync</string>
    <key>NSExtensionPrincipalClass</key><string>FinderSync</string>
  </dict>
</dict>
</plist>
PLIST

echo "▸ Signing (ad-hoc)…"
codesign --force --sign - --entitlements Resources/FinderExtension.entitlements "$APPEX"
codesign --force --sign - "$APP"
codesign --verify --strict "$APP"
rm -rf "$OBJ"
echo "✓ $APP"

if (( DMG )); then
  echo "▸ Disk image…"
  DMG_PATH="build/Sprout-$VERSION.dmg"
  STAGE=$(mktemp -d)
  cp -R "$APP" "$STAGE/"
  ln -s /Applications "$STAGE/Applications"
  rm -f "$DMG_PATH"
  hdiutil create -volname "Sprout $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO \
    -imagekey zlib-level=9 -ov "$DMG_PATH" >/dev/null
  rm -rf "$STAGE"
  echo "✓ $DMG_PATH ($(du -h "$DMG_PATH" | cut -f1 | xargs))"
fi

if (( INSTALL )); then
  pkill -x Sprout 2>/dev/null || true
  # Stop the old extension; Finder starts the new one on its own (no Finder restart needed).
  pkill -f "Sprout.app/Contents/PlugIns/SproutFinder.appex" 2>/dev/null || true
  # Forget the copy in build/ so Finder only loads the installed extension.
  pluginkit -r "$APPEX" 2>/dev/null || true
  rm -rf /Applications/Sprout.app
  cp -R "$APP" /Applications/
  pluginkit -a /Applications/Sprout.app/Contents/PlugIns/SproutFinder.appex
  open /Applications/Sprout.app
  echo "✓ Installed /Applications/Sprout.app"
fi
