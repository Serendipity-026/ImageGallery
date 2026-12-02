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

function loadBackground(namespace = "browser", { usePort = true, safari = false } = {}) {
    const sent = [];
    const failFor = new Set();
    // URLs the stub host answers with `accepted: false` and this reason.
    const rejectFor = new Map();
    const openFailedFor = new Set();
    const listeners = { onMessage: [], onClicked: [] };
    let portsOpened = 0;
    let lastError = null;

    // One stub decision shared by both transports, so a case cannot pass on
    // the port path and fail on the per-message one.
    const answer = (message) => {
        if (failFor.has(message.imageURL)) return { disconnect: true };
        if (openFailedFor.has(message.imageURL)) return { accepted: true, opened: false };
        const reason = rejectFor.get(message.imageURL);
        return reason ? { accepted: false, reason } : { accepted: true };
    };

    const makePort = () => {
        const messageListeners = [];
        const disconnectListeners = [];
        const fanOut = (list) => Promise.resolve().then(() => list.slice().forEach((fn) => fn()));
        return {
            onMessage: { addListener(fn) { messageListeners.push(fn); } },
            // Chromium reports a missing or forbidden host here rather than
            // from `connectNative`, which resolves before it can know.
            onDisconnect: { addListener(fn) { disconnectListeners.push(fn); } },
            postMessage(message) {
                sent.push(message);
                const reply = answer(message);
                if (reply.disconnect) {
                    lastError = new Error("Specified native messaging host not found.");
                    fanOut(disconnectListeners);
                    return;
                }
                Promise.resolve().then(() =>
                    messageListeners.slice().forEach((fn) => fn(reply))
                );
            },
            disconnect() {
                fanOut(disconnectListeners);
            }
        };
    };

    const runtime = {
        getManifest: () => ({ background: safari ? { scripts: ["background.js"] } : { service_worker: "background.js" } }),
        onInstalled: { addListener() {} },
        onStartup: { addListener() {} },
        onMessage: {
            addListener(fn) { listeners.onMessage.push(fn); }
        },
        // `lastError` is only meaningful inside the disconnect handler, which
        // is exactly how the background script reads it.
        get lastError() { return lastError; },
        sendNativeMessage: async (_host, message) => {
            sent.push(message);
            const reply = answer(message);
            if (reply.disconnect) throw new Error("Specified native messaging host not found.");
            return reply;
        }
    };
    if (usePort) {
        runtime.connectNative = () => {
            portsOpened += 1;
            return makePort();
        };
    }

    const extensionAPI = {
        runtime,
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
        setTimeout,
        clearTimeout
    });
    // Expose the two pure helpers for direct assertions. They are top-level
    // function declarations, so they attach to the sandbox global.
    vm.runInContext(backgroundSource, context, { filename: "background.js" });

    return {
        context,
        extensionAPI,
        sent,
        failFor,
        rejectFor,
        openFailedFor,
        listeners,
        portsOpened: () => portsOpened
    };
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
const plain = (result) => {
    const copy = { sent: result.sent, rejected: result.rejected, failed: result.failed };
    if (result.reason !== undefined) copy.reason = result.reason;
    return copy;
};

async function runSend(namespace = "browser", options) {
    const loaded = loadBackground(namespace, options);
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

await checkAsync("Safari uses request-response messages instead of the native port", async () => {
    const { send, sent, portsOpened } = await runSend("browser", { safari: true });
    const result = await send({ type: "imagegallery:selection", batchID: uuid,
        pageURL: "https://example.com/page", images: [
            { url: "https://example.com/1.jpg" }, { url: "https://example.com/2.jpg" }
        ] });
    assert.deepEqual(result, { sent: 2, rejected: 0, failed: 0 });
    assert.equal(sent.length, 2);
    assert.equal(portsOpened(), 0);
});

await checkAsync("failed application handoff is not counted as sent", async () => {
    const loaded = loadBackground("browser");
    loaded.openFailedFor.add("https://example.com/failure.jpg");
    const send = vm.runInContext("sendImageURLs", loaded.context);
    const result = await send({ type: "imagegallery:selection", batchID: uuid,
        pageURL: "https://example.com/page", images: [{ url: "https://example.com/failure.jpg" }] });
    assert.equal(result.sent, 0);
    assert.equal(result.rejected, 1);
    assert.equal(result.reason, "open-failed");
});

await checkAsync("reports original indexes of accepted images", async () => {
    const loaded = loadBackground("browser");
    const send = vm.runInContext("sendImageURLs", loaded.context);
    const result = await send({ type: "imagegallery:selection", batchID: uuid,
        pageURL: "https://example.com/page", images: [
            { url: "https://example.com/1.jpg" },
            { url: "https://example.com/1.jpg" },
            { url: "https://example.com/2.jpg" }
        ] });
    assert.deepEqual(Array.from(result.acceptedIndexes), [0, 2]);
});

await checkAsync("speaks the host's documented key names", async () => {
    // `WebImportMessageHandler.allowedKeys` accepts `batchId`, not `batchID`.
    // The mismatch made the host reject every batch as `unknown-key` while the
    // loop counted it as sent, so the picker reported success and the app
    // received nothing.
    const { send, sent } = await runSend();
    await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [{ url: "https://example.com/1.jpg" }]
    });
    assert.deepEqual(Object.keys(sent[0]).sort(), ["batchId", "imageURL", "pageURL"]);
    assert.equal(sent[0].batchId, uuid);
    assert.equal(sent[0].batchID, undefined);
});

await checkAsync("omits pageURL instead of sending null", async () => {
    // The host rejects `pageURL: null` as `unsupported-page-url`, which used to
    // fail the whole right-click path when a tab exposed no address.
    const { send, sent } = await runSend();
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        images: [{ url: "https://example.com/1.jpg" }]
    });
    assert.deepEqual(result, { sent: 1, rejected: 0, failed: 0 });
    assert.equal("pageURL" in sent[0], false);
});

await checkAsync("does not count a host rejection as sent", async () => {
    const { send, sent, rejectFor } = await runSend();
    rejectFor.set("https://example.com/1.jpg", "unsupported-image-url");
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [{ url: "https://example.com/1.jpg" }]
    });
    assert.deepEqual(result, { sent: 0, rejected: 1, failed: 0, reason: "unsupported-image-url" });
    assert.equal(sent.length, 1);
});

await checkAsync("classifies a missing native host", async () => {
    const { send, failFor, sent } = await runSend();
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
    assert.equal(result.reason, "hostMissing");
    assert.equal(result.sent, 0);
    // Both images are undelivered: one was attempted, one was never reached.
    assert.equal(result.failed, 2);
    // Fail-fast: one unreachable host fails the rest identically, so the second
    // image must not pay another process launch.
    assert.equal(sent.length, 1);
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

console.log("native port reuse");

await checkAsync("uses one host process for the whole batch", async () => {
    // `sendNativeMessage` starts a process per message, so a full selection
    // paid one launch per image and waited for each in series.
    const { send, sent, portsOpened } = await runSend();
    const images = Array.from({ length: 20 }, (_, i) => ({ url: `https://example.com/${i}.jpg` }));
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images
    });
    assert.deepEqual(result, { sent: 20, rejected: 0, failed: 0 });
    assert.equal(sent.length, 20);
    assert.equal(portsOpened(), 1);
});

await checkAsync("falls back to one message per process without ports", async () => {
    // A browser that predates `connectNative` must still deliver the batch;
    // the port is an optimisation, never a requirement.
    const { send, sent, portsOpened } = await runSend("browser", { usePort: false });
    const result = await send({
        type: "imagegallery:selection",
        batchID: uuid,
        pageURL: "https://example.com/page",
        images: [
            { url: "https://example.com/1.jpg" },
            { url: "https://example.com/2.jpg" }
        ]
    });
    assert.deepEqual(result, { sent: 2, rejected: 0, failed: 0 });
    assert.equal(sent.length, 2);
    assert.equal(portsOpened(), 0);
});

await checkAsync("treats a port disconnect as one failure for the batch", async () => {
    // A disconnect is the port's form of a thrown send: the host is gone, so
    // every remaining image fails the same way and none is retried.
    const { send, sent, failFor, portsOpened } = await runSend();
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
    assert.equal(result.reason, "hostMissing");
    assert.equal(result.sent, 0);
    assert.equal(result.failed, 2);
    assert.equal(sent.length, 1);
    assert.equal(portsOpened(), 1);
});

check("classifies the three transport causes apart", () => {
    const classify = vm.runInContext("transportFailureReason", context);
    assert.equal(
        classify(new Error("Specified native messaging host not found.")),
        "hostMissing"
    );
    assert.equal(
        classify(new Error("Access to the specified native messaging host is forbidden.")),
        "hostForbidden"
    );
    assert.equal(classify(new Error("pipe closed")), "hostUnreachable");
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
    assert.equal(sent[0].batchId, uuid);
});

await checkAsync("sends a webpage through each browser namespace", async () => {
    for (const namespace of ["browser", "chrome"]) {
        const { listeners, sent } = loadBackground(namespace);
        const reply = await new Promise((resolve) => listeners.onMessage[0]({ type: "imagegallery:webpage", pageURL: "https://example.com/post", title: "页面", coverURL: "https://cdn.example.com/cover.jpg" }, {}, resolve));
        assert.equal(reply.accepted, true);
        assert.equal(sent[0].type, "webpage");
        assert.equal(sent[0].pageURL, "https://example.com/post");
        assert.equal(sent[0].coverURL, "https://cdn.example.com/cover.jpg");
    }
});
console.log(`\n${passed} runtime checks passed`);
