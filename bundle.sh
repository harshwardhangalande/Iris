#!/usr/bin/env bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR"

echo "Building release executable..."
swift build -c release

APP_NAME="Iris.app"
APP_DIR="$DIR/$APP_NAME"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo "Packaging $APP_NAME..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES"

cp .build/release/Iris "$MACOS/Iris"
cp Resources/Info.plist "$CONTENTS/Info.plist"
echo "APPL????" > "$CONTENTS/PkgInfo"

# Copy resources
if [ -f "Resources/AppIcon.icns" ]; then
    cp Resources/AppIcon.icns "$RESOURCES/AppIcon.icns"
fi

if [ -d "Resources/Sounds" ]; then
    mkdir -p "$RESOURCES/Sounds"
    cp -R Resources/Sounds/* "$RESOURCES/Sounds/"
fi

if [ -d "Resources/Fonts" ]; then
    mkdir -p "$RESOURCES/Fonts"
    cp -R Resources/Fonts/* "$RESOURCES/Fonts/"
fi

# Copy SPM resource bundle if present
SPM_BUNDLE=$(find .build -name "Iris_Iris.bundle" 2>/dev/null | head -n 1)
if [ -n "$SPM_BUNDLE" ] && [ -d "$SPM_BUNDLE" ]; then
    echo "Bundling SPM resource bundle: $SPM_BUNDLE"
    cp -R "$SPM_BUNDLE" "$RESOURCES/"
fi

echo "Signing application bundle with hardened runtime..."
if [ -f "Resources/Iris.entitlements" ]; then
    codesign --force --options runtime --deep --sign - --entitlements Resources/Iris.entitlements "$APP_DIR"
else
    codesign --force --options runtime --deep --sign - "$APP_DIR"
fi

echo "Successfully built, packaged, and signed: $APP_DIR"
