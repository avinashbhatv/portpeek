#!/bin/bash
#
# PortPeek — build a universal macOS .app and a .dmg
# Usage: ./scripts/build-app.sh
#
# Optional (needs a paid Apple Developer account) for a warning-free install on other Macs:
#   SIGN_IDENTITY   e.g. "Developer ID Application: Your Name (TEAMID)"
#   NOTARY_PROFILE  keychain profile from `xcrun notarytool store-credentials`
# Without them the app is ad-hoc signed and Gatekeeper warns on first launch.

set -euo pipefail

APP_NAME="PortPeek"
BUNDLE_ID="com.avinashbhat.portpeek"
VERSION="1.0.0"
DMG_NAME="${APP_NAME}-${VERSION}.dmg"
STAGING_DIR=".build/app-staging"
APP_PATH="${STAGING_DIR}/${APP_NAME}.app"

SIGN_IDENTITY="${SIGN_IDENTITY:-}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"
if [ -n "${SIGN_IDENTITY}" ]; then CODESIGN_ID="${SIGN_IDENTITY}"; CODESIGN_EXTRA="--timestamp"
else CODESIGN_ID="-"; CODESIGN_EXTRA=""; fi

echo "🔨 Building ${APP_NAME} v${VERSION}..."

# 1. Universal binary
for ARCH in arm64 x86_64; do
    echo "  → ${ARCH}"
    swift build -c release --arch "${ARCH}" 2>&1 | grep -E "error:|Build complete" || true
    [ -f ".build/${ARCH}-apple-macosx/release/${APP_NAME}" ] || { echo "❌ ${ARCH} build failed"; exit 1; }
done
mkdir -p .build/universal
lipo -create ".build/arm64-apple-macosx/release/${APP_NAME}" ".build/x86_64-apple-macosx/release/${APP_NAME}" -output ".build/universal/${APP_NAME}"
echo "  ✅ Architectures: $(lipo -archs ".build/universal/${APP_NAME}")"

# 2. .app bundle
chmod -R u+w "${STAGING_DIR}" 2>/dev/null || true
rm -rf "${STAGING_DIR}"
mkdir -p "${APP_PATH}/Contents/MacOS" "${APP_PATH}/Contents/Resources"
cp ".build/universal/${APP_NAME}" "${APP_PATH}/Contents/MacOS/${APP_NAME}"
chmod +x "${APP_PATH}/Contents/MacOS/${APP_NAME}"
ICON_KEY=""
if [ -f "${APP_NAME}/Resources/AppIcon.icns" ]; then
    cp "${APP_NAME}/Resources/AppIcon.icns" "${APP_PATH}/Contents/Resources/AppIcon.icns"
    ICON_KEY="<key>CFBundleIconFile</key><string>AppIcon</string>"
fi

cat > "${APP_PATH}/Contents/Info.plist" << PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleDisplayName</key><string>${APP_NAME}</string>
    <key>CFBundleExecutable</key><string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key><string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleName</key><string>${APP_NAME}</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>${VERSION}</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>LSMinimumSystemVersion</key><string>13.0</string>
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSHumanReadableCopyright</key><string>© 2026 - Avinash Bhat</string>
    ${ICON_KEY}

</dict>
</plist>
PLIST
echo -n "APPL????" > "${APP_PATH}/Contents/PkgInfo"

# 3. Sign
codesign --force --sign "${CODESIGN_ID}" ${CODESIGN_EXTRA} \
    --options runtime \
    "${APP_PATH}"
codesign --verify --deep --strict --verbose=2 "${APP_PATH}"
echo "✅ Signed ($([ -n "${SIGN_IDENTITY}" ] && echo Developer ID || echo ad-hoc))"

# 4. DMG (clean copy without extended attributes)
DMG_STAGING=".build/dmg-staging"
rm -rf "${DMG_STAGING}" "${DMG_NAME}"
mkdir -p "${DMG_STAGING}"
ditto --noextattr --norsrc "${APP_PATH}" "${DMG_STAGING}/${APP_NAME}.app"
find "${DMG_STAGING}" \( -name '._*' -o -name '.DS_Store' \) -delete 2>/dev/null || true
ln -s /Applications "${DMG_STAGING}/Applications"
hdiutil create -volname "${APP_NAME}" -srcfolder "${DMG_STAGING}" -ov -format UDZO "${DMG_NAME}" >/dev/null
rm -rf "${DMG_STAGING}"
[ -n "${SIGN_IDENTITY}" ] && codesign --force --sign "${SIGN_IDENTITY}" --timestamp "${DMG_NAME}"

# 5. Notarize (Developer ID + NOTARY_PROFILE only)
if [ -n "${SIGN_IDENTITY}" ] && [ -n "${NOTARY_PROFILE}" ]; then
    xcrun notarytool submit "${DMG_NAME}" --keychain-profile "${NOTARY_PROFILE}" --wait
    xcrun stapler staple "${DMG_NAME}"
    echo "✅ Notarized and stapled"
else
    echo "⚠️  NOT notarized: other Macs will show a Gatekeeper warning."
    echo "    Right-click → Open, or: xattr -dr com.apple.quarantine /Applications/${APP_NAME}.app"
fi

echo ""
echo "✅ Done: $(pwd)/${DMG_NAME}"
