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
        restrictedTitle: "This page does not allow image picking"
    },
    "zh-Hans": {
        menuTitle: "保存图片到 ImageGallery",
        actionTitle: "选择网页图片",
        restrictedTitle: "此页面不支持图片选择"
    },
    "zh-Hant": {
        menuTitle: "儲存圖片到 ImageGallery",
        actionTitle: "選取網頁圖片",
        restrictedTitle: "此頁面不支援圖片選取"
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
        try {
            await api.runtime.sendNativeMessage(nativeHost, {
                imageURL,
                pageURL,
                batchID: message.batchID
            });
            result.sent += 1;
        } catch {
            // The app may be unavailable; keep trying the remaining images.
            result.failed += 1;
        }
    }
    return result;
}

api.runtime.onInstalled.addListener(() => {
    api.contextMenus.create({
        id: menuID,
        title: text.menuTitle,
        contexts: ["image"]
    });
    // The manifest keeps a static title; align it with the UI language here.
    api.action?.setTitle?.({ title: text.actionTitle })?.catch?.(() => {});
});

// onStartup is not available in every Safari version; registering behind
// optional chaining keeps the background script loadable there.
api.runtime.onStartup?.addListener?.(() => {
    api.action?.setTitle?.({ title: text.actionTitle })?.catch?.(() => {});
});

api.contextMenus.onClicked.addListener(async (info, tab) => {
    if (info.menuItemId !== menuID || typeof info.srcUrl !== "string") {
        return;
    }

    try {
        const imageURL = normalizeRemoteURL(info.srcUrl);
        const rawPageURL = info.pageUrl ?? tab?.url;
        if (!imageURL || (typeof rawPageURL === "string" && rawPageURL.length > 0 && !normalizeRemoteURL(rawPageURL))) {
            return;
        }

        // A single right-click keeps its immediate, single-image confirmation.
        await api.runtime.sendNativeMessage(nativeHost, {
            imageURL,
            pageURL: normalizeRemoteURL(rawPageURL)
        });
    } catch {
        // The browser ignores unavailable or malformed image targets.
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
        try {
            await api.action.setTitle({ tabId: tab.id, title: text.restrictedTitle });
            setTimeout(() => {
                api.action.setTitle({ tabId: tab.id, title: text.actionTitle }).catch(() => {});
            }, 2500);
        } catch {
            // setTitle is best-effort feedback only.
        }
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
