#!/usr/bin/env bash
set -eu

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR"

IS_DEV=false
for arg in "$@"; do
    if [ "$arg" = "--dev" ]; then
        IS_DEV=true
    else
        echo "Usage: ./bundle.sh [--dev]" >&2
        exit 64
    fi
done

if [ "$IS_DEV" = true ]; then
    echo "Building development executable (Iris Dev)..."
    swift build -c debug
    BUILD_BIN=".build/debug/Iris"
    APP_NAME="Iris Dev.app"
    APP_DISPLAY_NAME="Iris Dev"
    BUNDLE_ID="com.harshwardhan.iris.dev"
else
    echo "Building release executable..."
    swift build -c release
    BUILD_BIN=".build/release/Iris"
    APP_NAME="Iris.app"
    APP_DISPLAY_NAME="Iris"
    BUNDLE_ID="com.harshwardhan.iris"
fi

# Keep build products out of Spotlight. CI must never install into /Applications.
OUTPUT_DIR="$DIR/.build/Iris.noindex"
if [ "$IS_DEV" = false ] && [ -z "${CI:-}" ]; then
    OUTPUT_DIR=/Applications
else
    mkdir -p "$OUTPUT_DIR"
fi
DESTINATION="$OUTPUT_DIR/$APP_NAME"

# Stage on the destination volume so the verified bundle can be swapped atomically.
STAGING=$(mktemp -d "$OUTPUT_DIR/.iris-stage.XXXXXXXX")
trap 'rm -rf "$STAGING"' EXIT
APP_DIR="$STAGING/$APP_NAME"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

echo "Packaging $APP_NAME..."
mkdir -p "$MACOS" "$RESOURCES"

cp "$BUILD_BIN" "$MACOS/Iris"
cp Resources/Info.plist "$CONTENTS/Info.plist"
if [ "$IS_DEV" = true ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$CONTENTS/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleName $APP_DISPLAY_NAME" "$CONTENTS/Info.plist"
    /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string $APP_DISPLAY_NAME" "$CONTENTS/Info.plist" 2>/dev/null \
        || /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName $APP_DISPLAY_NAME" "$CONTENTS/Info.plist"
fi
echo "APPL????" > "$CONTENTS/PkgInfo"

# Copy resources (AppIcon + SPM Iris_Iris.bundle holds Sounds & Onboarding assets)
if [ -f "Sources/Iris/Resources/AppIcon.icns" ]; then
    cp Sources/Iris/Resources/AppIcon.icns "$RESOURCES/AppIcon.icns"
elif [ -f "Resources/AppIcon.icns" ]; then
    cp Resources/AppIcon.icns "$RESOURCES/AppIcon.icns"
fi

# SwiftPM exposes the active configuration under debug/ or release/.
SPM_BUNDLE="$(dirname "$BUILD_BIN")/Iris_Iris.bundle"
if [ ! -d "$SPM_BUNDLE" ] || [ ! -s "$RESOURCES/AppIcon.icns" ]; then
    echo "Missing resources for $BUILD_BIN" >&2
    exit 1
fi
cp -R "$SPM_BUNDLE" "$RESOURCES/"
ASSETS="$RESOURCES/Iris_Iris.bundle/Contents/Resources/Resources"
if [ ! -d "$ASSETS" ]; then ASSETS="$RESOURCES/Iris_Iris.bundle/Resources"; fi
for source in Sources/Iris/Resources/Scenes/*.png Sources/Iris/Resources/Bloom/*.png Sources/Iris/Resources/Sounds/*.m4a Sources/Iris/Resources/Onboarding/finder_menubar.png; do
    cmp "$source" "$ASSETS/${source#Sources/Iris/Resources/}"
done
plutil -lint "$CONTENTS/Info.plist"

# Select signing identity: explicit CODESIGN_IDENTITY env, or first valid Apple cert, else ad-hoc "-"
SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
if [ "$IS_DEV" = true ] && [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY="-"
fi
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | awk '/Developer ID Application/ {print $2; exit}')
fi
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | awk '/Apple Development/ {print $2; exit}')
fi
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY="-"
fi

SIGN_OPTS=(--force --sign "$SIGN_IDENTITY")
if [ "$SIGN_IDENTITY" != "-" ]; then
    SIGN_OPTS+=(--options runtime)
fi

echo "Signing application bundle with identity: $SIGN_IDENTITY"
if [ -f "Resources/Iris.entitlements" ]; then
    codesign "${SIGN_OPTS[@]}" --entitlements Resources/Iris.entitlements "$APP_DIR"
else
    codesign "${SIGN_OPTS[@]}" "$APP_DIR"
fi

codesign --verify --deep --strict "$APP_DIR"
swift scripts/install-bundle.swift "$APP_DIR" "$DESTINATION" "$BUNDLE_ID"
echo "Successfully built, packaged, and verified: $DESTINATION"
