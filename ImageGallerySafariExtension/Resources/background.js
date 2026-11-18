// Safari exposes `browser`; Chromium exposes `chrome`. This file is loaded by
// both extensions (the Chromium copy is byte-identical, enforced by
// scripts/tests/test_browser_extension_contracts.py), so resolve the namespace
// once instead of keeping two drifting implementations.
const api = typeof browser !== "undefined" ? browser : globalThis.chrome;

const nativeHost = "com.iridescent.ImageGallery.WebCollectionExtension";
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

async function sendImageURLs(message) {
    const result = { sent: 0, rejected: 0, failed: 0 };
    if (!message || message.type !== pickerMessageType) return result;
    if (typeof message.batchID !== "string" || !batchIDPattern.test(message.batchID)) return result;

    const rawPageURL = message.pageURL;
    const pageURL = normalizeRemoteURL(rawPageURL);
    if (typeof rawPageURL === "string" && rawPageURL.length > 0 && !pageURL) return result;

    const images = Array.isArray(message.images) ? message.images : [];
    const seen = new Set();
    for (const image of images) {
        if (result.sent >= maximumBatchSize) break;
        const candidate = typeof image === "string" ? image : image?.url;
        const imageURL = normalizeRemoteURL(candidate);
        if (!imageURL || seen.has(imageURL)) {
            result.rejected += 1;
            continue;
        }
        seen.add(imageURL);

        // Only the keys `WebImportMessageHandler.allowedKeys` lists may cross
        // into the host. `batchID` was a long-standing mismatch: the host
        // rejected the whole batch as `unknown-key` and the loop counted it as
        // sent, so the picker reported success while nothing arrived.
        // `pageURL` is omitted rather than sent as null, which the host also
        // rejects.
        const payload = { imageURL, batchId: message.batchID };
        if (pageURL) payload.pageURL = pageURL;

        let response;
        try {
            response = await api.runtime.sendNativeMessage(nativeHost, payload);
        } catch (error) {
            // One unreachable host fails every remaining image identically, so
            // stop instead of paying a process launch per picture. Everything
            // still unsent counts as undelivered, so the picker cannot report
            // "1 failed" while seven more were never attempted.
            result.failed = images.length - result.sent - result.rejected;
            if (result.failed <= 0) result.failed = 1;
            result.reason = transportFailureReason(error);
            break;
        }
        // The host answers rejections with `accepted: false` instead of
        // throwing, so only an explicit acceptance proves delivery.
        if (response?.accepted === true) {
            result.sent += 1;
        } else {
            result.rejected += 1;
            result.reason = typeof response?.reason === "string" ? response.reason : "rejected";
        }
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
        if (response?.accepted !== true) {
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
    if (!message || message.type !== pickerMessageType) return false;
    sendImageURLs(message).then(sendResponse);
    return true;
});
