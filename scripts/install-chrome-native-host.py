#!/usr/bin/env python3
"""Install the ImageGallery native messaging host for Chromium browsers.

Chromium looks for a *host manifest* in a per-browser folder and refuses to
start the host unless the calling extension's origin is listed in
`allowed_origins`. Both facts live here so the two halves cannot fall out of
sync: the host name is read from the extension's own background script, and the
extension ID is derived from the extension folder exactly the way Chromium
derives it for an unpacked extension.

Usage:
    scripts/install-chrome-native-host.py                 # build + install (Chrome)
    scripts/install-chrome-native-host.py --browser all
    scripts/install-chrome-native-host.py --dry-run
    scripts/install-chrome-native-host.py --uninstall
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
EXTENSION_DIR = ROOT / "BrowserExtensions" / "Chrome"
BACKGROUND = EXTENSION_DIR / "background.js"
BUILD_SCRIPT = ROOT / "scripts" / "build-native-host.sh"
DEFAULT_BINARY = ROOT / "build" / "NativeHost" / "ImageGalleryNativeHost"

# Chromium keeps host manifests per browser, not per profile.
BROWSER_DIRECTORIES = {
    "chrome": "Google/Chrome",
    "chrome-beta": "Google/Chrome Beta",
    "chrome-canary": "Google/Chrome Canary",
    "chromium": "Chromium",
    "edge": "Microsoft Edge",
    "brave": "BraveSoftware/Brave-Browser",
}
DEFAULT_BROWSERS = ["chrome"]

EXTENSION_ID_PATTERN = re.compile(r"^[a-p]{32}$")
HOST_NAME_PATTERN = re.compile(r'^const nativeHost = "([^"]+)";$', re.M)


def host_name() -> str:
    """Read the single host name used by the extension and this installer."""
    match = HOST_NAME_PATTERN.search(BACKGROUND.read_text(encoding="utf-8"))
    if match is None:
        raise SystemExit(f"cannot find the nativeHost constant in {BACKGROUND}")
    return match.group(1)


def extension_id_for_path(path: Path) -> str:
    """Reproduce Chromium's unpacked-extension ID.

    Chromium hashes the absolute path bytes with SHA-256, keeps the first 32 hex
    digits and maps every nibble 0-f onto a-p, so an ID can never look like an
    IP address. The ID therefore changes if the folder moves, which is why
    --extension-id is offered for a fixed install location.
    """
    digest = hashlib.sha256(str(path).encode("utf-8")).hexdigest()[:32]
    return "".join(chr(ord("a") + int(digit, 16)) for digit in digest)


def host_manifest(name: str, binary: Path, extension_id: str) -> dict:
    return {
        "name": name,
        "description": (
            "Hands ImageGallery web image collection requests from the browser "
            "extension to the ImageGallery app."
        ),
        "path": str(binary),
        "type": "stdio",
        "allowed_origins": [f"chrome-extension://{extension_id}/"],
    }


def manifest_paths(browsers: list[str]) -> list[Path]:
    support = Path.home() / "Library" / "Application Support"
    return [
        support / BROWSER_DIRECTORIES[key] / "NativeMessagingHosts" / f"{host_name()}.json"
        for key in browsers
    ]


def build_binary() -> Path:
    print(f"building {DEFAULT_BINARY.name} …")
    subprocess.run([str(BUILD_SCRIPT)], check=True)
    return DEFAULT_BINARY


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument(
        "--browser",
        action="append",
        choices=sorted(BROWSER_DIRECTORIES) + ["all"],
        help="browser to register (repeatable). Defaults to chrome.",
    )
    parser.add_argument("--extension-id", help="override the derived unpacked-extension ID")
    parser.add_argument("--binary", type=Path, help="host executable to register")
    parser.add_argument("--no-build", action="store_true", help="reuse an existing binary")
    parser.add_argument("--dry-run", action="store_true", help="print what would be written")
    parser.add_argument("--uninstall", action="store_true", help="remove the host manifests")
    args = parser.parse_args(argv)

    browsers = args.browser or DEFAULT_BROWSERS
    if "all" in browsers:
        browsers = sorted(BROWSER_DIRECTORIES)

    name = host_name()
    extension_id = (args.extension_id or extension_id_for_path(EXTENSION_DIR)).lower()
    if not EXTENSION_ID_PATTERN.match(extension_id):
        raise SystemExit(f"not a valid extension ID: {extension_id}")

    targets = manifest_paths(browsers)

    if args.uninstall:
        for target in targets:
            if args.dry_run:
                print(f"would remove {target}")
            elif target.exists():
                target.unlink()
                print(f"removed {target}")
            else:
                print(f"not installed: {target}")
        return 0

    binary = args.binary or (DEFAULT_BINARY if args.no_build else build_binary())
    if not binary.exists():
        raise SystemExit(f"native host not found: {binary}")
    if not os.access(binary, os.X_OK):
        raise SystemExit(f"native host is not executable: {binary}")
    binary = binary.resolve()

    manifest = host_manifest(name, binary, extension_id)
    body = json.dumps(manifest, indent=2, ensure_ascii=False) + "\n"

    print(f"extension id : {extension_id}")
    print(f"  (derived from {EXTENSION_DIR} — confirm it on chrome://extensions)")
    print(f"host binary  : {binary}")

    for target in targets:
        if args.dry_run:
            print(f"would write {target}")
            print(body, end="")
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        target.write_text(body, encoding="utf-8")
        print(f"wrote {target}")

    print("\nNext: load BrowserExtensions/Chrome as an unpacked extension, then reload it.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
