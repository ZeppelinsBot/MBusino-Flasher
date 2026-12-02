#!/usr/bin/env bash
# Build all MBusino flasher images from a given MBusino tag and attach them
# to a release in the flasher repository. The GitHub Action then copies the
# release assets into the Pages site; no binaries are kept in git.
#
# Usage: tools/build-firmware.sh <path-to-MBusino-checkout> <tag> <version>
#   e.g. tools/build-firmware.sh ~/MBusino v1.3.4 1.3.4
#
# Requirements: arduino-cli, ESP32 Arduino Core 3.3.7, MBusino libraries
# installed, and an authenticated `gh` for the flasher repository.
set -euo pipefail

REPO=${1:?path to MBusino checkout}
TAG=${2:?tag, e.g. v1.3.4}
VERSION=${3:?version string, e.g. 1.3.4}
FLASHER_REPO=${FLASHER_REPO:-ZeppelinsBot/MBusino-Flasher}
RELEASE_TAG="v${VERSION}"

HERE=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d /tmp/mbusino-flasher.XXXXXX)
SRC="$WORK/src"
REL="$WORK/release"
trap 'rm -rf "$WORK"' EXIT

CORE_VER=3.3.7
CORE_DIR="$HOME/.arduino15/packages/esp32/hardware/esp32/$CORE_VER"
GEN="$CORE_DIR/tools/gen_esp32part.py"
BOOT_APP0="$CORE_DIR/tools/partitions/boot_app0.bin"

[ -f "$GEN" ] || { echo "ESP32 core $CORE_VER not installed (missing $GEN)"; exit 1; }

git -C "$REPO" worktree add --detach "$SRC" "$TAG" >/dev/null
trap 'git -C "$REPO" worktree remove --force "$SRC" 2>/dev/null || true; rm -rf "$WORK"' EXIT
mkdir -p "$REL"

# name|sketch dir|fqbn|bootloader offset
VARIANTS=(
  "nano|MBusinoNano|esp32:esp32:makergo_c3_supermini|0"
  "nano5s|MBusinoNano5S|esp32:esp32:makergo_c3_supermini|0"
  "mbusino|MBusino|esp32:esp32:lolin_s2_mini|4096"
  "mbusino5s|MBusino5S|esp32:esp32:lolin_s2_mini|4096"
)

for entry in "${VARIANTS[@]}"; do
  IFS='|' read -r key sketch fqbn boot_off <<< "$entry"
  echo "== $key"
  out="$WORK/$key"
  arduino-cli compile \
    --fqbn "$fqbn:PartitionScheme=no_ota" \
    --build-property build.partitions=min_spiffs \
    --output-dir "$out" \
    "$SRC/src/$sketch"

  # Verify the generated table really is min_spiffs.
  table=$(python3 "$GEN" -q "$out/$sketch.ino.partitions.bin")
  grep -q "app0,app,ota_0,0x10000,1920K" <<< "$table" \
    || { echo "ERROR: $key does not have the min_spiffs table"; echo "$table"; exit 1; }

  cp "$out/$sketch.ino.bin"            "$REL/$key-app.bin"
  cp "$out/$sketch.ino.partitions.bin" "$REL/$key-partitions.bin"
  cp "$out/$sketch.ino.bootloader.bin" "$REL/$key-bootloader.bin"
  cp "$BOOT_APP0"                      "$REL/$key-boot_app0.bin"
done

echo "== uploading release $RELEASE_TAG to $FLASHER_REPO"
if gh release view "$RELEASE_TAG" -R "$FLASHER_REPO" >/dev/null 2>&1; then
  gh release upload "$RELEASE_TAG" "$REL"/*.bin -R "$FLASHER_REPO" --clobber
  if [ "$(gh release view "$RELEASE_TAG" -R "$FLASHER_REPO" --json isDraft --jq .isDraft)" = "true" ]; then
    gh release edit "$RELEASE_TAG" -R "$FLASHER_REPO" --draft=false
  fi
else
  gh release create "$RELEASE_TAG" -R "$FLASHER_REPO" --draft \
    --title "$VERSION" \
    --notes "Firmware $VERSION for the MBusino web flasher."
  gh release upload "$RELEASE_TAG" "$REL"/*.bin -R "$FLASHER_REPO" --clobber
  gh release edit "$RELEASE_TAG" -R "$FLASHER_REPO" --draft=false
fi

echo "Done. Release $RELEASE_TAG published; deploying the site."
gh workflow run deploy.yml -R "$FLASHER_REPO" --ref main
