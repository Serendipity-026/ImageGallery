// Safari exposes `browser`; Chromium exposes `chrome`. This file is loaded by
// both extensions (the Chromium copy is byte-identical, enforced by
// scripts/tests/test_browser_extension_contracts.py), so resolve the namespace
// once instead of keeping two drifting implementations.
const api = typeof browser !== "undefined" ? browser : globalThis.chrome;

const chromiumNativeHost = "com.iridescent.imagegallery.webcollection";
const safariNativeHost = "com.iridescent.ImageGallery.WebCollectionExtension";
const menuID = "save-image-to-imagegallery";
const pickerMessageType = "imagegallery:selection";

// Mirrors Shared/RemoteImageHostPolicy.swift. The parity check lives in
// scripts/tests/test_web_extension_contracts.py; update both sides together.
const maximumURLLength = 2048;
const maximumBatchSize = 20;
const blockedHosts = [
    "localhost",
    "metadata.google.internal",
    "metadata.goog",
    "instance-data",
    "instance-data.ec2.internal"
];
const blockedHostSuffixes = [
    ".localhost",
    ".local",
    ".internal",
    ".home.arpa",
    ".onion",
    ".test",
    ".example",
    ".invalid"
];
const batchIDPattern = /^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$/;

// Mirrors the table in picker.js. The manifest keeps a static Chinese title so
// the extension never displays a raw placeholder if locale resources are not
// packaged; this table only overrides titles at runtime.
const copy = {
    en: {
        menuTitle: "Save image to ImageGallery",
        actionTitle: "Pick images on this page",
        restrictedTitle: "This page does not allow image picking",
        saveFailedTitle: "ImageGallery did not take the image"
    },
    "zh-Hans": {
        menuTitle: "保存图片到 ImageGallery",
        actionTitle: "选择网页图片",
        restrictedTitle: "此页面不支持图片选择",
        saveFailedTitle: "ImageGallery 未接收该图片"
    },
    "zh-Hant": {
        menuTitle: "儲存圖片到 ImageGallery",
        actionTitle: "選取網頁圖片",
        restrictedTitle: "此頁面不支援圖片選取",
        saveFailedTitle: "ImageGallery 未接收該圖片"
    }
};

function uiLanguage() {
    let tag = "";
    try {
        tag = api.i18n?.getUILanguage?.() || "";
    } catch {
        tag = "";
    }
    if (!tag) {
        try {
            tag = navigator.language || "";
        } catch {
            tag = "";
        }
    }
    if (/^zh/i.test(tag)) return /(hant|tw|hk|mo)/i.test(tag) ? "zh-Hant" : "zh-Hans";
    return "en";
}

const text = copy[uiLanguage()] || copy.en;
// Read the namespace API lazily so the localization block above can run in a
// sandbox that only provides navigator, without a runtime object.
const nativeHost = Array.isArray(api.runtime.getManifest?.().background?.scripts)
    ? safariNativeHost : chromiumNativeHost;

function normalizeRemoteURL(value) {
    if (typeof value !== "string" || value.length === 0) {
        return null;
    }
    let url;
    try {
        url = new URL(value);
    } catch {
        return null;
    }
    // Measure the normalized, percent-encoded href rather than the raw input.
    // Swift applies the limit to absoluteString.utf8.count; raw string length
    // is UTF-16 code units and diverges for non-ASCII paths (e.g. CJK), which
    // would otherwise pass here and be rejected by the native host policy.
    if (url.href.length > maximumURLLength) return null;
    if (url.protocol !== "https:" || url.username || url.password) return null;
    if (url.port && url.port !== "443") return null;

    const host = url.hostname.toLowerCase().replace(/\.$/, "");
    if (!host || host.length > 253 || !/^[a-z0-9.-]+$/.test(host)) return null;
    if (host.startsWith(".") || host.startsWith("-") || host.includes("..")) return null;
    if (/^[0-9.]+$/.test(host) || host.includes("0x")) return null;
    if (blockedHosts.includes(host) || blockedHostSuffixes.some((suffix) => host.endsWith(suffix))) {
        return null;
    }
    return url.href;
}

/// Maps a transport failure onto a stable code. The browser only ever hands us
/// an English diagnostic, and the picker owns the localized wording, so the
/// classification happens here and the copy stays in the overlay.
function transportFailureReason(error) {
    const message = String(error?.message ?? error ?? "");
    // Chromium: "Specified native messaging host not found."
    if (/not found|not installed|no such native/i.test(message)) return "hostMissing";
    // Chromium: "Access to the specified native messaging host is forbidden."
    // The registered manifest no longer lists this extension's ID, which happens
    // when the extension folder moves after registration.
    if (/forbidden|not allowed|denied/i.test(message)) return "hostForbidden";
    return "hostUnreachable";
}

// One host reply may not take longer than this. A port bypasses the timeout
// `sendNativeMessage` applies internally, so without a deadline a stuck host
// would hold the overlay's save button until the picker's own timer fired.
const nativeReplyDeadline = 15000;

/// A single host process shared by a whole batch.
///
/// `sendNativeMessage` starts one process per message, so a full 20-image
/// selection paid 20 launches and waited for each in turn. The host already
/// reads frames in a loop until EOF (`maximumMessagesPerProcess`), so a port
/// carries the same framing across many messages.
///
/// Returns null when ports are unavailable, which is a real difference between
/// browsers rather than an error: the caller then sends one message at a time.
function openNativePort() {
    const connect = api.runtime.connectNative;
    // Safari exposes native messaging on older versions without ports.
    if (typeof connect !== "function") return null;

    let port;
    try {
        port = connect.call(api.runtime, nativeHost);
    } catch {
        return null;
    }
    if (!port || typeof port.postMessage !== "function") return null;

    // Replies arrive in the order the host handled the frames, and the loop
    // awaits each send, so a queue is enough to pair them up.
    const waiters = [];
    let failure = null;

    const stop = (error) => {
        if (failure) return;
        const message = String(error?.message ?? error ?? "native port closed");
        failure = { message, reason: transportFailureReason(message) };
        while (waiters.length > 0) {
            waiters.shift().reject(new Error(message));
        }
        try {
            port.disconnect();
        } catch {
            // Already gone.
        }
    };

    port.onMessage.addListener((response) => {
        const waiter = waiters.shift();
        if (waiter) waiter.resolve(response);
    });

    // Chromium resolves `connectNative` before it knows whether the host
    // exists, so a missing or forbidden host surfaces here, not at connect.
    port.onDisconnect.addListener(() => {
        stop(api.runtime.lastError ?? new Error("native port closed"));
    });

    let timer = null;
    const stopTimer = () => {
        if (timer !== null) clearTimeout(timer);
        timer = null;
    };

    return {
        send(payload) {
            if (failure) return Promise.reject(new Error(failure.message));
            return new Promise((resolve, reject) => {
                waiters.push({ resolve, reject });
                stopTimer();
                timer = setTimeout(
                    () => stop(new Error("native host did not answer")),
                    nativeReplyDeadline
                );
                try {
                    port.postMessage(payload);
                } catch (error) {
                    waiters.pop();
                    stopTimer();
                    reject(error);
                }
            }).then(
                (response) => {
                    stopTimer();
                    return response;
                },
                (error) => {
                    stopTimer();
                    throw error;
                }
            );
        },
        close() {
            stopTimer();
            if (failure) return;
            failure = { message: "native port closed", reason: "hostUnreachable" };
            try {
                port.disconnect();
            } catch {
                // Best effort.
            }
        }
    };
}

async function sendImageURLs(message) {
    const result = { sent: 0, rejected: 0, failed: 0 };
    result.acceptedIndexes = [];
    if (!message || message.type !== pickerMessageType) return result;
    if (typeof message.batchID !== "string" || !batchIDPattern.test(message.batchID)) return result;

    const rawPageURL = message.pageURL;
    const pageURL = normalizeRemoteURL(rawPageURL);
    if (typeof rawPageURL === "string" && rawPageURL.length > 0 && !pageURL) return result;

    const images = Array.isArray(message.images) ? message.images : [];
    const seen = new Set();
    // One process for the whole batch where ports exist. `sendNativeMessage`
    // stays the fallback, and the only option for the single right-click path.
    // Safari's native port is for app-to-extension dispatch, whereas the
    // request/response handler uses sendNativeMessage. Chromium's host uses a
    // long-lived port. The bundled manifests identify the transport reliably.
    const isSafari = Array.isArray(api.runtime.getManifest?.().background?.scripts);
    const port = isSafari ? null : openNativePort();
    try {
        for (const [index, image] of images.entries()) {
            if (result.sent >= maximumBatchSize) break;
            const candidate = typeof image === "string" ? image : image?.url;
            const imageURL = normalizeRemoteURL(candidate);
            if (!imageURL || seen.has(imageURL)) {
                result.rejected += 1;
                continue;
            }
            seen.add(imageURL);

            // Only the keys `WebImportMessageHandler.allowedKeys` lists may
            // cross into the host. `batchID` was a long-standing mismatch: the
            // host rejected the whole batch as `unknown-key` and the loop
            // counted it as sent, so the picker reported success while nothing
            // arrived. `pageURL` is omitted rather than sent as null, which the
            // host also rejects.
            const payload = { imageURL, batchId: message.batchID };
            if (pageURL) payload.pageURL = pageURL;

            let response;
            try {
                response = port
                    ? await port.send(payload)
                    : await api.runtime.sendNativeMessage(nativeHost, payload);
            } catch (error) {
                // One unreachable host fails every remaining image identically,
                // so stop instead of paying another round trip per picture.
                // Everything still unsent counts as undelivered, so the picker
                // cannot report "1 failed" while seven more were never tried.
                result.failed = images.length - result.sent - result.rejected;
                if (result.failed <= 0) result.failed = 1;
                result.reason = transportFailureReason(error);
                break;
            }
            // The host answers rejections with `accepted: false` instead of
            // throwing, so only an explicit acceptance proves delivery.
            if (response?.accepted === true && response?.opened !== false) {
                result.sent += 1;
                result.acceptedIndexes.push(index);
            } else {
                result.rejected += 1;
                result.reason = response?.opened === false ? "open-failed" : (typeof response?.reason === "string" ? response.reason : "rejected");
            }
        }
    } finally {
        port?.close();
    }
    return result;
}

// The browser reports a rejected create through `runtime.lastError`; reading it
// here is what keeps a duplicate id (update, dev reload) from surfacing as an
// unchecked-error warning while leaving the existing item in place.
function ensureMenuItem() {
    try {
        api.contextMenus.create(
            { id: menuID, title: text.menuTitle, contexts: ["image"] },
            () => {
                void api.runtime.lastError;
            }
        );
    } catch {
        // Safari throws instead of reporting lastError; the item still exists.
    }
}

function flashActionTitle(tabId, title) {
    if (typeof tabId !== "number") return;
    const restore = () => {
        try {
            Promise.resolve(api.action?.setTitle?.({ tabId, title: text.actionTitle }))?.catch?.(() => {});
        } catch {
            // Best-effort feedback only.
        }
    };
    try {
        Promise.resolve(api.action?.setTitle?.({ tabId, title }))?.catch?.(() => {});
    } catch {
        return;
    }
    setTimeout(restore, 2500);
}

api.runtime.onInstalled.addListener(() => {
    ensureMenuItem();
    // The manifest keeps a static title; align it with the UI language here.
    api.action?.setTitle?.({ title: text.actionTitle })?.catch?.(() => {});
});

// onStartup is not available in every Safari version; registering behind
// optional chaining keeps the background script loadable there. Chromium drops
// context menu items when the browser restarts, so the menu is re-created here
// as well as on install.
api.runtime.onStartup?.addListener?.(() => {
    ensureMenuItem();
    api.action?.setTitle?.({ title: text.actionTitle })?.catch?.(() => {});
});

api.contextMenus.onClicked.addListener(async (info, tab) => {
    if (info.menuItemId !== menuID || typeof info.srcUrl !== "string") {
        return;
    }

    try {
        const imageURL = normalizeRemoteURL(info.srcUrl);
        const rawPageURL = info.pageUrl ?? tab?.url;
        const pageURL = typeof rawPageURL === "string" ? normalizeRemoteURL(rawPageURL) : null;
        if (!imageURL || (typeof rawPageURL === "string" && rawPageURL.length > 0 && !pageURL)) {
            flashActionTitle(tab?.id, text.restrictedTitle);
            return;
        }

        // A single right-click keeps its immediate, single-image confirmation.
        // Only the documented keys may cross; a null `pageURL` is rejected by
        // the host, so it is left out rather than sent as null.
        const payload = { imageURL };
        if (pageURL) payload.pageURL = pageURL;

        const response = await api.runtime.sendNativeMessage(nativeHost, payload);
        // `sendNativeMessage` resolves with the host's rejection payload, so a
        // silent no-op looked like success until the response was checked.
        if (response?.accepted !== true || response?.opened === false) {
            flashActionTitle(tab?.id, text.saveFailedTitle);
        }
    } catch {
        // The browser ignores unavailable or malformed image targets, and a
        // missing host throws here; the title is the only place to say so.
        flashActionTitle(tab?.id, text.saveFailedTitle);
    }
});

api.action.onClicked.addListener(async (tab) => {
    if (typeof tab?.id !== "number") return;
    const target = { tabId: tab.id };
    try {
        await api.scripting.insertCSS({ target, files: ["picker.css"] });
        await api.scripting.executeScript({ target, files: ["picker.js"] });
    } catch {
        // Restricted pages (store, about:, PDF viewers) reject injection.
        // Restore the default title shortly after so the feedback is temporary.
        flashActionTitle(tab.id, text.restrictedTitle);
    }
});

// The listener answers through `sendResponse` and returns true to keep the
// message channel open. Returning a Promise from this listener is only honoured
// by recent Chromium builds, and the picker reads the reply to distinguish
// "rejected by policy" from "app not running", so the callback form is what
// makes the same file correct on every supported browser.
api.runtime.onMessage.addListener((message, _sender, sendResponse) => {
    if (message?.type === "imagegallery:webpage") {
        const pageURL = normalizeRemoteURL(message.pageURL);
        if (!pageURL || typeof message.title !== "string") { sendResponse({ accepted: false, reason: "unsupported-page-url" }); return false; }
        const payload = { type: "webpage", pageURL, title: Array.from(message.title).slice(0, 100).join("") };
        const coverURL = normalizeRemoteURL(message.coverURL);
        if (coverURL) payload.coverURL = coverURL;
        api.runtime.sendNativeMessage(nativeHost, payload).then(sendResponse).catch((error) => sendResponse({ accepted: false, reason: transportFailureReason(error) }));
        return true;
    }
    if (!message || message.type !== pickerMessageType) return false;
    sendImageURLs(message).then(sendResponse);
    return true;
});
