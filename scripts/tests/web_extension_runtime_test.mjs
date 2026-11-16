// Executable behavior tests for the Safari extension's background script.
// The static contract tests only check source tokens; this file actually runs
// background.js in a vm sandbox with a mocked `browser` API to verify the URL
// policy and batch-send accounting behave exactly as the native side expects.
//
// Run: node scripts/tests/web_extension_runtime_test.mjs

import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { dirname, resolve } from "node:path";
import vm from "node:vm";

const here = dirname(fileURLToPath(import.meta.url));
const backgroundSource = readFileSync(
    resolve(here, "../../ImageGallerySafariExtension/Resources/background.js"),
    "utf8"
);

function loadBackground(namespace = "browser") {
    const sent = [];
    const failFor = new Set();
    const listeners = { onMessage: [], onClicked: [] };

    const extensionAPI = {
        runtime: {
            onInstalled: { addListener() {} },
            onMessage: {
                addListener(fn) { listeners.onMessage.push(fn); }
            },
            sendNativeMessage: async (_host, message) => {
                sent.push(message);
                if (failFor.has(message.imageURL)) throw new Error("native host unavailable");
                return { accepted: true };
            }
        },
        contextMenus: {
            create() {},
            onClicked: {
                addListener(fn) { listeners.onClicked.push(fn); }
            }
        },
        action: {
            setTitle: async () => {},
            onClicked: { addListener() {} }
        },
        scripting: {
            insertCSS: async () => {},
            executeScript: async () => {}
        }
    };

    // Safari publishes `browser`, Chromium publishes `chrome`. Mounting the same
    // mock under either name proves the namespace resolution works in both.
    const context = vm.createContext({
        [namespace]: extensionAPI,
        URL,
        Set,
        console,
        setTimeout
    });
    // Expose the two pure helpers for direct assertions. They are top-level
    // function declarations, so they attach to the sandbox global.
    vm.runInContext(backgroundSource, context, { filename: "background.js" });

    return { context, extensionAPI, sent, failFor, listeners };
}

let passed = 0;
function check(name, fn) {
    fn();
    passed += 1;
    console.log(`  ok - ${name}`);
}

const { context } = loadBackground();
const normalize = (value) => vm.runInContext("normalizeRemoteURL", context)(value);

console.log("normalizeRemoteURL");

check("accepts a plain HTTPS image URL", () => {
    assert.equal(normalize("https://example.com/a.jpg"), "https://example.com/a.jpg");
});

check("rejects HTTP", () => {
    assert.equal(normalize("http://example.com/a.jpg"), null);
});

check("rejects embedded credentials", () => {
    assert.equal(normalize("https://user:pass@example.com/a.jpg"), null);
});

check("rejects a non-default port", () => {
    assert.equal(normalize("https://example.com:8443/a.jpg"), null);
});

check("allows the default 443 port", () => {
    assert.equal(normalize("https://example.com:443/a.jpg"), "https://example.com/a.jpg");
});

check("rejects IP literals and integer/hex encodings", () => {
    for (const host of ["127.0.0.1", "2130706433", "0x7f000001"]) {
        assert.equal(normalize(`https://${host}/a.jpg`), null, host);
    }
});

check("rejects localhost and reserved suffixes", () => {
    for (const host of ["localhost", "foo.local", "bar.internal", "x.onion", "a.test"]) {
        assert.equal(normalize(`https://${host}/a.jpg`), null, host);
    }
});

check("rejects a raw length under limit but a percent-encoded href over limit", () => {
    // Raw input is 724 UTF-16 units, but the normalized href is 6324 bytes.
    // Swift compares absoluteString.utf8.count, so both sides must reject.
    const raw = "https://example.com/" + "中".repeat(700) + ".jpg";
    assert.ok(raw.length <= 2048);
    assert.equal(normalize(raw), null);
});

check("allows a long ASCII URL up to the byte limit", () => {
    const raw = "https://example.com/" + "a".repeat(2000) + ".jpg";
    assert.equal(normalize(raw), raw);
});

console.log("sendImageURLs");

const uuid = "11111111-2222-3333-4444-555555555555";

// Results cross the vm realm boundary; copy fields into a local object so
// deepStrictEqual sees the same prototype.
const plain = (result) => ({ sent: result.sent, rejected: result.rejected, failed: result.failed });

async function runSend(namespace = "browser") {
    const loaded = loadBackground(namespace);
    const rawSend = vm.runInContext("sendImageURLs", loaded.context);
    const send = async (message) => plain(await rawSend(message));
    return { ...loaded, send };
}

async function checkAsync(name, fn) {
    await fn();
    passed += 1;
    console.log(`  ok - ${name}`);
}

await checkAsync("counts sent and deduplicates repeated URLs", async () => {
    const { send, sent } = await runSend();
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [
            { url: "https://example.com/1.jpg" },
            { url: "https://example.com/1.jpg" },
            { url: "https://example.com/2.jpg" }
        ]
    });
    assert.deepEqual(result, { sent: 2, rejected: 1, failed: 0 });
    assert.equal(sent.length, 2);
});

await checkAsync("counts rejected URLs from a disallowed scheme", async () => {
    const { send } = await runSend();
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [{ url: "data:image/png;base64,AAAA" }, { url: "http://example.com/a.jpg" }]
    });
    assert.equal(result.sent, 0);
    assert.equal(result.rejected, 2);
    assert.equal(result.failed, 0);
});

await checkAsync("counts native host failures separately", async () => {
    const { send, failFor } = await runSend();
    failFor.add("https://example.com/bad.jpg");
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [
            { url: "https://example.com/bad.jpg" },
            { url: "https://example.com/good.jpg" }
        ]
    });
    assert.deepEqual(result, { sent: 1, rejected: 0, failed: 1 });
});

await checkAsync("rejects a malformed batchID", async () => {
    const { send, sent } = await runSend();
    const result = await send({
        type: "imagegallery:selection",
        batchID: "not-a-uuid",
        pageURL: "https://example.com/page",
        images: [{ url: "https://example.com/1.jpg" }]
    });
    assert.deepEqual(result, { sent: 0, rejected: 0, failed: 0 });
    assert.equal(sent.length, 0);
});

await checkAsync("rejects a batch whose pageURL is disallowed", async () => {
    const { send, sent } = await runSend();
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "http://example.com/page",
        images: [{ url: "https://example.com/1.jpg" }]
    });
    assert.deepEqual(result, { sent: 0, rejected: 0, failed: 0 });
    assert.equal(sent.length, 0);
});

await checkAsync("caps a batch at the configured maximum", async () => {
    const { send, sent } = await runSend();
    const images = Array.from({ length: 30 }, (_, i) => ({ url: `https://example.com/${i}.jpg` }));
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images
    });
    assert.equal(result.sent, 20);
    assert.equal(sent.length, 20);
    // Remaining images are neither sent nor counted once the cap is reached.
    assert.equal(result.rejected, 0);
    assert.equal(result.failed, 0);
});

console.log("chromium namespace");

await checkAsync("runs unchanged when only the chrome global exists", async () => {
    const { send, sent } = await runSend("chrome");
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [
            { url: "https://example.com/1.jpg" },
            { url: "http://example.com/2.jpg" }
        ]
    });
    assert.deepEqual(result, { sent: 1, rejected: 1, failed: 0 });
    assert.equal(sent.length, 1);
    assert.equal(sent[0].batchID, uuid);
});

console.log(`\n${passed} runtime checks passed`);
