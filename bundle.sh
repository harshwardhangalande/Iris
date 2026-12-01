#!/usr/bin/env bash
set -e

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" >/dev/null 2>&1 && pwd )"
cd "$DIR"

IS_DEV=false
for arg in "$@"; do
    if [ "$arg" = "--dev" ]; then
        IS_DEV=true
    fi
done

if [ "$IS_DEV" = true ]; then
    echo "Building development executable (Iris Dev)..."
    swift build -c debug
    BUILD_BIN=".build/debug/Iris"
    BUNDLE_SEARCH_SUBPATH="debug"
    APP_NAME="Iris Dev.app"
    APP_DISPLAY_NAME="Iris Dev"
    BUNDLE_ID="com.harshwardhan.iris.dev"
else
    echo "Building release executable..."
    swift build -c release
    BUILD_BIN=".build/release/Iris"
    BUNDLE_SEARCH_SUBPATH="Release"
    APP_NAME="Iris.app"
    APP_DISPLAY_NAME="Iris"
    BUNDLE_ID="com.harshwardhan.iris"
fi

APP_DIR="$DIR/$APP_NAME"
CONTENTS="$APP_DIR/Contents"
MACOS="$CONTENTS/MacOS"
RESOURCES="$CONTENTS/Resources"

FRAMEWORKS="$CONTENTS/Frameworks"

echo "Packaging $APP_NAME..."
rm -rf "$APP_DIR"
mkdir -p "$MACOS" "$RESOURCES" "$FRAMEWORKS"

cp "$BUILD_BIN" "$MACOS/Iris"
cp Resources/Info.plist "$CONTENTS/Info.plist"
if [ "$IS_DEV" = true ]; then
    /usr/libexec/PlistBuddy -c "Set :CFBundleIdentifier $BUNDLE_ID" "$CONTENTS/Info.plist"
    /usr/libexec/PlistBuddy -c "Set :CFBundleName $APP_DISPLAY_NAME" "$CONTENTS/Info.plist"
    /usr/libexec/PlistBuddy -c "Add :CFBundleDisplayName string $APP_DISPLAY_NAME" "$CONTENTS/Info.plist" 2>/dev/null \
        || /usr/libexec/PlistBuddy -c "Set :CFBundleDisplayName $APP_DISPLAY_NAME" "$CONTENTS/Info.plist"
fi
echo "APPL????" > "$CONTENTS/PkgInfo"

# Copy Dynamic Frameworks (e.g. Lottie)
if [ -d "Frameworks/Lottie.xcframework/macos-arm64_x86_64/Lottie.framework" ]; then
    echo "Copying Lottie.framework..."
    cp -R "Frameworks/Lottie.xcframework/macos-arm64_x86_64/Lottie.framework" "$FRAMEWORKS/"
    install_name_tool -add_rpath "@executable_path/../Frameworks" "$MACOS/Iris" 2>/dev/null || true
fi

# Copy resources (AppIcon + SPM Iris_Iris.bundle holds Sounds, Fonts, Animations)
if [ -f "Resources/AppIcon.icns" ]; then
    cp Resources/AppIcon.icns "$RESOURCES/AppIcon.icns"
fi

# Copy SPM resource bundle matching build config (avoid index-build cache)
SPM_BUNDLE=$(find .build -not -path "*/index-build/*" -path "*$BUNDLE_SEARCH_SUBPATH*" -name "Iris_Iris.bundle" 2>/dev/null | head -n 1)
if [ -z "$SPM_BUNDLE" ]; then
    SPM_BUNDLE=$(find .build -not -path "*/index-build/*" -name "Iris_Iris.bundle" 2>/dev/null | head -n 1)
fi
if [ -z "$SPM_BUNDLE" ]; then
    SPM_BUNDLE=$(find .build -name "Iris_Iris.bundle" 2>/dev/null | head -n 1)
fi
if [ -n "$SPM_BUNDLE" ] && [ -d "$SPM_BUNDLE" ]; then
    echo "Bundling SPM resource bundle: $SPM_BUNDLE"
    cp -R "$SPM_BUNDLE" "$RESOURCES/"
fi

# Select signing identity: explicit CODESIGN_IDENTITY env, or first valid Apple cert, else ad-hoc "-"
SIGN_IDENTITY="${CODESIGN_IDENTITY:-}"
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
    # Hardened Runtime library validation requires matching Team ID across embedded frameworks
    SIGN_OPTS+=(--options runtime)
fi

echo "Signing embedded frameworks with identity: $SIGN_IDENTITY"
if [ -d "$FRAMEWORKS/Lottie.framework" ]; then
    codesign "${SIGN_OPTS[@]}" "$FRAMEWORKS/Lottie.framework/Versions/A/Lottie"
    codesign "${SIGN_OPTS[@]}" "$FRAMEWORKS/Lottie.framework"
fi

echo "Signing application bundle..."
if [ -f "Resources/Iris.entitlements" ]; then
    codesign "${SIGN_OPTS[@]}" --entitlements Resources/Iris.entitlements "$APP_DIR"
else
    codesign "${SIGN_OPTS[@]}" "$APP_DIR"
fi

echo "Successfully built, packaged, and signed: $APP_DIR"
