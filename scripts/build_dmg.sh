#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION="$(tr -d '[:space:]' < "${ROOT_DIR}/VERSION")"
BUILD_DIR="${ROOT_DIR}/build"
DIST_DIR="${ROOT_DIR}/dist"
APP_BUNDLE="${BUILD_DIR}/MacWindow.app"
DMG_PATH="${DIST_DIR}/MacWindow-${VERSION}.dmg"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/macwindow-dmg-XXXXXX")"

cleanup() {
    rm -rf "${STAGING_DIR}"
}
trap cleanup EXIT

"${ROOT_DIR}/scripts/build_app.sh"

echo "==> Staging DMG contents..."
mkdir -p "${DIST_DIR}"
ditto "${APP_BUNDLE}" "${STAGING_DIR}/MacWindow.app"
ln -s /Applications "${STAGING_DIR}/Applications"
cp "${ROOT_DIR}/LICENSE" "${STAGING_DIR}/LICENSE.txt"
cp "${ROOT_DIR}/IMPRESSUM.md" "${STAGING_DIR}/IMPRESSUM.md"

echo "==> Creating ${DMG_PATH}..."
rm -f "${DMG_PATH}"
hdiutil create \
    -volname "MacWindow ${VERSION}" \
    -srcfolder "${STAGING_DIR}" \
    -ov \
    -format UDZO \
    "${DMG_PATH}"

echo "==> Verifying ${DMG_PATH}..."
MOUNT_DIR="$(mktemp -d "${TMPDIR:-/tmp}/macwindow-mount-XXXXXX")"
hdiutil attach -nobrowse -readonly -mountpoint "${MOUNT_DIR}" "${DMG_PATH}" >/dev/null
if [[ ! -d "${MOUNT_DIR}/MacWindow.app" || ! -L "${MOUNT_DIR}/Applications" ]]; then
    hdiutil detach "${MOUNT_DIR}" >/dev/null || true
    rmdir "${MOUNT_DIR}" || true
    echo "Error: DMG verification failed!" >&2
    exit 1
fi
hdiutil detach "${MOUNT_DIR}" >/dev/null
rmdir "${MOUNT_DIR}"

echo "==> Created and verified ${DMG_PATH} ($(du -h "${DMG_PATH}" | awk '{print $1}'))."
