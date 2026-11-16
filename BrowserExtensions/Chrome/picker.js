(() => {
    "use strict";

    // Safari exposes `browser`; Chromium exposes `chrome`. The same file is
    // loaded by both extensions, so resolve the namespace once instead of
    // keeping two drifting copies of the picker.
    const api = typeof browser !== "undefined" ? browser : globalThis.chrome;

    // Chromium only resolves `runtime.sendMessage` to a Promise in recent
    // builds, while the callback form works on every supported version. Bridge
    // both so the overlay can still tell "rejected by policy" apart from
    // "app not running" instead of failing silently.
    function sendToBackground(message) {
        return new Promise((resolve) => {
            let settled = false;
            const finish = (response) => {
                if (settled) return;
                settled = true;
                resolve(response);
            };
            try {
                const pending = api.runtime.sendMessage(message, finish);
                if (pending && typeof pending.then === "function") {
                    pending.then(finish, () => finish(undefined));
                }
            } catch {
                finish(undefined);
            }
        });
    }

    const rootID = "imagegallery-picker-root";
    const teardownEvent = "imagegallery:teardown";
    const messageType = "imagegallery:selection";
    const maximumImages = 20;
    const maximumURLLength = 2048;
    const minimumImageSize = 8;
    const minimumBackgroundSize = 64;
    const lazyAttributes = ["data-src", "data-original", "data-lazy-src", "data-echo"];
    const animatedBackgroundPattern = /gradient\(/i;
    const urlInCSSPattern = /url\(\s*(?:"([^"]*)"|'([^']*)'|([^"')]+))\s*\)/i;
    const anchoredImagePattern = /\.(?:jpe?g|png|gif|webp|avif)(?:[?#]|$)/i;
    const ignoredElements = "script, style, head, meta, link, title, noscript, template";

    // The overlay lives inside the page, so it cannot read the app's
    // String Catalog. Keep one table per supported UI language and resolve it
    // from the browser UI language; every entry falls back to English.
    const copy = {
        en: {
            pickerLabel: "ImageGallery image picker",
            infoButton: "Why are some images missing?",
            preferOriginal: "Prefer largest",
            save: "Save selected",
            cancel: "Cancel",
            kindImage: "Image",
            kindBackground: "Background",
            kindLazy: "Not loaded",
            originalAvailable: "Larger available",
            boxLabel: "Image {0} ({1})",
            boxLabelWithAlt: "Image {0} ({1}): {2}",
            notFound: "No images available to save",
            selected: "Selected {0} of {1}",
            sent: "Sent {0}. Confirm in ImageGallery.",
            sentSkipped: "Sent {0}, skipped {1} unsupported. Confirm in ImageGallery.",
            failedStart: "ImageGallery did not open. Make sure the app is installed.",
            allRejected: "No selected image passed the source check; nothing was sent.",
            sendError: "Sending failed. Please try again.",
            infoHeadline: "{0} more images on this page could not be listed:",
            infoHeadlineEmpty: "No filtered images detected.",
            infoNote: "Images drawn on a canvas, inside closed shadow DOM, or behind a site login cannot be saved directly. Open the original image first and try again.",
            reasonLine: "· {0}: {1}",
            reasonEmbedded: "embedded image (data: / blob:); show it with a regular URL first",
            reasonOverlength: "image address too long to hand over safely",
            reasonUnsupported: "unsupported address scheme (HTTPS only)",
            reasonNotLoaded: "not loaded yet; scroll it into view and reopen the picker",
            reasonCrossOriginFrame: "image inside a cross-origin frame this permission cannot read"
        },
        "zh-Hans": {
            pickerLabel: "ImageGallery 图片选择",
            infoButton: "为什么有些图片没显示？",
            preferOriginal: "优先最大图",
            save: "保存选中图片",
            cancel: "取消",
            kindImage: "图片",
            kindBackground: "背景",
            kindLazy: "未加载",
            originalAvailable: "原图可选",
            boxLabel: "图片 {0}（{1}）",
            boxLabelWithAlt: "图片 {0}（{1}）：{2}",
            notFound: "未找到可保存的图片",
            selected: "已选择 {0} / {1} 张",
            sent: "已发送 {0} 张，请在 ImageGallery 中确认",
            sentSkipped: "已发送 {0} 张，{1} 张来源不受支持被跳过，请在 ImageGallery 中确认",
            failedStart: "未能启动 ImageGallery，请确认应用已安装",
            allRejected: "所选图片均未通过来源校验，未发送",
            sendError: "发送失败，请重试",
            infoHeadline: "本页另有 {0} 张图片未能列入选择：",
            infoHeadlineEmpty: "未检测到被过滤的图片。",
            infoNote: "由画布绘制、封闭影子 DOM 或需要网站登录态的图片无法直接保存；如需支持请从原图链接打开后再试。",
            reasonLine: "· {0} 张：{1}",
            reasonEmbedded: "内嵌图片（data: / blob:），需先让图片以普通地址显示",
            reasonOverlength: "图片地址过长，无法安全传给应用",
            reasonUnsupported: "地址协议不被支持（仅接受 HTTPS）",
            reasonNotLoaded: "尚未加载的图片，滚动到可见处后重新打开选择器",
            reasonCrossOriginFrame: "跨域框架中的图片，当前权限无法读取"
        },
        "zh-Hant": {
            pickerLabel: "ImageGallery 圖片選擇",
            infoButton: "為什麼有些圖片沒顯示？",
            preferOriginal: "優先最大圖",
            save: "儲存選取圖片",
            cancel: "取消",
            kindImage: "圖片",
            kindBackground: "背景",
            kindLazy: "未載入",
            originalAvailable: "原圖可選",
            boxLabel: "圖片 {0}（{1}）",
            boxLabelWithAlt: "圖片 {0}（{1}）：{2}",
            notFound: "找不到可儲存的圖片",
            selected: "已選取 {0} / {1} 張",
            sent: "已傳送 {0} 張，請在 ImageGallery 中確認",
            sentSkipped: "已傳送 {0} 張，{1} 張來源不受支援已略過，請在 ImageGallery 中確認",
            failedStart: "無法啟動 ImageGallery，請確認應用程式已安裝",
            allRejected: "選取的圖片皆未通過來源檢查，未傳送",
            sendError: "傳送失敗，請再試一次",
            infoHeadline: "本頁另有 {0} 張圖片未能列入選取：",
            infoHeadlineEmpty: "未偵測到被過濾的圖片。",
            infoNote: "由畫布繪製、封閉影子 DOM 或需要網站登入狀態的圖片無法直接儲存；如需支援請從原圖連結開啟後再試。",
            reasonLine: "· {0} 張：{1}",
            reasonEmbedded: "內嵌圖片（data: / blob:），需先讓圖片以一般位址顯示",
            reasonOverlength: "圖片位址過長，無法安全傳給應用程式",
            reasonUnsupported: "位址協定不受支援（僅接受 HTTPS）",
            reasonNotLoaded: "尚未載入的圖片，捲動到可見處後重新開啟選擇器",
            reasonCrossOriginFrame: "跨網域框架中的圖片，目前權限無法讀取"
        }
    };

    function uiLanguage() {
        let tag = "";
        try {
            if (api?.i18n?.getUILanguage) {
                tag = api.i18n.getUILanguage() || "";
            }
        } catch {
            tag = "";
        }
        if (!tag && typeof navigator !== "undefined") tag = navigator.language || "";
        if (/^zh/i.test(tag)) return /(hant|tw|hk|mo)/i.test(tag) ? "zh-Hant" : "zh-Hans";
        return "en";
    }

    // Positional placeholders keep word order translatable.
    function fill(template, ...values) {
        return template.replace(/\{(\d+)\}/g, (match, position) => {
            const value = values[Number(position)];
            return value === undefined ? match : String(value);
        });
    }

    const text = copy[uiLanguage()] || copy.en;

    const skipped = { embedded: 0, unsupported: 0, overlength: 0, notLoaded: 0, crossOriginFrame: 0 };
    function recordIssue(issue) {
        if (issue === "embedded") skipped.embedded += 1;
        else if (issue === "overlength") skipped.overlength += 1;
        else if (issue && issue !== "empty") skipped.unsupported += 1;
    }

    const existing = document.getElementById(rootID);
    if (existing) {
        dispatchEvent(new Event(teardownEvent));
        existing.remove();
        return;
    }

    function makeBatchID() {
        if (globalThis.crypto?.randomUUID) return crypto.randomUUID();
        const bytes = new Uint8Array(16);
        crypto.getRandomValues(bytes);
        bytes[6] = (bytes[6] & 0x0f) | 0x40;
        bytes[8] = (bytes[8] & 0x3f) | 0x80;
        const hex = Array.from(bytes, (byte) => byte.toString(16).padStart(2, "0")).join("");
        return `${hex.slice(0, 8)}-${hex.slice(8, 12)}-${hex.slice(12, 16)}-${hex.slice(16, 20)}-${hex.slice(20)}`;
    }

    function parseCandidateURL(raw, base) {
        if (typeof raw !== "string" || raw.length === 0) return { issue: "empty", url: null };
        let url;
        try {
            url = new URL(raw, base);
        } catch {
            return { issue: "malformed", url: null };
        }
        if (url.protocol === "data:" || url.protocol === "blob:") return { issue: "embedded", url: null };
        if (url.protocol !== "https:") return { issue: "scheme", url: null };
        if (url.href.length > maximumURLLength) return { issue: "overlength", url: null };
        if (url.username || url.password) return { issue: "credentials", url: null };
        return { issue: null, url: url.href };
    }

    function resolveURL(raw, base) {
        return parseCandidateURL(raw, base).url;
    }

    function computedStyleFor(element, win) {
        try {
            return win.getComputedStyle(element);
        } catch {
            return null;
        }
    }

    // Translate an element's rect from its own (possibly nested) frame into
    // the top-level viewport so every highlight can live in one overlay.
    function viewportRect(element) {
        let rect = element.getBoundingClientRect();
        let win = element.ownerDocument.defaultView;
        while (win && win.parent && win.parent !== win) {
            const frame = win.frameElement;
            if (!frame) break;
            let parentStyle = null;
            try {
                parentStyle = frame.ownerDocument.defaultView.getComputedStyle(frame);
            } catch {
                break;
            }
            const offsetX = frame.getBoundingClientRect().left + (parseFloat(parentStyle.borderLeftWidth) || 0);
            const offsetY = frame.getBoundingClientRect().top + (parseFloat(parentStyle.borderTopWidth) || 0);
            rect = {
                left: rect.left + offsetX,
                top: rect.top + offsetY,
                right: rect.right + offsetX,
                bottom: rect.bottom + offsetY,
                width: rect.width,
                height: rect.height
            };
            win = win.parent;
        }
        return rect;
    }

    function isVisible(element, rect, win) {
        if (rect.width < minimumImageSize || rect.height < minimumImageSize) return false;
        if (rect.bottom < 0 || rect.top > innerHeight || rect.right < 0 || rect.left > innerWidth) return false;
        const style = computedStyleFor(element, win);
        if (!style) return false;
        if (style.display === "none" || style.visibility === "hidden" || Number(style.opacity) === 0) return false;
        if (element.closest('[aria-hidden="true"]')) return false;
        return true;
    }

    function largestSrcsetURL(image, doc, currentURL) {
        const srcset = image.getAttribute("srcset");
        // A data: URI carries commas of its own, so splitting on commas would
        // invent candidate addresses from base64 fragments. Ignore such
        // attributes and let the anchored-link candidate speak instead.
        if (!srcset || srcset.includes("data:")) return null;
        let best = null;
        let bestScore = 0;
        for (const entry of srcset.split(",")) {
            const parts = entry.trim().split(/\s+/);
            if (parts.length === 0 || !parts[0]) continue;
            let score = 1;
            if (parts.length > 1) {
                const descriptor = parts[parts.length - 1];
                if (/^\d+w$/.test(descriptor)) score = parseInt(descriptor, 10);
                else if (/^\d+(\.\d+)?x$/.test(descriptor)) score = 1000 * parseFloat(descriptor);
                else continue;
            }
            if (score <= bestScore) continue;
            const resolved = resolveURL(parts[0], doc.baseURI);
            if (resolved) {
                best = resolved;
                bestScore = score;
            }
        }
        return best && best !== currentURL ? best : null;
    }

    function linkedOriginalURL(image, doc, currentURL) {
        const anchor = image.closest("a[href]");
        if (!anchor) return null;
        const href = anchor.getAttribute("href");
        if (!href || !anchoredImagePattern.test(href)) return null;
        const resolved = resolveURL(href, doc.baseURI);
        return resolved && resolved !== currentURL ? resolved : null;
    }

    function collectImage(image, doc, output, seen) {
        const loaded = image.complete && image.naturalWidth >= minimumImageSize && image.naturalHeight >= minimumImageSize;
        const primarySource = image.currentSrc || image.src;
        let url = null;
        let kind = "image";
        let rejectedIssue = null;

        if (loaded) {
            const parsed = parseCandidateURL(primarySource, doc.baseURI);
            url = parsed.url;
            rejectedIssue = parsed.issue;
        } else {
            // Lazy-loaded images have no decoded bytes yet; expose the declared
            // address as a hint without pretending it is the rendered image.
            for (const attribute of lazyAttributes) {
                const raw = image.getAttribute(attribute);
                if (!raw) continue;
                const parsed = parseCandidateURL(raw, doc.baseURI);
                if (parsed.url) {
                    url = parsed.url;
                    kind = "lazy";
                    break;
                }
                rejectedIssue = rejectedIssue || parsed.issue;
            }
            if (!url && !rejectedIssue && (primarySource || image.getAttribute("loading") === "lazy")) {
                skipped.notLoaded += 1;
            }
        }

        if (!url) {
            if (rejectedIssue) recordIssue(rejectedIssue);
            return;
        }
        if (seen.has(url)) return;

        const rect = viewportRect(image);
        const win = doc.defaultView;
        if (!win || !isVisible(image, rect, win)) return;

        seen.add(url);
        output.push({
            url,
            element: image,
            kind,
            alternateURL: loaded ? (largestSrcsetURL(image, doc, url) || linkedOriginalURL(image, doc, url)) : null
        });
    }

    function firstBackgroundURL(backgroundImage) {
        if (!backgroundImage || backgroundImage === "none" || animatedBackgroundPattern.test(backgroundImage)) return null;
        const match = urlInCSSPattern.exec(backgroundImage);
        if (!match) return null;
        return match[1] ?? match[2] ?? match[3] ?? null;
    }

    function collectBackgrounds(root, doc, output, seen) {
        const win = doc.defaultView;
        if (!win) return;
        const selector = `*:not(${ignoredElements.split(", ").join("):not(")})`;
        for (const element of root.querySelectorAll(selector)) {
            const rect = viewportRect(element);
            if (rect.width < minimumBackgroundSize || rect.height < minimumBackgroundSize) continue;
            if (rect.bottom < 0 || rect.top > innerHeight || rect.right < 0 || rect.left > innerWidth) continue;
            const style = computedStyleFor(element, win);
            if (!style) continue;
            const raw = firstBackgroundURL(style.backgroundImage);
            if (!raw) continue;
            const parsed = parseCandidateURL(raw, doc.baseURI);
            if (!parsed.url) {
                recordIssue(parsed.issue);
                continue;
            }
            if (seen.has(parsed.url)) continue;
            const url = parsed.url;
            if (!isVisible(element, rect, win)) continue;
            seen.add(url);
            output.push({ url, element, kind: "background", alternateURL: null });
        }
    }

    function collectCandidates() {
        const output = [];
        const seen = new Set();
        const visited = new WeakSet();
        const frameWindows = [];

        function walk(root, doc) {
            if (visited.has(root)) return;
            visited.add(root);

            for (const image of root.querySelectorAll("img")) {
                collectImage(image, doc, output, seen);
            }
            collectBackgrounds(root, doc, output, seen);

            for (const host of root.querySelectorAll("*")) {
                if (host.shadowRoot && !visited.has(host.shadowRoot)) {
                    walk(host.shadowRoot, doc);
                }
            }

            if (root.nodeType === 9) {
                for (const frame of root.querySelectorAll("iframe")) {
                    let frameDoc = null;
                    try {
                        frameDoc = frame.contentDocument;
                    } catch {
                        // Cross-origin frame: no DOM access without host permission.
                        try {
                            if (new URL(frame.src, doc.baseURI).protocol === "https:") skipped.crossOriginFrame += 1;
                        } catch {
                            // About:blank or malformed frame source: not a candidate.
                        }
                        continue;
                    }
                    if (frameDoc && frameDoc.nodeType === 9 && !visited.has(frameDoc)) {
                        if (frameDoc.defaultView) frameWindows.push(frameDoc.defaultView);
                        walk(frameDoc, frameDoc);
                    }
                }
            }
        }

        walk(document, document);
        return { candidates: output, frameWindows };
    }

    const collected = collectCandidates();
    const entries = collected.candidates;

    const root = document.createElement("div");
    root.id = rootID;
    root.setAttribute("role", "group");
    root.setAttribute("aria-label", text.pickerLabel);

    const boxes = document.createElement("div");
    boxes.className = "ig-picker-boxes";
    const bar = document.createElement("div");
    bar.className = "ig-picker-bar";
    const countLabel = document.createElement("span");
    countLabel.className = "ig-picker-count";

    const infoButton = document.createElement("button");
    infoButton.type = "button";
    infoButton.className = "ig-picker-info";
    infoButton.textContent = text.infoButton;
    infoButton.setAttribute("aria-expanded", "false");

    const useOriginalLabel = document.createElement("label");
    useOriginalLabel.className = "ig-picker-original";
    const useOriginal = document.createElement("input");
    useOriginal.type = "checkbox";
    useOriginal.className = "ig-picker-original-toggle";
    const useOriginalText = document.createElement("span");
    useOriginalText.textContent = text.preferOriginal;
    useOriginalLabel.append(useOriginal, useOriginalText);

    const saveButton = document.createElement("button");
    saveButton.type = "button";
    saveButton.className = "ig-picker-save";
    saveButton.textContent = text.save;
    saveButton.disabled = true;
    const cancelButton = document.createElement("button");
    cancelButton.type = "button";
    cancelButton.className = "ig-picker-cancel";
    cancelButton.textContent = text.cancel;
    bar.append(countLabel, infoButton, useOriginalLabel, saveButton, cancelButton);

    const infoPanel = document.createElement("div");
    infoPanel.className = "ig-picker-info-panel";
    infoPanel.hidden = true;
    infoPanel.setAttribute("role", "status");
    root.append(boxes, bar, infoPanel);
    document.documentElement.appendChild(root);

    const skipReasons = [
        ["embedded", text.reasonEmbedded],
        ["overlength", text.reasonOverlength],
        ["unsupported", text.reasonUnsupported],
        ["notLoaded", text.reasonNotLoaded],
        ["crossOriginFrame", text.reasonCrossOriginFrame]
    ];
    function renderDiagnostics() {
        infoPanel.textContent = "";
        const headline = document.createElement("div");
        headline.className = "ig-picker-info-headline";
        const skippedTotal = Object.values(skipped).reduce((total, value) => total + value, 0);
        headline.textContent = skippedTotal > 0
            ? fill(text.infoHeadline, skippedTotal)
            : text.infoHeadlineEmpty;
        infoPanel.appendChild(headline);
        for (const [key, explanation] of skipReasons) {
            if (skipped[key] === 0) continue;
            const line = document.createElement("div");
            line.textContent = fill(text.reasonLine, skipped[key], explanation);
            infoPanel.appendChild(line);
        }
        const note = document.createElement("div");
        note.className = "ig-picker-info-note";
        note.textContent = text.infoNote;
        infoPanel.appendChild(note);
    }
    infoButton.addEventListener("click", (event) => {
        event.preventDefault();
        infoPanel.hidden = !infoPanel.hidden;
        infoButton.setAttribute("aria-expanded", String(!infoPanel.hidden));
        if (!infoPanel.hidden) renderDiagnostics();
    });

    const kindLabels = { background: text.kindBackground, lazy: text.kindLazy, image: text.kindImage };
    const buttonEntries = entries.map((candidate, index) => {
        const button = document.createElement("button");
        button.type = "button";
        button.className = "ig-picker-box";
        const alt = (candidate.element.getAttribute("alt") || "").trim();
        button.setAttribute("aria-label", alt
            ? fill(text.boxLabelWithAlt, index + 1, kindLabels[candidate.kind], alt)
            : fill(text.boxLabel, index + 1, kindLabels[candidate.kind]));
        button.setAttribute("aria-pressed", "false");

        const tag = document.createElement("span");
        tag.className = "ig-picker-tag";
        const tags = [kindLabels[candidate.kind]];
        if (candidate.alternateURL) tags.push(text.originalAvailable);
        tag.textContent = tags.join(" · ");
        button.appendChild(tag);

        const entry = { candidate, button, selected: false };
        button.addEventListener("click", (event) => {
            event.preventDefault();
            event.stopPropagation();
            toggle(entry);
        });
        boxes.appendChild(button);
        return entry;
    });

    let animationFrame = 0;

    function selectedCount() {
        return buttonEntries.reduce((total, entry) => total + (entry.selected ? 1 : 0), 0);
    }

    function updateBar() {
        const selected = selectedCount();
        countLabel.textContent = buttonEntries.length === 0
            ? text.notFound
            : fill(text.selected, selected, Math.min(buttonEntries.length, maximumImages));
        saveButton.disabled = selected === 0;
    }

    function toggle(entry) {
        if (!entry) return;
        if (!entry.selected && selectedCount() >= maximumImages) return;
        entry.selected = !entry.selected;
        entry.button.setAttribute("aria-pressed", String(entry.selected));
        entry.button.classList.toggle("is-selected", entry.selected);
        updateBar();
    }

    function syncRects() {
        animationFrame = 0;
        if (!root.isConnected) return;
        for (const entry of buttonEntries) {
            const rect = viewportRect(entry.candidate.element);
            entry.button.style.left = `${Math.max(0, rect.left)}px`;
            entry.button.style.top = `${Math.max(0, rect.top)}px`;
            entry.button.style.width = `${Math.max(0, rect.width)}px`;
            entry.button.style.height = `${Math.max(0, rect.height)}px`;
            entry.button.hidden = rect.width < minimumImageSize || rect.height < minimumImageSize ||
                rect.bottom < 0 || rect.top > innerHeight || rect.right < 0 || rect.left > innerWidth;
        }
    }

    function scheduleSync() {
        if (!animationFrame) animationFrame = requestAnimationFrame(syncRects);
    }

    function onKeyDown(event) {
        if (event.key !== "Escape") return;
        event.preventDefault();
        event.stopPropagation();
        if (!infoPanel.hidden) {
            infoPanel.hidden = true;
            infoButton.setAttribute("aria-expanded", "false");
            return;
        }
        teardown();
    }

    function onExternalTeardown() {
        teardown();
    }

    function teardown() {
        if (!root.isConnected) return;
        removeEventListener("scroll", scheduleSync, true);
        removeEventListener("resize", scheduleSync);
        removeEventListener("keydown", onKeyDown, true);
        removeEventListener(teardownEvent, onExternalTeardown);
        for (const frameWindow of collected.frameWindows) {
            try {
                frameWindow.removeEventListener("scroll", scheduleSync, true);
            } catch {
                // Frame may already be navigated away.
            }
        }
        if (animationFrame) cancelAnimationFrame(animationFrame);
        root.remove();
    }

    saveButton.addEventListener("click", async (event) => {
        event.preventDefault();
        const selected = buttonEntries.filter((entry) => entry.selected).slice(0, maximumImages);
        if (selected.length === 0) return;
        saveButton.disabled = true;
        try {
            const response = await sendToBackground({
                type: messageType,
                batchID: makeBatchID(),
                pageURL: location.href,
                images: selected.map((entry) => ({
                    url: useOriginal.checked && entry.candidate.alternateURL
                        ? entry.candidate.alternateURL
                        : entry.candidate.url
                }))
            });
            const sent = response?.sent ?? 0;
            const rejected = response?.rejected ?? 0;
            const failed = response?.failed ?? 0;
            if (sent > 0) {
                countLabel.textContent = rejected > 0
                    ? fill(text.sentSkipped, sent, rejected)
                    : fill(text.sent, sent);
                setTimeout(teardown, 600);
            } else if (failed > 0) {
                countLabel.textContent = text.failedStart;
                saveButton.disabled = false;
            } else {
                countLabel.textContent = text.allRejected;
                saveButton.disabled = false;
            }
        } catch {
            countLabel.textContent = text.sendError;
            saveButton.disabled = false;
        }
    });

    cancelButton.addEventListener("click", (event) => {
        event.preventDefault();
        teardown();
    });

    addEventListener("scroll", scheduleSync, true);
    addEventListener("resize", scheduleSync);
    addEventListener("keydown", onKeyDown, true);
    addEventListener(teardownEvent, onExternalTeardown);
    for (const frameWindow of collected.frameWindows) {
        try {
            frameWindow.addEventListener("scroll", scheduleSync, true);
        } catch {
            // Frame may already be navigated away.
        }
    }
    updateBar();
    syncRects();
})();
