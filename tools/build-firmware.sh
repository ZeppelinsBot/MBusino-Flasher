#!/usr/bin/env bash
# Rebuild all MBusino flasher images from a given MBusino tag.
#
# Usage: tools/build-firmware.sh <path-to-MBusino-checkout> <tag> <version>
#   e.g. tools/build-firmware.sh ~/MBusino v1.3.4 1.3.4
#
# Requirements: arduino-cli, ESP32 Arduino Core 3.3.7, MBusino libraries installed.
set -euo pipefail

REPO=${1:?path to MBusino checkout}
TAG=${2:?tag, e.g. v1.3.4}
VERSION=${3:?version string, e.g. 1.3.4}

HERE=$(cd "$(dirname "$0")/.." && pwd)
WORK=$(mktemp -d /tmp/mbusino-flasher.XXXXXX)
SRC="$WORK/src"
trap 'rm -rf "$WORK"' EXIT

CORE_VER=3.3.7
CORE_DIR="$HOME/.arduino15/packages/esp32/hardware/esp32/$CORE_VER"
GEN="$CORE_DIR/tools/gen_esp32part.py"
BOOT_APP0="$CORE_DIR/tools/partitions/boot_app0.bin"

[ -f "$GEN" ] || { echo "ESP32 core $CORE_VER not installed (missing $GEN)"; exit 1; }

git -C "$REPO" worktree add --detach "$SRC" "$TAG" >/dev/null
# Remove the worktree again even if the build fails.
trap 'git -C "$REPO" worktree remove --force "$SRC" 2>/dev/null || true; rm -rf "$WORK"' EXIT

# name|sketch dir|fqbn|bootloader offset|chipFamily
VARIANTS=(
  "nano|MBusinoNano|esp32:esp32:makergo_c3_supermini|0|ESP32-C3"
  "nano5s|MBusinoNano5S|esp32:esp32:makergo_c3_supermini|0|ESP32-C3"
  "mbusino|MBusino|esp32:esp32:lolin_s2_mini|4096|ESP32-S2"
  "mbusino5s|MBusino5S|esp32:esp32:lolin_s2_mini|4096|ESP32-S2"
)

for entry in "${VARIANTS[@]}"; do
  IFS='|' read -r key sketch fqbn boot_off chip <<< "$entry"
  echo "== $key ($chip)"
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

  dst="$HERE/firmware/$key"
  mkdir -p "$dst"
  cp "$out/$sketch.ino.bin"            "$dst/app.bin"
  cp "$out/$sketch.ino.partitions.bin" "$dst/partitions.bin"
  cp "$out/$sketch.ino.bootloader.bin" "$dst/bootloader.bin"
  cp "$BOOT_APP0"                      "$dst/boot_app0.bin"

  python3 - "$HERE/manifests/$key.json" "$sketch" "$VERSION" "$chip" "$boot_off" <<'PY'
import json, sys
path, name, version, chip, boot_off = sys.argv[1:6]
key = path.rsplit('/', 2)[-1].removesuffix('.json')
label = {"nano": "MBusino Nano", "nano5s": "MBusino Nano 5S",
         "mbusino": "MBusino", "mbusino5s": "MBusino 5S"}[key]
manifest = {
    "name": label,
    "version": version,
    "builds": [{
        "chipFamily": chip,
        "parts": [
            {"path": f"../firmware/{key}/bootloader.bin", "offset": int(boot_off)},
            {"path": f"../firmware/{key}/partitions.bin", "offset": 32768},
            {"path": f"../firmware/{key}/boot_app0.bin", "offset": 57344},
            {"path": f"../firmware/{key}/app.bin", "offset": 65536},
        ],
    }],
}
open(path, 'w').write(json.dumps(manifest, indent=2) + "\n")
PY
done

# Keep the version badge on the page in sync.
python3 - "$HERE/index.html" "$VERSION" <<'PY'
import re, sys
path, version = sys.argv[1:3]
html = open(path).read()
html = re.sub(r'(Firmware <strong>)[^<]+(</strong>)', rf'\g<1>{version}\g<2>', html)
open(path, 'w').write(html)
PY

echo "Done. Firmware $VERSION written to $HERE/firmware and $HERE/manifests."
