#!/usr/bin/env python3
"""Install the ImageGallery native messaging host for Chromium browsers.

Chromium looks for a *host manifest* in a per-browser folder and refuses to
start the host unless the calling extension's origin is listed in
`allowed_origins`. Both facts live here so the two halves cannot fall out of
sync: the host name is read from the extension's own background script, and the
extension ID is reproduced the way Chromium derives it — from the `key` the
manifest pins, or from the folder path for an extension that pins none.

Usage:
    scripts/install-chrome-native-host.py                 # build + install (Chrome)
    scripts/install-chrome-native-host.py --browser all
    scripts/install-chrome-native-host.py --dry-run
    scripts/install-chrome-native-host.py --uninstall
"""

from __future__ import annotations

import argparse
import base64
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
HOST_NAME_PATTERN = re.compile(r'^const chromiumNativeHost = "([^"]+)";$', re.M)

# Mirrors `ChromiumHostManifest.storeIdentifier` in
# ImageGallery/Features/BrowserExtension/ChromiumHostInstaller.swift. A store
# build keeps the `key` shipped in the package, so both identities are normally
# the same string and this stays empty. Set it only when the item's dashboard
# reports a different id, otherwise store installs get `hostForbidden` while
# everything looks correctly installed. A contract test keeps the two sides
# equal.
STORE_EXTENSION_ID: str | None = None


def host_name() -> str:
    """Read the single host name used by the extension and this installer."""
    match = HOST_NAME_PATTERN.search(BACKGROUND.read_text(encoding="utf-8"))
    if match is None:
        raise SystemExit(f"cannot find the nativeHost constant in {BACKGROUND}")
    return match.group(1)


def extension_id_for_path(path: Path) -> str:
    """Reproduce Chromium's ID for an unpacked extension without a `key`.

    Chromium hashes the absolute path bytes with SHA-256, keeps the first 32 hex
    digits and maps every nibble 0-f onto a-p, so an ID can never look like an
    IP address. Such an ID changes whenever the folder moves, which is exactly
    why the bundled manifest pins a key instead.
    """
    return identifier_for(hashlib.sha256(str(path).encode("utf-8")).digest())


def extension_id_for_key(key: str) -> str:
    """The ID Chromium derives from a manifest `key` (base64 SPKI DER).

    Keyed IDs follow the extension rather than its address on disk, so moving
    or rebuilding the app no longer invalidates `allowed_origins`.
    """
    return identifier_for(hashlib.sha256(base64.b64decode(key, validate=True)).digest())


def identifier_for(digest: bytes) -> str:
    return "".join(chr(ord("a") + int(digit, 16)) for digit in digest.hex()[:32])


def pinned_key() -> str | None:
    """The public key the extension manifest pins, if any."""
    manifest = json.loads((EXTENSION_DIR / "manifest.json").read_text(encoding="utf-8"))
    key = manifest.get("key")
    return key if isinstance(key, str) and key else None


def host_manifest(name: str, binary: Path, extension_ids: list[str]) -> dict:
    """The host manifest, admitting every extension id it is given.

    Chromium keeps one host registration per browser, so the store build and an
    unpacked build of the same extension have to share it. The list is always
    enumerated — never a wildcard, which would let any extension on the machine
    drive the host.
    """
    return {
        "name": name,
        "description": (
            "Hands ImageGallery web image collection requests from the browser "
            "extension to the ImageGallery app."
        ),
        "path": str(binary),
        "type": "stdio",
        "allowed_origins": [f"chrome-extension://{identifier}/" for identifier in extension_ids if identifier],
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
    parser.add_argument(
        "--store-extension-id",
        help="additional ID to admit alongside the derived one (the Web Store listing's ID)",
    )
    parser.add_argument("--binary", type=Path, help="host executable to register")
    parser.add_argument("--no-build", action="store_true", help="reuse an existing binary")
    parser.add_argument("--dry-run", action="store_true", help="print what would be written")
    parser.add_argument("--uninstall", action="store_true", help="remove the host manifests")
    args = parser.parse_args(argv)

    browsers = args.browser or DEFAULT_BROWSERS
    if "all" in browsers:
        browsers = sorted(BROWSER_DIRECTORIES)

    name = host_name()
    if args.extension_id:
        extension_id = args.extension_id.lower()
    elif (key := pinned_key()) is not None:
        extension_id = extension_id_for_key(key)
    else:
        extension_id = extension_id_for_path(EXTENSION_DIR)

    identifiers = [extension_id]
    store_identifier = (args.store_extension_id or STORE_EXTENSION_ID or "").lower()
    if store_identifier and store_identifier not in identifiers:
        identifiers.append(store_identifier)
    for candidate in identifiers:
        if not EXTENSION_ID_PATTERN.match(candidate):
            raise SystemExit(f"not a valid extension ID: {candidate}")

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

    manifest = host_manifest(name, binary, identifiers)
    body = json.dumps(manifest, indent=2, ensure_ascii=False) + "\n"

    print(f"extension id : {extension_id}")
    source = "the pinned key in manifest.json" if pinned_key() else f"the path of {EXTENSION_DIR}"
    print(f"  (derived from {source} — confirm it on chrome://extensions)")
    if len(identifiers) > 1:
        print(f"store id     : {identifiers[1]}")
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
