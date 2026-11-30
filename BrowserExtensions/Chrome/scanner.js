// Read-only scanner for the Safari popup. Keep candidate rules in sync with picker.js.
(() => {
    "use strict";
    const maximumURLLength = 2048;
    const minimumImageSize = 8;
    const minimumBackgroundSize = 64;
    const lazyAttributes = ["data-src", "data-original", "data-lazy-src", "data-echo"];
    const animatedBackgroundPattern = /gradient\(/i;
    const urlInCSSPattern = /url\(\s*(?:"([^"]*)"|'([^']*)'|([^"')]+))\s*\)/i;
    const anchoredImagePattern = /\.(?:jpe?g|png|gif|webp|avif)(?:[?#]|$)/i;
    const ignoredElements = "script, style, head, meta, link, title, noscript, template";

    const skipped = { embedded: 0, unsupported: 0, overlength: 0, notLoaded: 0, crossOriginFrame: 0 };
    function recordIssue(issue) {
        if (issue === "embedded") skipped.embedded += 1;
        else if (issue === "overlength") skipped.overlength += 1;
        else if (issue && issue !== "empty") skipped.unsupported += 1;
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
    return {
        candidates: collected.candidates.map(({ url, alternateURL, kind }) => ({ url, alternateURL, kind })),
        postMode: Boolean(collected.postMode),
        missing: collected.missing || 0,
        skipped,
        pageURL: location.href
    };
})();
