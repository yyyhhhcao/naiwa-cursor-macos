#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build dist
stage=$(mktemp -d "$PWD/build/dmg.XXXXXX")
trap 'rm -rf "$stage"' EXIT
contents="$stage/image/奶蛙光标.app/Contents"
mkdir -p "$contents"/{MacOS,Resources,Helpers} "$stage/Naiwa.iconset"
export MACOSX_DEPLOYMENT_TARGET=15.0
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "$arch-apple-macosx15.0" -module-cache-path "$PWD/build/swift-cache" \
    app/ThemeManager.swift app/NaiwaApp.swift -o "$stage/gui.$arch"
done
lipo -create "$stage/gui.arm64" "$stage/gui.x86_64" -output "$contents/MacOS/NaiwaCursors"
clang -O2 -arch arm64 -arch x86_64 tools/apply_cursors.c -framework CoreFoundation \
  -framework CoreGraphics -framework ImageIO -o "$contents/Helpers/apply_cursors"
clang -O2 -fobjc-arc -arch arm64 -arch x86_64 tools/native_roles.m -framework AppKit \
  -framework CoreGraphics -o "$contents/Helpers/native_roles"

cp app/Info.plist "$contents/"
cp theme.json LICENSE NOTICE.md scripts/{install,uninstall}-native.sh "$contents/Resources/"
sips -s format png app/Icon.svg --out "$stage/icon.png" >/dev/null
for points in 16 32 128 256 512; do
  sips -z "$points" "$points" "$stage/icon.png" --out "$stage/Naiwa.iconset/icon_${points}x${points}.png" >/dev/null
  pixels=$((points * 2))
  sips -z "$pixels" "$pixels" "$stage/icon.png" --out "$stage/Naiwa.iconset/icon_${points}x${points}@2x.png" >/dev/null
done
iconutil -c icns "$stage/Naiwa.iconset" -o "$contents/Resources/Naiwa.icns"
for file in "$contents/Helpers/apply_cursors" "$contents/Helpers/native_roles" "${contents%/Contents}"; do
  codesign --force --sign "${SIGN_IDENTITY:--}" --options runtime "$file"
done
codesign --verify --deep --strict "${contents%/Contents}"
ln -s /Applications "$stage/image/Applications"
version=$(plutil -extract CFBundleShortVersionString raw "$contents/Info.plist")
name="Naiwa-Cursors-$version-universal.dmg"
hdiutil create -quiet -volname "奶蛙光标" -srcfolder "$stage/image" -fs HFS+ -format UDZO "$stage/$name"
hdiutil verify "$stage/$name" >/dev/null
mv "$stage/$name" "dist/$name"
(cd dist && shasum -a 256 "$name" > "$name.sha256")
echo "dist/$name"
