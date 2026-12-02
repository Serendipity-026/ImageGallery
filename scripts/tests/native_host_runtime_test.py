#!/usr/bin/env python3
"""Drives the Chromium native messaging host over real stdio frames.

`background.js` only ever hands the host two URLs and a batch identifier, so the
host is small — but it is the one component that decides whether a page can reach
the app, and it is compiled C-adjacent Swift that no string assertion can verify.
This test therefore compiles the protocol sources and executes them:

* a stub driver replaces the final `NSWorkspace.open` call, so the whole
  accept/reject matrix runs without launching ImageGallery;
* the real product binary is executed only for frames that must never open a
  URL — a clean end of stream, rejections, an oversized length prefix and a
  truncated frame — which exercises the shipped entry point without side effects.

Run: python3 scripts/tests/native_host_runtime_test.py
"""

from __future__ import annotations

import json
import os
import struct
import subprocess
import sys
import tempfile
from pathlib import Path
from urllib.parse import parse_qs, urlsplit

REPO_ROOT = Path(__file__).resolve().parents[2]
HOST_DIR = REPO_ROOT / "NativeHost" / "ChromeNativeHost"
PROTOCOL_SOURCES = [
    REPO_ROOT / "Shared" / "RemoteImageHostPolicy.swift",
    HOST_DIR / "NativeMessageFraming.swift",
    HOST_DIR / "WebImportMessageHandler.swift",
]

BATCH_ID = "11111111-2222-3333-4444-555555555555"

# Same sources, but the final LaunchServices call is stubbed to false: "accepted,
# not opened". Every other line the product binary runs is exercised here.
STUB_MAIN = """import Foundation

while true {
    let frame: Data?
    do {
        frame = try NativeMessageFraming.readFrame(from: .standardInput)
    } catch {
        FileHandle.standardError.write(Data("framing-error\\n".utf8))
        exit(2)
    }
    guard let payload = frame else { break }

    let outcome = WebImportMessageHandler.outcome(forJSON: payload)
    let opened: Bool? = outcome.destination == nil ? nil : false
    do {
        let data = try WebImportMessageHandler.responseData(for: outcome, opened: opened)
        FileHandle.standardOutput.write(try NativeMessageFraming.encodeFrame(data))
    } catch {
        exit(3)
    }
}
exit(0)
"""

failures = 0
passed = 0


def check(name, fn):
    global failures, passed
    try:
        fn()
        passed += 1
        print(f"  ok - {name}")
    except AssertionError as error:
        failures += 1
        print(f"  FAIL - {name}\n         {error}")
    except Exception as error:  # noqa: BLE001 - report, do not abort the matrix
        failures += 1
        print(f"  FAIL - {name}\n         {type(error).__name__}: {error}")


def frame(message) -> bytes:
    payload = json.dumps(message).encode("utf-8")
    return struct.pack("<I", len(payload)) + payload


def parse_frames(data: bytes) -> list[dict]:
    frames = []
    offset = 0
    while offset + 4 <= len(data):
        length = struct.unpack("<I", data[offset : offset + 4])[0]
        payload = data[offset + 4 : offset + 4 + length]
        assert len(payload) == length, "truncated response frame"
        frames.append(json.loads(payload))
        offset += 4 + length
    assert offset == len(data), f"{len(data) - offset} trailing bytes in response stream"
    return frames


def compile_stub() -> Path:
    workdir = Path(tempfile.mkdtemp(prefix="imagegallery-host-stub-"))
    driver = workdir / "main.swift"
    driver.write_text(STUB_MAIN, encoding="utf-8")
    binary = workdir / "host_stub"
    result = subprocess.run(
        ["xcrun", "swiftc", "-O", "-o", str(binary)]
        + [str(source) for source in PROTOCOL_SOURCES]
        + [str(driver)],
        capture_output=True,
        text=True,
        timeout=180,
    )
    assert result.returncode == 0, f"swiftc failed:\n{result.stderr}"
    return binary


def build_product() -> Path:
    out_dir = Path(tempfile.mkdtemp(prefix="imagegallery-host-product-"))
    env = {**os.environ, "NATIVE_HOST_OUTPUT_DIR": str(out_dir)}
    result = subprocess.run(
        [str(REPO_ROOT / "scripts" / "build-native-host.sh")],
        capture_output=True,
        text=True,
        timeout=180,
        env=env,
    )
    assert result.returncode == 0, f"build script failed:\n{result.stderr}"
    return out_dir / "ImageGalleryNativeHost"


def run(binary: Path, stdin: bytes) -> tuple[list[dict], int]:
    result = subprocess.run([str(binary)], input=stdin, capture_output=True, timeout=60)
    return parse_frames(result.stdout), result.returncode


def respond(binary: Path, message) -> dict:
    frames, code = run(binary, frame(message))
    assert code == 0, f"host exited {code}"
    assert len(frames) == 1, f"expected one reply, got {len(frames)}"
    return frames[0]


def accepted(payload: dict) -> dict:
    assert payload.get("accepted") is True, f"unexpected rejection: {payload}"
    # The stub never opens; the product binary passes the real NSWorkspace result.
    assert payload.get("opened") is False, f"stub must report opened=false: {payload}"
    assert set(payload) == {"accepted", "destination", "opened"}, payload
    return payload


def rejected(payload: dict, reason: str) -> None:
    assert payload.get("accepted") is False, f"unexpected acceptance: {payload}"
    assert payload.get("reason") == reason, f"expected {reason}, got {payload.get('reason')}"
    assert set(payload) == {"accepted", "reason"}, payload


def query_of(payload: dict) -> dict[str, list[str]]:
    parts = urlsplit(payload["destination"])
    assert parts.scheme == "imagegallery", payload
    assert parts.netloc == "web-import", payload
    return parse_qs(parts.query, keep_blank_values=True)


def long_url(extra: int) -> str:
    """A URL whose ASCII length is exactly 2048 + extra bytes."""
    prefix = "https://example.com/"
    suffix = ".jpg"
    return prefix + "a" * (2048 + extra - len(prefix) - len(suffix)) + suffix


def main() -> int:
    for source in PROTOCOL_SOURCES:
        if not source.exists():
            print(f"missing source: {source}", file=sys.stderr)
            return 2

    stub = compile_stub()
    product = build_product()

    print("message handling (stub driver)")

    def accepts_a_full_request():
        payload = accepted(
            respond(stub, {"imageURL": "https://cdn.example.com/a.jpg", "pageURL": "https://example.com/post", "batchId": BATCH_ID})
        )
        query = query_of(payload)
        assert query["imageURL"] == ["https://cdn.example.com/a.jpg"], query
        assert query["pageURL"] == ["https://example.com/post"], query
        assert query["batchId"] == [BATCH_ID], query

    def accepts_webpage_metadata():
        payload = accepted(respond(stub, {"type": "webpage", "pageURL": "https://example.com/post", "title": "网页标题", "coverURL": "https://cdn.example.com/cover.jpg"}))
        parts = urlsplit(payload["destination"])
        assert parts.netloc == "web-page-import"
        assert parse_qs(parts.query) == {"pageURL": ["https://example.com/post"], "title": ["网页标题"], "coverURL": ["https://cdn.example.com/cover.jpg"]}

    def rejects_webpage_unsafe_cover():
        rejected(respond(stub, {"type": "webpage", "pageURL": "https://example.com/", "title": "test", "coverURL": "http://localhost/private"}), "unsupported-image-url")

    def accepts_a_right_click_request():
        # The context menu sends no batch id; the app then confirms immediately.
        query = query_of(accepted(respond(stub, {"imageURL": "https://cdn.example.com/a.jpg"})))
        assert query == {"imageURL": ["https://cdn.example.com/a.jpg"]}, query

    def preserves_query_and_fragment():
        url = "https://cdn.example.com/a.jpg?w=1600&h=900#frag"
        query = query_of(accepted(respond(stub, {"imageURL": url, "pageURL": "https://example.com/p?x=1"})))
        assert query["imageURL"] == [url], query
        assert query["pageURL"] == ["https://example.com/p?x=1"], query

    def rejects_unknown_keys():
        rejected(
            respond(stub, {"imageURL": "https://cdn.example.com/a.jpg", "downloadNow": True}),
            "unknown-key",
        )

    def rejects_a_missing_image_url():
        rejected(respond(stub, {"pageURL": "https://example.com"}), "unsupported-image-url")

    def rejects_a_non_string_image_url():
        rejected(respond(stub, {"imageURL": {"href": "https://cdn.example.com/a.jpg"}}), "unsupported-image-url")

    for label, url in [
        ("HTTP", "http://cdn.example.com/a.jpg"),
        ("credentials", "https://user:secret@cdn.example.com/a.jpg"),
        ("non-default port", "https://cdn.example.com:8443/a.jpg"),
        ("IP literal", "https://93.184.216.34/a.jpg"),
        ("integer IP form", "https://2130706433/a.jpg"),
        ("blocked host", "https://localhost/a.jpg"),
        ("blocked suffix", "https://printer.internal/a.jpg"),
        ("file scheme", "file:///etc/passwd"),
        ("data URI", "data:image/png;base64,AAAA"),
    ]:
        def case(url=url):
            rejected(respond(stub, {"imageURL": url}), "unsupported-image-url")

        check(f"rejects an unsupported image URL ({label})", case)

    def rejects_an_oversized_image_url():
        rejected(respond(stub, {"imageURL": long_url(1)}), "unsupported-image-url")

    def accepts_a_url_at_the_length_limit():
        url = long_url(0)
        assert len(url) == 2048
        query = query_of(accepted(respond(stub, {"imageURL": url})))
        assert query["imageURL"] == [url]

    def rejects_a_non_ascii_url_that_expands_when_encoded():
        # Byte length, not character count: 700 CJK characters are 724 UTF-16
        # units but 6324 bytes once percent-encoded. background.js measures the
        # normalized href for exactly this reason; the host must agree.
        url = "https://cdn.example.com/" + "中" * 700 + ".jpg"
        assert len(url) < 2048
        assert len(url.encode("utf-8")) > 2048
        rejected(respond(stub, {"imageURL": url}), "unsupported-image-url")

    def rejects_an_invalid_batch_id():
        rejected(
            respond(stub, {"imageURL": "https://cdn.example.com/a.jpg", "batchId": "not-a-uuid"}),
            "invalid-batch-id",
        )

    def rejects_an_oversized_batch_id():
        rejected(
            respond(stub, {"imageURL": "https://cdn.example.com/a.jpg", "batchId": BATCH_ID + "x" * 16}),
            "invalid-batch-id",
        )

    def rejects_an_unsupported_page_url():
        rejected(
            respond(stub, {"imageURL": "https://cdn.example.com/a.jpg", "pageURL": "http://example.com"}),
            "unsupported-page-url",
        )

    def rejects_a_non_object_message():
        frames, code = run(stub, frame(["https://cdn.example.com/a.jpg"]))
        assert code == 0
        rejected(frames[0], "malformed-message")

    def rejects_malformed_json():
        payload = b"{not json"
        frames, code = run(stub, struct.pack("<I", len(payload)) + payload)
        assert code == 0
        rejected(frames[0], "malformed-message")

    def answers_every_frame_in_order():
        frames, code = run(
            stub,
            frame({"imageURL": "https://cdn.example.com/a.jpg"})
            + frame({"imageURL": "http://cdn.example.com/b.jpg"})
            + frame({"imageURL": "https://cdn.example.com/c.jpg", "batchId": BATCH_ID}),
        )
        assert code == 0
        assert len(frames) == 3, frames
        accepted(frames[0])
        rejected(frames[1], "unsupported-image-url")
        accepted(frames[2])

    def ends_quietly_on_an_empty_stream():
        frames, code = run(stub, b"")
        assert code == 0 and frames == [], (code, frames)

    def never_echoes_the_rejected_url():
        payload = respond(stub, {"imageURL": "https://93.184.216.34/private.jpg"})
        rejected(payload, "unsupported-image-url")
        assert "private" not in json.dumps(payload)

    for name, case in [
        ("accepts webpage metadata", accepts_webpage_metadata),
        ("rejects an unsafe webpage cover", rejects_webpage_unsafe_cover),
        ("accepts a picker batch item and rebuilds the app route", accepts_a_full_request),
        ("accepts a right-click request without a batch id", accepts_a_right_click_request),
        ("preserves query strings and fragments", preserves_query_and_fragment),
        ("rejects an unknown key", rejects_unknown_keys),
        ("rejects a missing image URL", rejects_a_missing_image_url),
        ("rejects a non-string image URL", rejects_a_non_string_image_url),
        ("rejects an oversized image URL", rejects_an_oversized_image_url),
        ("accepts a URL exactly at the length limit", accepts_a_url_at_the_length_limit),
        ("rejects a non-ASCII URL that expands when encoded", rejects_a_non_ascii_url_that_expands_when_encoded),
        ("rejects an invalid batch id", rejects_an_invalid_batch_id),
        ("rejects an oversized batch id", rejects_an_oversized_batch_id),
        ("rejects an unsupported page URL", rejects_an_unsupported_page_url),
        ("rejects a non-object message", rejects_a_non_object_message),
        ("rejects malformed JSON", rejects_malformed_json),
        ("answers every frame in one stream, in order", answers_every_frame_in_order),
        ("ends quietly on an empty stream", ends_quietly_on_an_empty_stream),
        ("never echoes a rejected URL back", never_echoes_the_rejected_url),
    ]:
        check(name, case)

    print("shipped binary (no frame may open a URL)")

    def product_ignores_an_empty_stream():
        frames, code = run(product, b"")
        assert code == 0 and frames == [], (code, frames)

    def product_reports_a_rejection():
        payload = respond(product, {"imageURL": "http://cdn.example.com/a.jpg"})
        rejected(payload, "unsupported-image-url")

    def product_reports_an_unknown_key():
        rejected(respond(product, {"imageURL": "https://cdn.example.com/a.jpg", "x": 1}), "unknown-key")

    def product_rejects_an_oversized_length_prefix():
        frames, code = run(product, struct.pack("<I", 10 * 1024 * 1024) + b"{")
        assert code == 1, f"expected a protocol failure exit, got {code}"
        assert len(frames) == 1, frames
        rejected(frames[0], "malformed-frame")

    def product_rejects_a_truncated_frame():
        frames, code = run(product, struct.pack("<I", 100) + b'{"imageURL"')
        assert code == 1, f"expected a protocol failure exit, got {code}"
        rejected(frames[0], "malformed-frame")

    for name, case in [
        ("exits cleanly when the port closes", product_ignores_an_empty_stream),
        ("reports the same rejection reason as the stub", product_reports_a_rejection),
        ("rejects an unknown key before touching LaunchServices", product_reports_an_unknown_key),
        ("refuses an oversized length prefix", product_rejects_an_oversized_length_prefix),
        ("refuses a truncated frame", product_rejects_a_truncated_frame),
    ]:
        check(name, case)

    if failures:
        print(f"\n{failures} native host check(s) failed", file=sys.stderr)
        return 1
    print(f"\n{passed} native host checks passed")
    return 0


if __name__ == "__main__":
    sys.exit(main())
