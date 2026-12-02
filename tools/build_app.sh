#!/bin/zsh
# Builds dist/DeskNames.app as a universal (Apple Silicon + Intel) app.
#
#   tools/build_app.sh [version] [build-number]
#
# Calls swiftc directly instead of `swift build` so it also works when the
# Command Line Tools' SwiftPM is broken. Set DESKNAMES_ARCHS="arm64" for a
# faster single-architecture build.
set -euo pipefail
cd "${0:A:h}/.."

VERSION="${1:-0.0.0-dev}"
VERSION="${VERSION#v}"
BUILD_NUMBER="${2:-1}"
ARCHS=(${=DESKNAMES_ARCHS:-arm64 x86_64})
APP="${DESKNAMES_APP_OUTPUT:-dist/DeskNames.app}"
BUILD=work/build
SOURCES=(${(f)"$(find Sources/DeskNames -name '*.swift' | sort)"})

source tools/swiftc_flags.sh
mkdir -p "$BUILD"

binaries=()
for arch in $ARCHS; do
    print "Compiling for $arch…"
    swiftc "${SWIFTC_FLAGS[@]}" -O -target "$arch-apple-macosx13.0" "${SOURCES[@]}" -o "$BUILD/DeskNames-$arch"
    binaries+="$BUILD/DeskNames-$arch"
done
lipo -create "${binaries[@]}" -output "$BUILD/DeskNames"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BUILD/DeskNames" "$APP/Contents/MacOS/DeskNames"
cp Resources/Info.plist "$APP/Contents/Info.plist"
plutil -replace CFBundleShortVersionString -string "$VERSION" "$APP/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$BUILD_NUMBER" "$APP/Contents/Info.plist"

ICONSET="$BUILD/AppIcon.iconset"
mkdir -p "$ICONSET"
for points in 16 32 128 256 512; do
    sips -z "$points" "$points" Resources/AppIcon.png --out "$ICONSET/icon_${points}x${points}.png" >/dev/null
    pixels=$((points * 2))
    sips -z "$pixels" "$pixels" Resources/AppIcon.png --out "$ICONSET/icon_${points}x${points}@2x.png" >/dev/null
done
python3 tools/package_icon.py "$ICONSET" "$APP/Contents/Resources/AppIcon.icns"

# Ad-hoc signature: enough to run locally, but not notarized by Apple.
codesign --force --sign - "$APP"
print "Built $APP ($VERSION, build $BUILD_NUMBER, ${ARCHS[*]})"
