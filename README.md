# MBusino Firmware Flasher

Browser-based USB flasher for [MBusino](https://github.com/Zeppelin500/MBusino) — M-Bus → MQTT gateway firmware for ESP32 boards.

**Live page:** https://zeppelinsbot.github.io/MBusino-Flasher/

No Arduino IDE, no toolchain: connect the board over USB, open the page in Chrome or Edge, pick the variant and press **Install**. Flashing uses [ESP Web Tools](https://esphome.github.io/esp-web-tools/) (Web Serial + esptool-js).

## Variants

| Variant | Board | Firmware |
|---|---|---|
| MBusino Nano | ESP32-C3 SuperMini | `src/MBusinoNano` |
| MBusino Nano 5S | ESP32-C3 SuperMini | `src/MBusinoNano5S` |
| MBusino | ESP32-S2 mini (lolin S2 mini) | `src/MBusino` |
| MBusino 5S | ESP32-S2 mini (lolin S2 mini) | `src/MBusino5S` |

ESP8266 (D1 mini) boards are **not** covered by this page; they stay on the Arduino IDE path.

## Flashing

1. Connect the board with a USB **data** cable.
2. Put it in boot mode: hold **BOOT**, press **RESET** once, release **BOOT**.
3. Open the page in Chrome or Edge, pick the variant and press **Install**.
4. Select the serial port and wait for the progress dialog to finish.

If the port does not show up, install the USB-serial driver (CH340 or CP210x) and repeat the boot-mode step.
The full flash erases NVS, so Wi-Fi/MQTT/M-Bus settings have to be re-entered afterwards.

## Firmware versions

The page has a version selector: the newest release is preselected, older releases stay selectable.
Firmware binaries are **not stored in git**. Every release in this repository carries the images as
assets, and the Pages workflow copies the last few releases into the deployed site.

To publish a new firmware version:

```bash
tools/build-firmware.sh <path-to-MBusino-repo> <tag> <version>
# e.g. tools/build-firmware.sh ~/MBusino v1.4.0 1.4.0
```

The script builds all four variants from the given MBusino tag, verifies the partition table,
creates a draft release, uploads 16 assets (`<variant>-app.bin`, `-bootloader.bin`,
`-partitions.bin`, `-boot_app0.bin`) and publishes it. The release event triggers the
Pages workflow, which rebuilds `versions.json` and the firmware directories.

## Partition table

All images ship with the **min_spiffs** partition table:

```
nvs      0x9000   20K
otadata  0xe000    8K
app0     0x10000  1920K
app1     0x1f0000 1920K
spiffs   0x3d0000  128K
coredump 0x3f0000  64K
```

That is 1.9 MB per OTA slot instead of 1.25 MB, which the ESP32 Arduino Core 4.x builds need.
MBusino does not use SPIFFS, so the smaller SPIFFS partition is harmless. An already-migrated
device is detected by the 1.4.0-migration firmware, which then does nothing.

The build uses `PartitionScheme=no_ota` as the size gate plus
`--build-property build.partitions=min_spiffs`, so the sketch folder needs no `partitions.csv`.

## Layout

```
index.html                     the flasher page
style.css, app.js              page logic: loads versions.json, builds manifests
assets/esp-web-tools/          vendored ESP Web Tools 10.5.2 (no CDN dependency)
tools/build-firmware.sh        build + release firmware
tools/build-site.py            assemble dist/ from the latest releases
.github/workflows/deploy.yml   deploy to GitHub Pages
```

## Credits

Firmware: [MBusino](https://github.com/Zeppelin500/MBusino) (GPL-3.0).
Flashing UI: [ESP Web Tools](https://github.com/esphome/esp-web-tools) (MIT), vendored under `assets/esp-web-tools/`.
