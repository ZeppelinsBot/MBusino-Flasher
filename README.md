# MBusino Firmware Flasher

Browser-based USB flasher for [MBusino](https://github.com/Zeppelin500/MBusino) — M-Bus → MQTT gateway firmware for ESP32 boards.

**Live page:** https://zeppelinsbot.github.io/MBusino-Flasher/

No Arduino IDE, no toolchain: connect the board over USB, open the page in Chrome or Edge, pick the variant and press **Install**. Flashing uses [ESP Web Tools](https://esphome.github.io/esp-web-tools/) (Web Serial + esptool-js) and runs entirely on GitHub Pages.

## Variants

| Variant | Board | Firmware |
|---|---|---|
| MBusino Nano | ESP32-C3 SuperMini | `src/MBusinoNano` |
| MBusino Nano 5S | ESP32-C3 SuperMini | `src/MBusinoNano5S` |
| MBusino | ESP32-S2 mini (lolin S2 mini) | `src/MBusino` |
| MBusino 5S | ESP32-S2 mini (lolin S2 mini) | `src/MBusino5S` |

ESP8266 (D1 mini) boards are **not** covered by this page; they stay on the Arduino IDE path.
The upcoming 2.0 firmware drops ESP8266 support.

## Flashing

1. Connect the board with a USB **data** cable.
2. Put it in boot mode: hold **BOOT**, press **RESET** once, release **BOOT**.
3. Open the page in Chrome or Edge, pick the variant and press **Install**.
4. Select the serial port and wait for the progress dialog to finish.

If the port does not show up, install the USB-serial driver (CH340 or CP210x) and repeat the boot-mode step.
The full flash erases NVS, so Wi-Fi/MQTT/M-Bus settings have to be re-entered afterwards.

## Binaries

The flash images live in `firmware/<variant>/`:

- `app.bin` — the firmware
- `bootloader.bin` — second-stage bootloader (C3 offset `0x0`, S2 offset `0x1000`)
- `partitions.bin` — partition table (offset `0x8000`)
- `boot_app0.bin` — OTA boot selector (offset `0xe000`)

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
MBusino does not use SPIFFS (its web UI lives in PROGMEM), so the smaller SPIFFS partition is harmless.
Firmware 1.4.0-migration will detect an already-migrated device and leave it alone.

Flashing **erases the whole flash** (NVS included), so Wi-Fi/MQTT/M-Bus settings have to be re-entered afterwards.

## Layout

```
index.html                     the flasher page
style.css
manifests/<variant>.json       ESP Web Tools manifests (version + parts/offsets)
firmware/<variant>/            bootloader.bin, partitions.bin, boot_app0.bin, app.bin
assets/esp-web-tools/          vendored ESP Web Tools 10.5.2 (no CDN dependency)
tools/build-firmware.sh        rebuild all images from an MBusino tag
```

## Rebuilding the firmware images

Requirements: `arduino-cli`, ESP32 Arduino Core **3.3.7**, the libraries listed in the MBusino README,
and a checkout of the MBusino repo.

```bash
tools/build-firmware.sh <path-to-MBusino-repo> <tag> <version>
# e.g. tools/build-firmware.sh ~/MBusino v1.3.4 1.3.4
```

The script builds each sketch with `PartitionScheme=no_ota` as the size gate and
`--build-property build.partitions=min_spiffs`, verifies the generated partition table,
and copies the four flash parts plus the manifests into this repository.

## Credits

Firmware: [MBusino](https://github.com/Zeppelin500/MBusino) (GPL-3.0).
Flashing UI: [ESP Web Tools](https://github.com/esphome/esp-web-tools) (MIT), vendored under `assets/esp-web-tools/`.
