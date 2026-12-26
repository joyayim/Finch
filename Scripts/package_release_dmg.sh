#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_VERSION="${APP_VERSION:-1.0.0}"
DEVELOPER_ID_APP="${DEVELOPER_ID_APP:--}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"

APP_DIR="${ROOT_DIR}/build/Finch.app"
STAGING_DIR="${ROOT_DIR}/build/dmg-staging"
DMG_PATH="${ROOT_DIR}/build/Finch-${APP_VERSION}.dmg"

echo "[1/5] Building and signing Finch.app (v${APP_VERSION})..."
APP_VERSION="${APP_VERSION}" SIGN_IDENTITY="${DEVELOPER_ID_APP}" "${ROOT_DIR}/Scripts/build_app.sh"

echo "[2/5] Verifying strict code signature..."
codesign --verify --deep --strict --verbose=2 "${APP_DIR}"

echo "[3/5] Creating DMG package: ${DMG_PATH}..."
rm -rf "${STAGING_DIR}" "${DMG_PATH}"
mkdir -p "${STAGING_DIR}"
cp -R "${APP_DIR}" "${STAGING_DIR}/Finch.app"
ln -s /Applications "${STAGING_DIR}/Applications"

hdiutil create \
  -volname "Finch" \
  -srcfolder "${STAGING_DIR}" \
  -ov -format UDZO \
  "${DMG_PATH}"

rm -rf "${STAGING_DIR}"

if [[ "${DEVELOPER_ID_APP}" != "-" ]]; then
  echo "[4/5] Signing DMG with Developer ID..."
  codesign --force --timestamp --sign "${DEVELOPER_ID_APP}" "${DMG_PATH}"
else
  echo "[4/5] Skipping DMG signing (ad-hoc mode; set DEVELOPER_ID_APP for release)."
fi

if [[ -n "${NOTARY_PROFILE}" && "${DEVELOPER_ID_APP}" != "-" ]]; then
  echo "[5/5] Submitting to Apple Notary Service (profile: ${NOTARY_PROFILE})..."
  xcrun notarytool submit "${DMG_PATH}" \
    --keychain-profile "${NOTARY_PROFILE}" \
    --wait
  xcrun stapler staple "${DMG_PATH}"
  spctl -a -t open --context context:primary-signature -v "${DMG_PATH}"
else
  echo "[5/5] Skipping notarization (set DEVELOPER_ID_APP and NOTARY_PROFILE to notarize & staple)."
fi

echo "Release DMG ready: ${DMG_PATH}"
