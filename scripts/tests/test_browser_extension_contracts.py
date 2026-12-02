"""Contracts for the Chromium port: manifest, mirrored sources, native host.

The Chromium extension reuses the Safari picker and background service worker
verbatim, and the native host reuses Shared/RemoteImageHostPolicy.swift. Those
sharing decisions are only safe if drift fails the build, which is what this
module checks. Behaviour itself is executed by
scripts/tests/native_host_runtime_test.py and the two Node harnesses.
"""

from __future__ import annotations

import base64
import importlib.util
import json
import re
import shutil
import subprocess
import sys
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
SAFARI_RESOURCES = REPO_ROOT / "ImageGallerySafariExtension" / "Resources"
CHROMIUM_EXTENSION = REPO_ROOT / "BrowserExtensions" / "Chrome"
HOST_DIR = REPO_ROOT / "NativeHost" / "ChromeNativeHost"
SHARED_POLICY = REPO_ROOT / "Shared" / "RemoteImageHostPolicy.swift"
INSTALLER = REPO_ROOT / "scripts" / "install-chrome-native-host.py"
SYNC_SCRIPT = REPO_ROOT / "scripts" / "sync-browser-extensions.sh"
BUILD_SCRIPT = REPO_ROOT / "scripts" / "build-native-host.sh"
SAFARI_HANDLER = REPO_ROOT / "ImageGallerySafariExtension" / "SafariWebExtensionHandler.swift"
URL_ROUTE = REPO_ROOT / "ImageGallery" / "App" / "AppDelegate+URLScheme.swift"

SHARED_FILES = ["background.js", "picker.js", "picker.css", "popup.html", "popup.css", "popup.js", "scanner.js"]


def quoted_strings(fragment: str) -> list[str]:
    return re.findall(r'"([^"]+)"', fragment)


def png_size(path: Path) -> tuple[int, int]:
    """Reads width and height straight out of IHDR.

    The extension ships raster icons because Chromium does not accept SVG for
    them, and a wrong-sized icon fails silently — the toolbar just shows a
    generic mark — so the declared and actual sizes are compared here.
    """
    header = path.read_bytes()[:24]
    if header[:8] != b"\x89PNG\r\n\x1a\n" or header[12:16] != b"IHDR":
        raise ValueError(f"{path} is not a PNG")
    return int.from_bytes(header[16:20], "big"), int.from_bytes(header[20:24], "big")


def load_installer():
    spec = importlib.util.spec_from_file_location("install_chrome_native_host", INSTALLER)
    assert spec is not None and spec.loader is not None
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


class ChromiumManifestTests(unittest.TestCase):
    def setUp(self) -> None:
        self.manifest = json.loads((CHROMIUM_EXTENSION / "manifest.json").read_text(encoding="utf-8"))
        self.safari = json.loads((SAFARI_RESOURCES / "manifest.json").read_text(encoding="utf-8"))

    def test_declares_a_service_worker_and_the_same_permissions(self) -> None:
        self.assertEqual(self.manifest["manifest_version"], 3)
        self.assertEqual(self.manifest["background"], {"service_worker": "background.js"})
        self.assertEqual(set(self.manifest["permissions"]), set(self.safari["permissions"]))
        self.assertIn("action", self.manifest)

    def test_keeps_the_permission_set_minimal(self) -> None:
        # Page injection stays gesture-scoped: no host permissions, no
        # install-time content scripts, no optional wildcard.
        self.assertNotIn("host_permissions", self.manifest)
        self.assertNotIn("optional_host_permissions", self.manifest)
        self.assertNotIn("content_scripts", self.manifest)
        self.assertNotIn("<all_urls>", json.dumps(self.manifest))

    def test_pins_a_public_key_so_the_id_survives_a_move(self) -> None:
        # Without a key an unpacked extension is identified by its absolute
        # path, so every rebuild into a new DerivedData folder — or any drag of
        # the app — produced a new ID and silently invalidated the
        # `allowed_origins` already written into each browser's host manifest.
        # The key pins identity to the extension, not to its address on disk.
        key = self.manifest.get("key")
        self.assertIsInstance(key, str)
        # base64 SPKI DER always starts with a SEQUENCE tag.
        self.assertEqual(base64.b64decode(key, validate=True)[:1], b"\x30")

    def test_the_pinned_key_yields_the_registered_extension_id(self) -> None:
        # Golden value, also asserted by ImageGalleryTests so the app and this
        # installer cannot derive different IDs from the same key.
        self.assertEqual(
            load_installer().extension_id_for_key(self.manifest["key"]),
            "hfmapfigicjgmgaahobaiipdmlcdipfl",
        )

    def test_has_no_unresolved_locale_placeholders(self) -> None:
        for key in ("name", "description"):
            with self.subTest(key=key):
                self.assertNotIn("__MSG_", self.manifest[key])

    def test_states_a_minimum_chromium_version(self) -> None:
        version = self.manifest["minimum_chrome_version"]
        self.assertTrue(version.isdigit(), version)
        # The scripting API and MV3 service workers both require 88 or newer.
        self.assertGreaterEqual(int(version), 88)

    def test_popup_is_shared_by_both_browsers(self) -> None:
        # Releases can advance independently when behavior differs by browser.
        self.assertEqual(self.safari["action"].get("default_popup"), "popup.html")
        self.assertEqual(self.manifest["action"].get("default_popup"), "popup.html")


class ExtensionIconTests(unittest.TestCase):
    def setUp(self) -> None:
        self.manifest = json.loads((CHROMIUM_EXTENSION / "manifest.json").read_text(encoding="utf-8"))

    def test_declares_icons_for_the_toolbar_and_the_management_card(self) -> None:
        # Without `icons` Chromium renders a generic puzzle piece in the
        # toolbar and on the management card, which reads as "unfinished
        # extension" rather than "saved images".
        self.assertEqual(sorted(self.manifest["icons"]), ["128", "16", "32", "48"])
        self.assertIn("default_icon", self.manifest["action"])

    def test_every_declared_icon_exists_at_its_declared_size(self) -> None:
        declared = {**self.manifest["icons"], **self.manifest["action"]["default_icon"]}
        for size, relative in declared.items():
            with self.subTest(size=size):
                self.assertEqual(png_size(CHROMIUM_EXTENSION / relative), (int(size), int(size)))

    def test_icons_come_from_the_app_icon(self) -> None:
        # Two sources of truth for the same mark would drift; these three are
        # byte copies of the appiconset and 48 is the only resampled one.
        source = REPO_ROOT / "ImageGallery" / "Assets.xcassets" / "AppIcon.appiconset"
        for app_icon, generated in (
            ("AppIcon-16.png", "icon-16.png"),
            ("AppIcon-32.png", "icon-32.png"),
            ("AppIcon-128.png", "icon-128.png"),
        ):
            with self.subTest(icon=generated):
                self.assertEqual(
                    (source / app_icon).read_bytes(),
                    (CHROMIUM_EXTENSION / "icons" / generated).read_bytes(),
                )


class MirroredSourceTests(unittest.TestCase):
    def test_shared_files_are_byte_identical_to_the_safari_sources(self) -> None:
        for name in SHARED_FILES:
            with self.subTest(name=name):
                source = (SAFARI_RESOURCES / name).read_bytes()
                mirror = (CHROMIUM_EXTENSION / name).read_bytes()
                self.assertEqual(
                    source,
                    mirror,
                    f"{name} drifted; run scripts/sync-browser-extensions.sh",
                )

    def test_the_sync_script_covers_exactly_the_mirrored_files(self) -> None:
        script = SYNC_SCRIPT.read_text(encoding="utf-8")
        declaration = re.search(r"SHARED_FILES=\(([^)]*)\)", script)
        self.assertIsNotNone(declaration)
        self.assertEqual(sorted(quoted_strings(declaration.group(1))), sorted(SHARED_FILES))
        self.assertIn("BrowserExtensions/Chrome", script.replace("$ROOT/", ""))

    def test_background_resolves_a_single_namespace(self) -> None:
        background = (CHROMIUM_EXTENSION / "background.js").read_text(encoding="utf-8")
        self.assertIn('typeof browser !== "undefined" ? browser : globalThis.chrome', background)
        # No call may bypass the resolved namespace.
        self.assertIsNone(re.search(r"\bbrowser\.(runtime|action|contextMenus|scripting)\b", background))
        self.assertIsNone(re.search(r"\bchrome\.(runtime|action|contextMenus|scripting)\b", background))

    def test_picker_resolves_a_single_namespace(self) -> None:
        picker = (CHROMIUM_EXTENSION / "picker.js").read_text(encoding="utf-8")
        self.assertIn('typeof browser !== "undefined" ? browser : globalThis.chrome', picker)
        self.assertIsNone(re.search(r"\bbrowser\.(runtime|i18n)\b", picker))
        self.assertIsNone(re.search(r"\bchrome\.(runtime|i18n)\b", picker))

    def test_reuses_one_host_process_for_the_whole_batch(self) -> None:
        background = (CHROMIUM_EXTENSION / "background.js").read_text(encoding="utf-8")
        # `sendNativeMessage` starts one process per call, so a full selection
        # paid one launch per image. The port carries the batch instead, and the
        # per-message call stays as the fallback for browsers without ports.
        self.assertIn("api.runtime.connectNative", background)
        self.assertIn("api.runtime.sendNativeMessage", background)
        self.assertIn("port?.close()", background)
        self.assertIn("nativeReplyDeadline", background)

    def test_message_reply_uses_the_form_every_chromium_supports(self) -> None:
        # A listener that returns a Promise is only honoured by recent builds;
        # the picker reads the reply to distinguish a policy rejection from a
        # missing app, so the callback form is required for the version floor in
        # manifest.json to mean anything.
        background = (CHROMIUM_EXTENSION / "background.js").read_text(encoding="utf-8")
        listener = re.search(r"api\.runtime\.onMessage\.addListener\((.*?)\n\}\);", background, re.S)
        self.assertIsNotNone(listener)
        self.assertIn("sendResponse", listener.group(1))
        self.assertIn("return true;", listener.group(1))
        self.assertIsNone(re.search(r"return sendImageURLs\(", listener.group(1)))

        picker = (CHROMIUM_EXTENSION / "picker.js").read_text(encoding="utf-8")
        self.assertIn("api.runtime.sendMessage(message, finish)", picker)


class NativeHostSourceTests(unittest.TestCase):
    def setUp(self) -> None:
        self.sources = "\n".join(
            (HOST_DIR / name).read_text(encoding="utf-8")
            for name in ("main.swift", "WebImportMessageHandler.swift", "NativeMessageFraming.swift")
        )

    def test_accepts_exactly_the_keys_the_app_accepts(self) -> None:
        host_keys = re.search(r"allowedKeys: Set<String> = \[(.*?)\]", self.sources, re.S)
        safari_key_sets = re.findall(r"isSubset\(of: \[(.*?)\]\)", SAFARI_HANDLER.read_text(encoding="utf-8"), re.S)
        app_keys = re.search(
            r"let allowedKeys: Set<String> = \[(.*?)\]",
            URL_ROUTE.read_text(encoding="utf-8"),
            re.S,
        )
        self.assertIsNotNone(host_keys)
        self.assertTrue(safari_key_sets)
        self.assertIsNotNone(app_keys)
        expected = sorted(quoted_strings(app_keys.group(1)))
        self.assertIn(expected, [sorted(quoted_strings(keys)) for keys in safari_key_sets])
        self.assertEqual(sorted(quoted_strings(host_keys.group(1))), expected)

    def test_reuses_the_shared_host_policy(self) -> None:
        self.assertIn("RemoteImageHostPolicy.isAllowed", self.sources)
        self.assertIn("RemoteImageHostPolicy.maximumURLLength", self.sources)
        # A second copy of the blocklist is exactly the drift this file prevents.
        for host in ("localhost", "metadata.google.internal", "instance-data"):
            with self.subTest(host=host):
                self.assertNotIn(host, self.sources)

    def test_cannot_download_anything(self) -> None:
        for token in ("URLSession", "URLRequest", "dataTask", "fetch("):
            with self.subTest(token=token):
                self.assertNotIn(token, self.sources)

    def test_hands_over_the_existing_url_route(self) -> None:
        self.assertIn('components.scheme = "imagegallery"', self.sources)
        self.assertIn('components.host = "web-import"', self.sources)
        self.assertIn("NSWorkspace.shared.open", self.sources)

    def test_stays_a_plain_stdio_tool(self) -> None:
        # No Safari-only framework, no listener, no privileged helper.
        self.assertNotIn("SafariServices", self.sources)
        self.assertNotIn("NWListener", self.sources)
        self.assertNotIn("SFSafariApplication", self.sources)

    def test_framing_matches_the_documented_protocol(self) -> None:
        framing = (HOST_DIR / "NativeMessageFraming.swift").read_text(encoding="utf-8")
        self.assertIn("static let lengthPrefixSize = 4", framing)
        self.assertIn("maximumInboundLength", framing)
        self.assertIn("maximumOutboundLength", framing)
        # Explicit little-endian assembly rather than aliasing host memory.
        for shift in ("<< 8", "<< 16", "<< 24"):
            with self.subTest(shift=shift):
                self.assertIn(shift, framing)

    def test_bounds_the_work_of_a_long_lived_port(self) -> None:
        main = (HOST_DIR / "main.swift").read_text(encoding="utf-8")
        self.assertIn("maximumMessagesPerProcess", main)
        self.assertIn("exit(0)", main)

    def test_a_full_batch_fits_inside_one_host_process(self) -> None:
        # The port now carries the whole batch through a single process, so the
        # extension's cap has to stay within the host's own bound; exceeding it
        # would truncate a selection mid-way with no error to report.
        background = (CHROMIUM_EXTENSION / "background.js").read_text(encoding="utf-8")
        main = (HOST_DIR / "main.swift").read_text(encoding="utf-8")
        batch = re.search(r"const maximumBatchSize = (\d+);", background)
        limit = re.search(r"let maximumMessagesPerProcess = (\d+)", main)
        self.assertIsNotNone(batch)
        self.assertIsNotNone(limit)
        self.assertLessEqual(int(batch.group(1)), int(limit.group(1)))

    def test_build_script_compiles_the_same_sources(self) -> None:
        script = BUILD_SCRIPT.read_text(encoding="utf-8")
        for name in ("RemoteImageHostPolicy.swift", "NativeMessageFraming.swift", "WebImportMessageHandler.swift", "main.swift"):
            with self.subTest(name=name):
                self.assertIn(name, script)
        self.assertNotIn("xcodebuild", script)


class NativeHostInstallationTests(unittest.TestCase):
    def setUp(self) -> None:
        self.installer = load_installer()

    def test_reads_the_host_name_from_the_extension(self) -> None:
        background = (CHROMIUM_EXTENSION / "background.js").read_text(encoding="utf-8")
        name = re.search(r'const chromiumNativeHost = "([^"]+)"', background)
        self.assertIsNotNone(name)
        self.assertEqual(self.installer.host_name(), name.group(1))
        self.assertRegex(name.group(1), r"^[a-z0-9_]+(?:\.[a-z0-9_]+)+$")

    def test_derives_the_documented_extension_id(self) -> None:
        # Golden value produced independently with:
        # printf '/tmp/example-extension' | openssl dgst -sha256 -binary |
        #   xxd -p -c 64 | cut -c1-32 | tr 0-9a-f a-p
        self.assertEqual(
            self.installer.extension_id_for_path(Path("/tmp/example-extension")),
            "jbbaimdpleknejhajmecgbfeekoffpij",
        )

    def test_extension_ids_are_stable_and_alphabetical(self) -> None:
        first = self.installer.extension_id_for_path(Path("/tmp/example-extension"))
        self.assertEqual(first, self.installer.extension_id_for_path(Path("/tmp/example-extension")))
        self.assertRegex(first, r"^[a-p]{32}$")
        self.assertNotEqual(first, self.installer.extension_id_for_path(Path("/tmp/other-extension")))

    def test_a_keyed_identity_ignores_the_install_path(self) -> None:
        # The property that matters: whatever folder the app ends up in, the ID
        # the browser reports is the one already written to every host
        # manifest. Path derivation is kept only for extensions without a key.
        key = json.loads((CHROMIUM_EXTENSION / "manifest.json").read_text(encoding="utf-8"))["key"]
        keyed = self.installer.extension_id_for_key(key)
        self.assertRegex(keyed, r"^[a-p]{32}$")
        self.assertEqual(keyed, self.installer.extension_id_for_key(key))
        for path in (CHROMIUM_EXTENSION, Path("/tmp/ImageGallery.app/Contents/Resources/Chrome")):
            with self.subTest(path=str(path)):
                self.assertNotEqual(keyed, self.installer.extension_id_for_path(path))

    @unittest.skipUnless(shutil.which("openssl") and shutil.which("xxd"), "needs openssl and xxd")
    def test_agrees_with_openssl_on_the_repository_path(self) -> None:
        path = str(CHROMIUM_EXTENSION.resolve())
        digest = subprocess.run(
            ["openssl", "dgst", "-sha256", "-binary"],
            input=path.encode("utf-8"),
            capture_output=True,
            check=True,
        ).stdout
        expected = "".join(chr(ord("a") + int(digit, 16)) for digit in digest.hex()[:32])
        self.assertEqual(self.installer.extension_id_for_path(CHROMIUM_EXTENSION.resolve()), expected)

    def test_writes_a_host_manifest_chromium_accepts(self) -> None:
        manifest = self.installer.host_manifest(
            "com.iridescent.ImageGallery.WebCollectionExtension",
            Path("/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost"),
            ["a" * 32],
        )
        self.assertEqual(manifest["type"], "stdio")
        self.assertTrue(manifest["path"].startswith("/"))
        self.assertEqual(manifest["allowed_origins"], ["chrome-extension://" + "a" * 32 + "/"])
        self.assertEqual(set(manifest), {"name", "description", "path", "type", "allowed_origins"})

    def test_admits_a_store_identity_alongside_the_derived_one(self) -> None:
        # Chromium keeps one host registration per browser, so the store build
        # and an unpacked build of the same extension share it. Both ids must be
        # enumerated; a manifest listing only the local one answers
        # `hostForbidden` to every store install.
        manifest = self.installer.host_manifest(
            "com.iridescent.ImageGallery.WebCollectionExtension",
            Path("/Applications/ImageGallery.app/Contents/Helpers/ImageGalleryNativeHost"),
            ["a" * 32, "b" * 32],
        )
        self.assertEqual(
            manifest["allowed_origins"],
            ["chrome-extension://" + "a" * 32 + "/", "chrome-extension://" + "b" * 32 + "/"],
        )
        # Still never a wildcard: every entry stays one fully-qualified origin.
        for origin in manifest["allowed_origins"]:
            with self.subTest(origin=origin):
                self.assertTrue(origin.startswith("chrome-extension://"))
                self.assertTrue(origin.endswith("/"))

    def test_store_identity_matches_the_app(self) -> None:
        # Two implementations write this manifest; a store id filled into one
        # side only would make the app and the script disagree about who may
        # drive the host.
        swift = (
            REPO_ROOT / "ImageGallery" / "Features" / "BrowserExtension" / "ChromiumHostInstaller.swift"
        ).read_text(encoding="utf-8")
        declared = re.search(r"static let storeIdentifier: String\? = (nil|\"([a-p]{32})\")", swift)
        self.assertIsNotNone(declared, "cannot find ChromiumHostManifest.storeIdentifier")
        expected = None if declared.group(1) == "nil" else declared.group(2)
        self.assertEqual(self.installer.STORE_EXTENSION_ID, expected)

    def test_registers_every_supported_browser_under_its_own_folder(self) -> None:
        paths = self.installer.manifest_paths(["chrome", "edge", "brave", "chromium"])
        self.assertEqual(len(paths), 4)
        for path in paths:
            with self.subTest(path=str(path)):
                self.assertEqual(path.name, self.installer.host_name() + ".json")
                self.assertEqual(path.parent.name, "NativeMessagingHosts")
                self.assertTrue(str(path).startswith(str(Path.home())))


class NativeHostRuntimeTests(unittest.TestCase):
    """Executes the host; static checks cannot verify framing or validation."""

    # The stub is built with `xcrun swiftc`, so this only has evidence to offer
    # on a macOS runner. The ubuntu static-analysis job still runs every other
    # contract check in this module; skipping here keeps the job honest instead
    # of red on every push for a toolchain the runner does not have.
    @unittest.skipUnless(
        sys.platform == "darwin" and shutil.which("xcrun"),
        "native host stub needs the macOS Swift toolchain (xcrun swiftc)",
    )
    def test_protocol_and_validation_matrix_passes(self) -> None:
        script = Path(__file__).with_name("native_host_runtime_test.py")
        result = subprocess.run(
            ["python3", str(script)],
            capture_output=True,
            text=True,
            timeout=300,
        )
        self.assertEqual(
            result.returncode,
            0,
            msg=f"native host test failed:\n{result.stdout}\n{result.stderr}",
        )
        self.assertIn("native host checks passed", result.stdout)


class StorePackagingTests(unittest.TestCase):
    """An upload is only as correct as the folder it is built from."""

    def test_the_shipped_extension_passes_the_store_checks(self) -> None:
        # Guards the four rejections that only surface after a review cycle: a
        # manifest outside the archive root, a non-MV3 manifest, an icon that is
        # not the size it declares, and a missing `key` — which would change the
        # extension ID at upload time and strand every host manifest.
        script = REPO_ROOT / "scripts" / "package-chrome-extension.sh"
        self.assertTrue(script.exists(), "missing scripts/package-chrome-extension.sh")
        result = subprocess.run(
            ["/bin/bash", str(script), "--verify"],
            capture_output=True,
            text=True,
            timeout=120,
        )
        self.assertEqual(
            result.returncode,
            0,
            msg=f"store packaging check failed:\n{result.stdout}\n{result.stderr}",
        )
        self.assertIn("verified", result.stdout)


if __name__ == "__main__":
    unittest.main()
