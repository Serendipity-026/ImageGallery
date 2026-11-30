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
    //
    // A Manifest V3 service worker can be stopped between the click and the
    // reply, which leaves the callback form pending forever; the deadline is
    // what turns that into a retryable message instead of a permanently
    // disabled button.
    const sendTimeoutMilliseconds = 20000;
    const timedOut = Symbol("timedOut");

    function sendToBackground(message) {
        return new Promise((resolve) => {
            let settled = false;
            let timer = 0;
            const finish = (response) => {
                if (settled) return;
                settled = true;
                if (timer) clearTimeout(timer);
                resolve(response);
            };
            timer = setTimeout(() => finish(timedOut), sendTimeoutMilliseconds);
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
            preview: "Selected images",
            previewUnavailable: "Preview unavailable",
            postMissing: "{0} images not loaded",
            postChoice: "Image {0}",
            postBatchLimit: "Up to {0} images per batch; deselect images to choose others.",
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
            selectionLimit: "Selected {0} of {0}. Deselect an image before choosing another.",
            sent: "Sent {0}. Confirm in ImageGallery.",
            sentSkipped: "Sent {0}, skipped {1} unsupported. Confirm in ImageGallery.",
            sentPartial: "Sent {0}; {1} were not confirmed. Check ImageGallery before retrying the remaining selection.",
            sentPartialUnknown: "Sent {0}; {1} could not be delivered. Check ImageGallery before selecting images again.",
            failedStart: "ImageGallery did not open. Make sure the app is installed.",
            reasonHostMissing: "ImageGallery's native host is not registered. Open Settings → Browser in ImageGallery and install the extension again.",
            reasonHostForbidden: "The browser refused the connection: the extension moved after it was registered. Re-register it in Settings → Browser.",
            reasonHostUnreachable: "Could not reach ImageGallery. Start the app and try again.",
            reasonContractMismatch: "The extension and the app disagree on the message format. Reinstall the extension from Settings → Browser.",
            reasonRejected: "ImageGallery declined these images. Check the prompt in the app.",
            reasonInvalidSource: "The extension rejected the image or page address. Try another image or page.",
            reasonTimeout: "The connection timed out. Check ImageGallery before trying again; some images may have been sent.",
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
            preview: "已选图片预览",
            previewUnavailable: "预览不可用",
            postMissing: "{0} 张未加载",
            postChoice: "图片 {0}",
            postBatchLimit: "每次最多保存 {0} 张，可取消选择后添加其他图片",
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
            selectionLimit: "已选择 {0} / {0} 张，请先取消选择一张再添加其他图片",
            sent: "已发送 {0} 张，请在 ImageGallery 中确认",
            sentSkipped: "已发送 {0} 张，{1} 张来源不受支持被跳过，请在 ImageGallery 中确认",
            sentPartial: "已发送 {0} 张，{1} 张未确认送达；请先检查 ImageGallery，再重试剩余图片",
            sentPartialUnknown: "已发送 {0} 张，{1} 张未能送达；请先在 ImageGallery 中确认，再重新选择",
            failedStart: "未能启动 ImageGallery，请确认应用已安装",
            reasonHostMissing: "未找到 ImageGallery 的原生消息宿主。请在 ImageGallery 的「设置 → 浏览器」中重新安装插件。",
            reasonHostForbidden: "浏览器拒绝了连接：扩展的安装位置在登记后发生过变化。请在「设置 → 浏览器」中重新登记。",
            reasonHostUnreachable: "无法连接 ImageGallery。请先启动应用再试一次。",
            reasonContractMismatch: "插件与应用的消息格式不一致。请在「设置 → 浏览器」中重新安装插件。",
            reasonRejected: "ImageGallery 拒绝了这批图片，请在应用内查看提示。",
            reasonInvalidSource: "扩展无法接受图片或网页地址，请尝试其他图片或网页。",
            reasonTimeout: "连接超时，部分图片可能已发送；请先在 ImageGallery 中确认，再重试。",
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
            preview: "已選圖片預覽",
            previewUnavailable: "預覽無法顯示",
            postMissing: "{0} 張未載入",
            postChoice: "圖片 {0}",
            postBatchLimit: "每次最多儲存 {0} 張，可取消選取後加入其他圖片",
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
            selectionLimit: "已選取 {0} / {0} 張，請先取消選取一張再加入其他圖片",
            sent: "已傳送 {0} 張，請在 ImageGallery 中確認",
            sentSkipped: "已傳送 {0} 張，{1} 張來源不受支援已略過，請在 ImageGallery 中確認",
            sentPartial: "已傳送 {0} 張，{1} 張未確認送達；請先檢查 ImageGallery，再重試剩餘圖片",
            sentPartialUnknown: "已傳送 {0} 張，{1} 張未能送達；請先在 ImageGallery 中確認，再重新選取",
            failedStart: "無法啟動 ImageGallery，請確認應用程式已安裝",
            reasonHostMissing: "找不到 ImageGallery 的原生訊息主機。請在 ImageGallery 的「設定 → 瀏覽器」中重新安裝擴充功能。",
            reasonHostForbidden: "瀏覽器拒絕了連線：擴充功能的安裝位置在登記後曾變動。請在「設定 → 瀏覽器」中重新登記。",
            reasonHostUnreachable: "無法連線 ImageGallery。請先啟動應用程式再試一次。",
            reasonContractMismatch: "擴充功能與應用程式的訊息格式不一致。請在「設定 → 瀏覽器」中重新安裝擴充功能。",
            reasonRejected: "ImageGallery 拒絕了這批圖片，請在應用程式內查看提示。",
            reasonInvalidSource: "擴充功能無法接受圖片或網頁位址，請嘗試其他圖片或網頁。",
            reasonTimeout: "連線逾時，部分圖片可能已傳送；請先在 ImageGallery 中確認，再重試。",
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

    // Slides outside a carousel's clipped area still have bounding boxes.
    function visibleLocalRect(element) {
        const rect = element.getBoundingClientRect();
        const win = element.ownerDocument.defaultView;
        let left = Math.max(0, rect.left), top = Math.max(0, rect.top);
        let right = Math.min(win.innerWidth, rect.right), bottom = Math.min(win.innerHeight, rect.bottom);
        for (let parent = element.parentElement; parent; parent = parent.parentElement) {
            const style = computedStyleFor(parent, win);
            if (!style) continue;
            const clip = parent.getBoundingClientRect();
            if (/^(hidden|clip|scroll|auto)$/.test(style.overflowX)) {
                left = Math.max(left, clip.left); right = Math.min(right, clip.right);
            }
            if (/^(hidden|clip|scroll|auto)$/.test(style.overflowY)) {
                top = Math.max(top, clip.top); bottom = Math.min(bottom, clip.bottom);
            }
        }
        return { left, top, right, bottom, width: Math.max(0, right - left), height: Math.max(0, bottom - top) };
    }

    function isExposed(element) {
        const doc = element.ownerDocument;
        if (typeof doc.elementFromPoint !== "function") return true;
        const rect = visibleLocalRect(element);
        const win = doc.defaultView;
        const left = Math.max(0, rect.left), top = Math.max(0, rect.top);
        const right = Math.min(win.innerWidth, rect.right), bottom = Math.min(win.innerHeight, rect.bottom);
        if (right <= left || bottom <= top) return false;
        for (const x of [0.2, 0.5, 0.8]) {
            for (const y of [0.2, 0.5, 0.8]) {
                const hit = doc.elementFromPoint(left + (right - left) * x, top + (bottom - top) * y);
                if (hit && (hit === element || element.contains(hit))) return true;
            }
        }
        return false;
    }

    function isVisible(element, rect, win) {
        if (rect.width < minimumImageSize || rect.height < minimumImageSize) return false;
        if (rect.bottom < 0 || rect.top > innerHeight || rect.right < 0 || rect.left > innerWidth) return false;
        const style = computedStyleFor(element, win);
        if (!style) return false;
        if (style.display === "none" || style.visibility === "hidden" || Number(style.opacity) === 0) return false;
        if (element.closest('[aria-hidden="true"]')) return false;
        const clipped = visibleLocalRect(element);
        if (clipped.width < minimumImageSize || clipped.height < minimumImageSize) return false;
        return isExposed(element);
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

    function collectXiaohongshuPost() {
        let hostname;
        try { hostname = new URL(location.href).hostname; } catch { return null; }
        if (hostname !== "xiaohongshu.com" && !hostname.endsWith(".xiaohongshu.com")) return null;
        const sliders = Array.from(document.querySelectorAll(".note-slider"));
        const slider = sliders.find((item) => {
            const rect = item.getBoundingClientRect();
            return rect.width > 0 && rect.height > 0 && rect.bottom > 0 && rect.right > 0 && rect.top < innerHeight && rect.left < innerWidth;
        });
        if (!slider) return null;
        const slides = Array.from(slider.querySelectorAll(".swiper-slide"));
        const candidates = [];
        const seenIndexes = new Set();
        const seenURLs = new Set();
        let missing = 0;
        let representedSlides = 0;
        for (const slide of slides) {
            if (slide.classList.contains("swiper-slide-duplicate")) continue;
            const index = slide.getAttribute("data-swiper-slide-index");
            if (index !== null && seenIndexes.has(index)) continue;
            if (index !== null) seenIndexes.add(index);
            representedSlides += 1;
            const image = slide.querySelectorAll("img")[0];
            const sources = image ? [image.currentSrc, image.getAttribute("src"), ...lazyAttributes.map((name) => image.getAttribute(name))] : [];
            const url = sources.map((source) => resolveURL(source, document.baseURI)).find(Boolean);
            if (!url) { missing += 1; continue; }
            if (seenURLs.has(url)) continue;
            seenURLs.add(url);
            candidates.push({ url, element: image, kind: "image", alternateURL: largestSrcsetURL(image, document, url) || linkedOriginalURL(image, document, url) });
        }
        const paginationCount = slider.querySelectorAll(".swiper-pagination-bullet").length;
        missing += Math.max(0, paginationCount - representedSlides);
        return { candidates, frameWindows: [], postMode: true, missing };
    }

    const collected = collectXiaohongshuPost() || collectCandidates();
    const entries = collected.candidates;

    const root = document.createElement("div");
    root.id = rootID;
    root.setAttribute("role", "group");
    root.setAttribute("aria-label", text.pickerLabel);

    const boxes = document.createElement("div");
    boxes.className = "ig-picker-boxes";
    // Carousel slides can move as the page reflows; the thumbnail grid is the
    // selection surface for a post and does not need page-level hit boxes.
    boxes.hidden = !!collected.postMode;
    const bar = document.createElement("div");
    bar.className = "ig-picker-bar";
    bar.setAttribute("role", "region");
    bar.setAttribute("aria-label", text.pickerLabel);
    bar.setAttribute("data-title", text.pickerLabel);
    const countLabel = document.createElement("span");
    countLabel.className = "ig-picker-count";
    countLabel.setAttribute("aria-live", "polite");
    countLabel.setAttribute("aria-atomic", "true");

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
    const preview = document.createElement("div");
    preview.className = "ig-picker-preview";
    preview.setAttribute("aria-label", text.preview);
    preview.hidden = true;
    bar.append(countLabel, infoButton, useOriginalLabel, saveButton, cancelButton);

    const infoPanel = document.createElement("div");
    infoPanel.className = "ig-picker-info-panel";
    infoPanel.hidden = true;
    infoPanel.setAttribute("role", "status");
    bar.appendChild(infoPanel);
    bar.appendChild(preview);
    root.append(boxes, bar);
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

        const entry = { candidate, button, selected: !!collected.postMode && index < maximumImages };
        if (entry.selected) { button.setAttribute("aria-pressed", "true"); button.classList.toggle("is-selected", true); }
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
            : fill(text.selected, selected, collected.postMode ? buttonEntries.length : Math.min(buttonEntries.length, maximumImages));
        saveButton.disabled = selected === 0;
        preview.textContent = "";
        preview.hidden = collected.postMode ? buttonEntries.length === 0 : selected === 0;
        if (collected.postMode && collected.missing) countLabel.textContent += ` · ${fill(text.postMissing, collected.missing)}`;
        if (collected.postMode && buttonEntries.length > maximumImages) countLabel.textContent += ` · ${fill(text.postBatchLimit, maximumImages)}`;
        for (const entry of buttonEntries.filter((item) => collected.postMode || item.selected)) {
            const image = document.createElement("img");
            image.className = "ig-picker-preview-image";
            image.alt = text.previewUnavailable;
            image.src = useOriginal.checked && entry.candidate.alternateURL
                ? entry.candidate.alternateURL : entry.candidate.url;
            if (collected.postMode) {
                const choice = document.createElement("button");
                choice.type = "button";
                choice.className = "ig-picker-preview-choice";
                choice.setAttribute("aria-pressed", String(entry.selected));
                choice.setAttribute("aria-label", fill(text.postChoice, buttonEntries.indexOf(entry) + 1));
                choice.classList.toggle("is-selected", entry.selected);
                choice.appendChild(image);
                choice.addEventListener("click", (event) => { event.preventDefault(); toggle(entry); });
                preview.appendChild(choice);
            } else preview.appendChild(image);
        }
    }

    useOriginal.addEventListener("change", updateBar);

    function toggle(entry) {
        if (!entry) return;
        if (!entry.selected && selectedCount() >= maximumImages) {
            countLabel.textContent = fill(text.selectionLimit, maximumImages);
            return;
        }
        entry.selected = !entry.selected;
        entry.button.setAttribute("aria-pressed", String(entry.selected));
        entry.button.classList.toggle("is-selected", entry.selected);
        updateBar();
    }

    function syncRects() {
        animationFrame = 0;
        if (!root.isConnected) return;
        // Two passes: measuring after a style write forces a synchronous layout
        // for every entry, which is what made scrolling stutter on image-heavy
        // pages. Read all rects first, then write.
        const rects = buttonEntries.map((entry) => {
            const element = entry.candidate.element;
            const full = viewportRect(element);
            const local = element.getBoundingClientRect();
            const clipped = visibleLocalRect(element);
            const left = full.left + clipped.left - local.left;
            const top = full.top + clipped.top - local.top;
            return { left, top, right: left + clipped.width, bottom: top + clipped.height,
                width: clipped.width, height: clipped.height };
        });
        for (let index = 0; index < buttonEntries.length; index += 1) {
            const rect = rects[index];
            const button = buttonEntries[index].button;
            button.style.left = `${Math.max(0, rect.left)}px`;
            button.style.top = `${Math.max(0, rect.top)}px`;
            button.style.width = `${Math.max(0, rect.width)}px`;
            button.style.height = `${Math.max(0, rect.height)}px`;
            button.hidden = rect.width < minimumImageSize || rect.height < minimumImageSize ||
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

    // The host answers a rejection with a stable reason code, and the
    // background script classifies transport failures the same way. Naming the
    // cause is the difference between "reinstall the app" and "the app is
    // already open, register the host again".
    function failureText(reason) {
        switch (reason) {
            case "hostMissing":
                return text.reasonHostMissing;
            case "hostForbidden":
                return text.reasonHostForbidden;
            case "hostUnreachable":
                return text.reasonHostUnreachable;
            case "unknown-key":
            case "malformed-message":
            case "invalid-batch-id":
            case "invalid-field-type":
                return text.reasonContractMismatch;
            case "invalid-image-or-message":
            case "invalid-page-url":
                return text.reasonInvalidSource;
            case "open-failed":
                return text.failedStart;
            case "unsupported-image-url":
            case "unsupported-page-url":
            case "unroutable-request":
            case "rejected":
                return text.reasonRejected;
            default:
                return text.failedStart;
        }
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
            if (response === timedOut) {
                countLabel.textContent = text.reasonTimeout;
                saveButton.disabled = false;
                return;
            }
            const sent = response?.sent ?? 0;
            const rejected = response?.rejected ?? 0;
            const failed = response?.failed ?? 0;
            if (sent > 0 && failed === 0) {
                countLabel.textContent = rejected > 0
                    ? fill(text.sentSkipped, sent, rejected)
                    : fill(text.sent, sent);
                setTimeout(teardown, 600);
            } else if (sent > 0) {
                // Partial delivery: never round up to a success message.
                const accepted = response?.acceptedIndexes;
                if (Array.isArray(accepted) && accepted.length === sent &&
                    new Set(accepted).size === sent &&
                    accepted.every((index) => Number.isInteger(index) && index >= 0 && index < selected.length)) {
                    for (const index of accepted) toggle(selected[index]);
                    saveButton.disabled = selectedCount() === 0;
                    countLabel.textContent = fill(text.sentPartial, sent, failed);
                } else {
                    // Without item-level acknowledgements, retrying could resend
                    // images that the app already received.
                    saveButton.disabled = true;
                    countLabel.textContent = fill(text.sentPartialUnknown, sent, failed);
                }
            } else if (failed > 0 || response?.reason) {
                countLabel.textContent = failureText(response?.reason);
                saveButton.disabled = false;
            } else if (rejected > 0) {
                countLabel.textContent = text.allRejected;
                saveButton.disabled = false;
            } else {
                countLabel.textContent = text.sendError;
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
