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

echo "Successfully built and packaged: $APP_DIR"
