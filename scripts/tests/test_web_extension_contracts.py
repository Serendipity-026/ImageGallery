from __future__ import annotations

import json
import re
import subprocess
import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
EXTENSION = REPO_ROOT / "ImageGallerySafariExtension" / "Resources"
SHARED_POLICY = REPO_ROOT / "Shared" / "RemoteImageHostPolicy.swift"
HANDLER = REPO_ROOT / "ImageGallerySafariExtension" / "SafariWebExtensionHandler.swift"
URL_ROUTE = REPO_ROOT / "ImageGallery" / "App" / "AppDelegate+URLScheme.swift"
IMPORT_VM = (
    REPO_ROOT
    / "ImageGallery"
    / "Presentation"
    / "ViewModels"
    / "Import"
    / "Web"
    / "ImportWebCoordinator.swift"
)


def swift_string_collection(source: str, name: str) -> list[str]:
    declaration = re.search(rf"static let {name}: [^=]+ = \[(.*?)\]", source, re.S)
    assert declaration is not None, f"{name} declaration not found"
    return re.findall(r'"([^"]+)"', declaration.group(1))


def swift_method_body(source: str, signature: str) -> str:
    """Return the body of a method up to the next top-level member declaration."""
    start = source.index(signature)
    tail = source[start + len(signature):]
    next_member = re.search(r"\n    (?:private )?func |\n    /// ", tail)
    return tail[:next_member.start()] if next_member else tail


class WebExtensionManifestTests(unittest.TestCase):
    def test_phase_one_uses_minimum_permissions(self) -> None:
        manifest = json.loads((EXTENSION / "manifest.json").read_text(encoding="utf-8"))

        self.assertEqual(manifest["manifest_version"], 3)
        self.assertEqual(
            set(manifest["permissions"]),
            {"contextMenus", "nativeMessaging", "activeTab", "scripting"},
        )
        self.assertIn("action", manifest)
        self.assertNotIn("host_permissions", manifest)


class WebExtensionScriptTests(unittest.TestCase):
    def setUp(self) -> None:
        self.background = (EXTENSION / "background.js").read_text(encoding="utf-8")
        self.picker = (EXTENSION / "picker.js").read_text(encoding="utf-8")

    def test_background_relays_batched_urls_without_arbitrary_fetch(self) -> None:
        for token in (
            "api.action.onClicked",
            "scripting.executeScript",
            "scripting.insertCSS",
            "api.runtime.sendNativeMessage",
            "batchID",
            "maximumBatchSize",
        ):
            with self.subTest(token=token):
                self.assertIn(token, self.background)
        self.assertNotIn("fetch(", self.background)
        # Safari and Chromium publish different globals; the script must resolve
        # one namespace instead of hardcoding either of them.
        self.assertIn('typeof browser !== "undefined" ? browser : globalThis.chrome', self.background)

    def test_picker_selects_images_without_page_network_access(self) -> None:
        for token in (
            "currentSrc",
            "data-src",
            "backgroundImage",
            "srcset",
            "shadowRoot",
            "contentDocument",
            "viewportRect",
            "aria-pressed",
            "Escape",
            "maximumImages",
            "api.runtime.sendMessage",
        ):
            with self.subTest(token=token):
                self.assertIn(token, self.picker)
        self.assertNotIn("innerHTML", self.picker)
        self.assertNotIn("fetch(", self.picker)
        self.assertNotIn("allFrames", self.picker)
        self.assertNotIn("frameIds", self.picker)

    def test_picker_explains_skipped_images_and_unsupported_sources(self) -> None:
        for token in (
            "parseCandidateURL",
            "skipped.notLoaded",
            "skipped.crossOriginFrame",
            "recordIssue",
            "ig-picker-info-panel",
            "为什么有些图片没显示",
            "封闭影子 DOM",
        ):
            with self.subTest(token=token):
                self.assertIn(token, self.picker)

    def test_background_reports_rejection_and_failure_counts(self) -> None:
        self.assertIn("const result = { sent: 0, rejected: 0, failed: 0 };", self.background)
        self.assertIn("result.rejected += 1", self.background)
        # Delivery is proven by the host's `accepted` flag plus `opened`: the
        # "open" button reports acceptance with opened=false.
        self.assertIn("if (response?.accepted === true && response?.opened !== false)", self.background)
        self.assertIn('result.reason = response?.opened === false ? "open-failed"', self.background)
        # A transport failure carries a reason and stops the loop; silently
        # looping on would spend one process launch per remaining image.
        self.assertIn("result.reason = transportFailureReason(error)", self.background)
        self.assertIn("此页面不支持图片选择", self.background)

    def test_srcset_with_embedded_data_is_ignored(self) -> None:
        # A data: URI carries its own commas, so splitting srcset on commas
        # would fabricate candidate addresses from base64 fragments.
        self.assertIn('srcset.includes("data:")', self.picker)
        self.assertNotIn('parts[0].startsWith("data:")', self.picker)

    def test_scripts_localize_every_user_facing_string(self) -> None:
        for name, source in (("picker.js", self.picker), ("background.js", self.background)):
            with self.subTest(script=name):
                self.assertIn("function uiLanguage()", source)
                self.assertIn('"zh-Hant"', source)
                self.assertIn("navigator.language", source)

    def test_picker_keeps_injection_in_the_top_document(self) -> None:
        # Safari does not support allFrames/frameIds for insertCSS. The overlay
        # is injected once into the active tab; nested frames are read-only.
        self.assertIn("scripting.insertCSS", self.background)
        self.assertNotIn("allFrames", self.background)
        self.assertNotIn("frameIds", self.background)

    def test_js_host_policy_matches_the_shared_swift_policy(self) -> None:
        swift = SHARED_POLICY.read_text(encoding="utf-8")

        self.assertIn("static let maximumURLLength = 2_048", swift)
        self.assertIn("const maximumURLLength = 2048;", self.background)
        # Length must be measured on the percent-encoded href to match Swift's
        # absoluteString.utf8.count, not the raw UTF-16 input string.
        self.assertIn("if (url.href.length > maximumURLLength) return null;", self.background)
        for host in swift_string_collection(swift, "blockedHosts"):
            with self.subTest(host=host):
                self.assertIn(f'"{host}"', self.background)
        for suffix in swift_string_collection(swift, "blockedHostSuffixes"):
            with self.subTest(suffix=suffix):
                self.assertIn(f'"{suffix}"', self.background)


class NativeBatchRouteTests(unittest.TestCase):
    def test_handler_and_url_route_accept_only_documented_keys(self) -> None:
        handler = HANDLER.read_text(encoding="utf-8")
        route = URL_ROUTE.read_text(encoding="utf-8")

        self.assertIn('["imageURL", "pageURL", "batchId"]', handler)
        self.assertIn('["imageURL", "pageURL", "batchId"]', route)
        self.assertIn("UUID(uuidString: batchID)", handler)
        self.assertIn("WebImageImportBatch", route)

    def test_the_script_speaks_the_handler_key_names(self) -> None:
        """A key-name typo rejects the whole batch, and nothing reported it.

        `background.js` used to send `batchID` where every native handler reads
        `batchId`, so `WebImportMessageHandler` answered `unknown-key` to every
        multi-select send. `sendNativeMessage` resolves with that rejection
        instead of throwing, and the loop counted it as sent — the picker said
        "sent" while the app received nothing.

        The static token tests and the runtime harness both missed it because
        each side was only checked against itself; this test is the one place
        that reads both.
        """
        script = (EXTENSION / "background.js").read_text(encoding="utf-8")
        # The Safari handler inlines the list in its subset check while the
        # Chromium host names it, so pull the literal out of both the same way.
        def documented_keys(source: str) -> set[str]:
            match = re.search(r'\[("imageURL"[^\]]*)\]', source)
            self.assertIsNotNone(match, "documented key list not found")
            return set(re.findall(r'"([^"]+)"', match.group(1)))

        safari = documented_keys(HANDLER.read_text(encoding="utf-8"))
        chromium = documented_keys(
            (REPO_ROOT / "NativeHost" / "ChromeNativeHost" / "WebImportMessageHandler.swift")
            .read_text(encoding="utf-8")
        )

        self.assertEqual(safari, {"imageURL", "pageURL", "batchId"})
        self.assertEqual(chromium, safari)

        # The payload literal carries the host-facing key, and the picker-side
        # field keeps its own name, so only the colon form is forbidden.
        self.assertIn("batchId: message.batchID", script)
        self.assertNotIn("batchID:", script)
        self.assertIn("imageURL,", script)
        # Optional: sent only when the page exposes a routable address.
        self.assertIn("payload.pageURL", script)

    def test_a_null_page_url_is_omitted_not_sent(self) -> None:
        # The host rejects `pageURL: null` with `unsupported-page-url`, which
        # used to fail the entire right-click path on pages without a routable
        # address.
        script = (EXTENSION / "background.js").read_text(encoding="utf-8")
        self.assertNotIn("pageURL: null", script)
        self.assertNotIn("pageURL: normalizeRemoteURL", script)


class WebImportStateMachineTests(unittest.TestCase):
    def test_batch_import_guards_cancellation_and_replacement(self) -> None:
        source = IMPORT_VM.read_text(encoding="utf-8")
        entry = swift_method_body(
            source,
            "func importWebImages(_ requests: [WebImageImportRequest], sessionID: UUID = UUID()) {",
        )
        # The batch entry forwards to the batch runner, which delegates each
        # download to a guarded per-item helper.
        self.assertIn("await ImportWebCoordinator(model: model).runWebImageBatch(requests, operationID: operationID)", entry)
        batch = swift_method_body(source, "private func runWebImageBatch(")
        download = swift_method_body(source, "private func downloadWebBatchItem(")
        # A stale operation must never clear shared UI state or report failure
        # for a user cancellation. Mirror the single-image path's guards.
        for token in (
            "catch is CancellationError",
            "finishCancelledImport(operationID: operationID)",
            "guard model.isCurrentImportOperation(operationID) else {",
            "(error as? URLError)?.code == .cancelled",
        ):
            with self.subTest(token=token):
                self.assertIn(token, download)
        # The ownership guard must precede any shared-state mutation in the
        # generic catch branch and before the batch clears its session.
        guard = download.index("guard model.isCurrentImportOperation(operationID) else {")
        failure = download.index("return .failed(reason:")
        self.assertLess(guard, failure)
        batch_guard = batch.index("guard model.isCurrentImportOperation(operationID) else {")
        clear = batch.index("clearImportSessionContext()")
        self.assertLess(batch_guard, clear)


class WebExtensionRuntimeTests(unittest.TestCase):
    """Runs background.js in a sandbox to verify behavior, not just tokens."""

    def test_background_behavior_script_passes(self) -> None:
        script = Path(__file__).with_name("web_extension_runtime_test.mjs")
        result = subprocess.run(
            ["node", str(script)],
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual(
            result.returncode,
            0,
            msg=f"runtime test failed:\n{result.stdout}\n{result.stderr}",
        )
        self.assertIn("runtime checks passed", result.stdout)


class WebExtensionLocalizationTests(unittest.TestCase):
    """Executes the localization blocks to verify language resolution."""

    def test_localization_behavior_script_passes(self) -> None:
        script = Path(__file__).with_name("web_extension_i18n_test.mjs")
        result = subprocess.run(
            ["node", str(script)],
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual(
            result.returncode,
            0,
            msg=f"localization test failed:\n{result.stdout}\n{result.stderr}",
        )
        self.assertIn("localization checks passed", result.stdout)


class PickerOverlayTests(unittest.TestCase):
    """Runs picker.js against a DOM stub to verify the real overlay logic."""

    def test_picker_overlay_script_passes(self) -> None:
        script = Path(__file__).with_name("picker_dom_test.mjs")
        result = subprocess.run(
            ["node", str(script)],
            capture_output=True,
            text=True,
            timeout=60,
        )
        self.assertEqual(
            result.returncode,
            0,
            msg=f"picker overlay test failed:\n{result.stdout}\n{result.stderr}",
        )
        self.assertIn("picker checks passed", result.stdout)


if __name__ == "__main__":
    unittest.main()
