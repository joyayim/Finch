#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "${ROOT_DIR}/Scripts/build_profile.sh"
DEVELOPER_ID_APP="${DEVELOPER_ID_APP:--}"
NOTARY_PROFILE="${NOTARY_PROFILE:-}"

RELEASE_WORK_DIR="$(mktemp -d "${TMPDIR:-/private/tmp}/finch-release.XXXXXX")"
trap 'rm -rf "${RELEASE_WORK_DIR}"' EXIT
APP_DIR="${RELEASE_WORK_DIR}/Finch.app"
STAGING_DIR="${RELEASE_WORK_DIR}/dmg-staging"
DMG_NAME="Finch-${APP_VERSION}-${DMG_SUFFIX}.dmg"
DMG_PATH="${RELEASE_WORK_DIR}/${DMG_NAME}"
FINAL_DMG="${ROOT_DIR}/build/${DMG_NAME}"

echo "[1/5] Building and signing Finch.app (v${APP_VERSION})..."
APP_OUTPUT_DIR="${APP_DIR}" APP_VERSION="${APP_VERSION}" BUILD_NUMBER="${BUILD_NUMBER}" \
  SIGN_IDENTITY="${DEVELOPER_ID_APP}" "${ROOT_DIR}/Scripts/build_app.sh"

echo "[2/5] Verifying strict code signature..."
xattr -d com.apple.FinderInfo "${APP_DIR}" 2>/dev/null || true
codesign --verify --deep --strict --verbose=2 "${APP_DIR}"

echo "[3/5] Creating DMG package: ${DMG_NAME}..."
mkdir -p "${STAGING_DIR}"
cp -R "${APP_DIR}" "${STAGING_DIR}/Finch.app"
xattr -d com.apple.FinderInfo "${STAGING_DIR}/Finch.app" 2>/dev/null || true
codesign --verify --deep --strict --verbose=2 "${STAGING_DIR}/Finch.app"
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

mkdir -p "${ROOT_DIR}/build"
mv -f "${DMG_PATH}" "${FINAL_DMG}"
echo "Release DMG ready: ${FINAL_DMG}"
