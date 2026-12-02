#!/usr/bin/env python3
"""Assemble the Pages site: copy firmware from GitHub releases into dist/.

Releases are the single source of truth for the binaries. For every release
with a complete set of assets, the .bin files are downloaded into
dist/firmware/<tag>/ and a versions.json index is written for the page.
"""

import json
import os
import subprocess
import sys
from pathlib import Path

VARIANTS = ["nano", "nano5s", "mbusino", "mbusino5s"]
SUFFIXES = ["app", "bootloader", "partitions", "boot_app0"]
MAX_VERSIONS = int(os.environ.get("MAX_VERSIONS", "8"))
REPO = os.environ.get("GITHUB_REPOSITORY") or "ZeppelinsBot/MBusino-Flasher"
DIST = Path("dist")


def gh(*args: str) -> str:
    return subprocess.check_output(["gh", *args], text=True)


def main() -> int:
    releases = json.loads(gh("api", f"repos/{REPO}/releases?per_page=50"))
    versions = []

    for release in releases:
        if release.get("draft") or release.get("prerelease"):
            continue
        assets = {asset["name"] for asset in release.get("assets", [])}
        if not all(f"{v}-{s}.bin" in assets for v in VARIANTS for s in SUFFIXES):
            print(f"skip {release['tag_name']}: incomplete assets", file=sys.stderr)
            continue

        tag = release["tag_name"]
        target = DIST / "firmware" / tag
        target.mkdir(parents=True, exist_ok=True)
        gh("release", "download", tag, "-R", REPO, "-D", str(target), "-p", "*.bin")
        versions.append({
            "tag": tag,
            "name": tag[1:] if tag.startswith("v") else tag,
            "published": release.get("published_at"),
            "base": f"firmware/{tag}",
        })
        if len(versions) >= MAX_VERSIONS:
            break

    if not versions:
        print("No complete firmware release found", file=sys.stderr)
        return 1

    index = {
        "latest": versions[0]["tag"],
        "versions": versions,
    }
    (DIST / "versions.json").write_text(json.dumps(index, indent=2) + "\n")
    print(f"{len(versions)} version(s), latest {index['latest']}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
