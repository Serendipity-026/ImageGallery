// Executes picker.js end to end against a minimal DOM stub. The overlay logic
// (enumeration, filtering, dedupe, selection cap, payload, teardown) has no
// other way to be verified without a real browser, so this harness runs the
// real script and asserts on the overlay it builds.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const TESTS_DIR = path.dirname(fileURLToPath(import.meta.url));
const RESOURCES = path.resolve(TESTS_DIR, "..", "..", "ImageGallerySafariExtension", "Resources");
const PICKER = path.join(RESOURCES, "picker.js");
const SOURCE = fs.readFileSync(PICKER, "utf8");
const BATCH_ID = "11111111-2222-3333-4444-555555555555";

// ---------------------------------------------------------------------------
// Minimal DOM
// ---------------------------------------------------------------------------

const DEFAULT_STYLE = {
    display: "block",
    visibility: "visible",
    opacity: "1",
    backgroundImage: "none",
    borderLeftWidth: "0px",
    borderTopWidth: "0px"
};

function makeClassList(element) {
    return {
        toggle(name, force) {
            const set = new Set(element.className ? element.className.split(/\s+/).filter(Boolean) : []);
            if (force === undefined ? set.has(name) : !force) set.delete(name);
            else set.add(name);
            element.className = Array.from(set).join(" ");
        },
        add(name) {
            this.toggle(name, true);
        },
        remove(name) {
            this.toggle(name, false);
        },
        contains(name) {
            return (element.className || "").split(/\s+/).includes(name);
        }
    };
}

class StubElement {
    constructor(doc, tag) {
        this.ownerDocument = doc;
        this.nodeType = 1;
        this.tagName = tag.toUpperCase();
        this.attributes = new Map();
        this.children = [];
        this.parentNode = null;
        this.listeners = new Map();
        this.style = {};
        this.className = "";
        this.hidden = false;
        this.disabled = false;
        this.text = "";
        this.shadowRoot = null;
        this.complete = true;
        this.naturalWidth = 0;
        this.naturalHeight = 0;
        this.src = "";
        this.currentSrc = "";
        this.rect = { left: 0, top: 0, width: 100, height: 100, right: 100, bottom: 100 };
        this.computed = { ...DEFAULT_STYLE };
        this.classList = makeClassList(this);
    }

    get id() {
        return this.attributes.get("id") || "";
    }

    set id(value) {
        this.attributes.set("id", value);
    }

    get textContent() {
        return this.text + this.children.map((child) => child.textContent).join("");
    }

    set textContent(value) {
        this.text = String(value);
        this.children = [];
    }

    get isConnected() {
        let node = this;
        while (node.parentNode) node = node.parentNode;
        return node === this.ownerDocument.documentElement || node === this.ownerDocument;
    }

    get parentElement() {
        return this.parentNode?.nodeType === 1 ? this.parentNode : null;
    }

    setAttribute(name, value) {
        this.attributes.set(name, String(value));
    }

    getAttribute(name) {
        return this.attributes.has(name) ? this.attributes.get(name) : null;
    }

    append(...nodes) {
        for (const node of nodes) this.appendChild(node);
    }

    appendChild(node) {
        node.parentNode = this;
        this.children.push(node);
        return node;
    }

    remove() {
        if (!this.parentNode) return;
        const index = this.parentNode.children.indexOf(this);
        if (index >= 0) this.parentNode.children.splice(index, 1);
        this.parentNode = null;
    }

    addEventListener(type, handler) {
        if (!this.listeners.has(type)) this.listeners.set(type, []);
        this.listeners.get(type).push(handler);
    }

    removeEventListener(type, handler) {
        const handlers = this.listeners.get(type) || [];
        const index = handlers.indexOf(handler);
        if (index >= 0) handlers.splice(index, 1);
    }

    dispatch(type, event = {}) {
        const handlers = this.listeners.get(type) || [];
        // Handlers may be async (the save button); return their promises so
        // callers can await the real work instead of the dispatch itself.
        return Promise.all(handlers.map((handler) => handler(event)));
    }

    getBoundingClientRect() {
        return { ...this.rect };
    }

    contains(other) {
        for (let node = other; node; node = node.parentNode) {
            if (node === this) return true;
        }
        return false;
    }

    closest(selector) {
        let node = this;
        while (node && node.nodeType === 1) {
            if (matches(node, selector)) return node;
            node = node.parentNode;
        }
        return null;
    }

    querySelectorAll(selector) {
        const found = [];
        const visit = (element) => {
            for (const child of element.children) {
                if (matches(child, selector)) found.push(child);
                visit(child);
            }
        };
        visit(this);
        return found;
    }
}

// Supports the selector shapes picker.js actually uses: tag names, `*`,
// `tag:not(a):not(b)`, `[attr]`, `[attr="value"]` and `tag[attr]`.
function matches(element, selector) {
    for (const compound of selector.split(",").map((part) => part.trim())) {
        if (!compound) continue;
        if (compound.startsWith(".")) {
            if (element.classList.contains(compound.slice(1))) return true;
            continue;
        }
        const exclusions = [];
        const withoutNot = compound.replace(/:not\(([^)]+)\)/g, (_, inner) => {
            exclusions.push(inner.trim().toLowerCase());
            return "";
        });
        const attribute = withoutNot.match(/\[([^\]=]+)(?:="([^"]*)")?\]/);
        const tag = withoutNot.replace(/\[[^\]]*\]/, "").trim().toLowerCase();
        if (tag && tag !== "*" && element.tagName.toLowerCase() !== tag) continue;
        if (exclusions.includes(element.tagName.toLowerCase())) continue;
        if (attribute) {
            const name = attribute[1];
            if (!element.attributes.has(name)) continue;
            if (attribute[2] !== undefined && element.attributes.get(name) !== attribute[2]) continue;
        }
        return true;
    }
    return false;
}

class StubDocument {
    constructor(window) {
        this.nodeType = 9;
        this.defaultView = window;
        this.baseURI = "https://example.com/articles/post.html";
        this.documentElement = new StubElement(this, "html");
        this.documentElement.parentNode = this;
    }

    createElement(tag) {
        return new StubElement(this, tag);
    }

    getElementById(id) {
        const found = this.documentElement.querySelectorAll(`[id="${id}"]`);
        return found.length > 0 ? found[0] : null;
    }

    querySelectorAll(selector) {
        const found = [];
        if (matches(this.documentElement, selector)) found.push(this.documentElement);
        return found.concat(this.documentElement.querySelectorAll(selector));
    }
}

// ---------------------------------------------------------------------------
// Fixtures
// ---------------------------------------------------------------------------

function image(doc, { src, currentSrc, width = 640, height = 480, rect, attrs = {}, style = {} }) {
    const element = doc.createElement("img");
    element.complete = true;
    element.naturalWidth = width;
    element.naturalHeight = height;
    element.src = src || "";
    element.currentSrc = currentSrc || src || "";
    element.setAttribute("src", src || "");
    if (width > 0) element.setAttribute("width", String(width));
    for (const [name, value] of Object.entries(attrs)) element.setAttribute(name, value);
    Object.assign(element.computed, style);
    if (rect !== "auto") {
        const box = rect || { left: 10, top: 10, width: 320, height: 240 };
        element.rect = { ...box, right: box.left + box.width, bottom: box.top + box.height };
    }
    return element;
}

function runPicker({
    build,
    language = "en-US",
    sendMessage,
    replyStyle = "callback",
    namespace = "browser",
    pageURL = "https://example.com/articles/post.html?ref=home#top",
    scanOnly = false
} = {}) {
    const window = { innerWidth: 1280, innerHeight: 800 };
    const doc = new StubDocument(window);
    window.document = doc;
    window.parent = window;
    window.frameElement = null;

    const windowListeners = new Map();
    window.addEventListener = (type, handler) => {
        if (!windowListeners.has(type)) windowListeners.set(type, []);
        windowListeners.get(type).push(handler);
    };
    window.removeEventListener = (type, handler) => {
        const handlers = windowListeners.get(type) || [];
        const index = handlers.indexOf(handler);
        if (index >= 0) handlers.splice(index, 1);
    };
    window.dispatchEvent = (event) => {
        const handlers = windowListeners.get(event.type) || [];
        return Promise.all(handlers.map((handler) => handler(event)));
    };
    window.getComputedStyle = (element) => element.computed;
    // Run frames synchronously so scroll/resize effects are observable.
    window.requestAnimationFrame = (callback) => {
        callback();
        return 1;
    };
    window.cancelAnimationFrame = () => {};

    const sent = [];
    const respond = (message) =>
        (sendMessage || (() => ({ sent: message.images.length, rejected: 0, failed: 0 })))(message);
    const runtimeAPI = {
        // Chromium replies through the callback and returns undefined; Safari
        // also resolves a promise. replyStyle pins either shape so both paths
        // are covered instead of only the one the mock happens to model.
        sendMessage: (message, callback) => {
            sent.push(message);
            const reply = Promise.resolve(respond(message));
            if (replyStyle === "promise") return reply;
            reply.then(callback);
            return undefined;
        }
    };
    const sandbox = {
        document: doc,
        window,
        navigator: { language },
        location: { href: pageURL },
        innerWidth: window.innerWidth,
        innerHeight: window.innerHeight,
        getComputedStyle: window.getComputedStyle,
        addEventListener: window.addEventListener,
        removeEventListener: window.removeEventListener,
        dispatchEvent: window.dispatchEvent,
        requestAnimationFrame: window.requestAnimationFrame,
        cancelAnimationFrame: window.cancelAnimationFrame,
        setTimeout: () => 0,
        clearTimeout: () => {},
        crypto: { randomUUID: () => BATCH_ID },
        // URL is a host global, not a language builtin, so the sandbox needs it.
        URL,
        Event: class {
            constructor(type) {
                this.type = type;
            }
        },
        // Only the requested namespace exists, mirroring a browser that
        // publishes `chrome` without a `browser` alias.
        [namespace]: { runtime: runtimeAPI },
        console
    };
    sandbox.globalThis = sandbox;

    if (build) build({ doc, window });
    vm.createContext(sandbox);
    const scanResult = vm.runInContext(scanOnly ? fs.readFileSync(path.join(RESOURCES, "scanner.js"), "utf8") : SOURCE, sandbox, { filename: scanOnly ? "scanner.js" : "picker.js" });

    const root = doc.getElementById("imagegallery-picker-root");
    const boxes = root ? root.children[0].children : [];
    const bar = root ? root.children[1] : null;
    return {
        doc,
        window,
        scanResult,
        root,
        boxes,
        bar,
        sent,
        windowListeners,
        clickBox(index) {
            boxes[index].dispatch("click", { preventDefault() {}, stopPropagation() {} });
        },
        pressEscape() {
            window.dispatchEvent({ type: "keydown", key: "Escape", preventDefault() {}, stopPropagation() {} });
        }
    };
}

// Values created inside the vm belong to another realm, so structural
// comparisons need a plain copy first.
const plain = (value) => JSON.parse(JSON.stringify(value));

// ---------------------------------------------------------------------------
// Checks
// ---------------------------------------------------------------------------

const checks = [];
let failures = 0;

async function check(name, fn) {
    try {
        await fn();
        checks.push(name);
        console.log(`  ok - ${name}`);
    } catch (error) {
        failures += 1;
        console.error(`  FAIL - ${name}`);
        console.error(`         ${error.message}`);
    }
}

await check("popup scanner returns post images without modifying the page or including avatars", async () => {
    const result = runPicker({
        scanOnly: true,
        pageURL: "https://www.xiaohongshu.com/explore/example",
        build: ({ doc }) => {
            doc.documentElement.appendChild(image(doc, { src: "https://cdn.example.com/avatar.jpg" }));
            const slider = doc.createElement("div"); slider.className = "note-slider"; doc.documentElement.appendChild(slider);
            for (const [index, duplicate] of [[0, false], [1, false], [1, true]]) {
                const slide = doc.createElement("div"); slide.className = duplicate ? "swiper-slide swiper-slide-duplicate" : "swiper-slide";
                slide.setAttribute("data-swiper-slide-index", String(index));
                slide.appendChild(image(doc, { src: `https://cdn.example.com/${index}.jpg` })); slider.appendChild(slide);
            }
        }
    });
    assert.equal(result.root, null);
    assert.equal(result.scanResult.postMode, true);
    assert.deepEqual(plain(result.scanResult.candidates.map((item) => item.url)), ["https://cdn.example.com/0.jpg", "https://cdn.example.com/1.jpg"]);
});

await check("collects the post carousel without avatars or duplicate slides", async () => {
    const result = runPicker({
        pageURL: "https://www.xiaohongshu.com/explore/example",
        build: ({ doc }) => {
            const avatar = image(doc, { src: "https://cdn.example.com/avatar.jpg" });
            doc.documentElement.appendChild(avatar);
            const slider = doc.createElement("div");
            slider.className = "note-slider";
            doc.documentElement.appendChild(slider);
            for (const [index, duplicate] of [[0, false], [1, false], [1, true]]) {
                const slide = doc.createElement("div");
                slide.className = duplicate ? "swiper-slide swiper-slide-duplicate" : "swiper-slide";
                slide.setAttribute("data-swiper-slide-index", String(index));
                slide.appendChild(image(doc, { src: `https://cdn.example.com/${index}.jpg` }));
                slider.appendChild(slide);
            }
        }
    });
    assert.equal(result.boxes.length, 2);
    assert.equal(result.root.children[0].hidden, true);
    assert.match(result.bar.children[0].textContent, /2/);
    const preview = result.bar.children[6];
    assert.equal(preview.children.length, 2);
    assert.equal(preview.children[0].getAttribute("aria-pressed"), "true");
    await preview.children[1].dispatch("click", { preventDefault() {} });
    await result.bar.children[3].dispatch("click", { preventDefault() {} });
    assert.deepEqual(plain(result.sent[0].images), [{ url: "https://cdn.example.com/0.jpg" }]);
});

await check("post picker shows the real total and batch limit", async () => {
    const result = runPicker({
        pageURL: "https://www.xiaohongshu.com/explore/example",
        language: "zh-CN",
        build: ({ doc }) => {
            const slider = doc.createElement("div"); slider.className = "note-slider";
            doc.documentElement.appendChild(slider);
            for (let index = 0; index < 22; index += 1) {
                const slide = doc.createElement("div"); slide.className = "swiper-slide";
                slide.setAttribute("data-swiper-slide-index", String(index));
                slide.appendChild(image(doc, { src: `https://cdn.example.com/${index}.jpg` }));
                slider.appendChild(slide);
            }
        }
    });
    assert.match(result.bar.children[0].textContent, /20 \/ 22/);
    assert.match(result.bar.children[0].textContent, /每次最多保存 20/);
    const preview = result.bar.children[6];
    assert.equal(preview.children.length, 22);
    assert.equal(preview.children[20].getAttribute("aria-pressed"), "false");
    await preview.children[0].dispatch("click", { preventDefault() {} });
    await preview.children[20].dispatch("click", { preventDefault() {} });
    assert.equal(result.bar.children[6].children[20].getAttribute("aria-pressed"), "true");
});

await check("post picker reports missing slides and accepts lazy image sources", () => {
    const result = runPicker({
        pageURL: "https://www.xiaohongshu.com/explore/example",
        language: "zh-CN",
        build: ({ doc }) => {
            const slider = doc.createElement("div"); slider.className = "note-slider";
            doc.documentElement.appendChild(slider);
            const slide = doc.createElement("div"); slide.className = "swiper-slide";
            slide.setAttribute("data-swiper-slide-index", "0");
            slide.appendChild(image(doc, { src: "data:image/png;base64,AA", attrs: { "data-src": "https://cdn.example.com/lazy.jpg" } }));
            slider.appendChild(slide);
            for (let i = 0; i < 3; i += 1) { const bullet = doc.createElement("div"); bullet.className = "swiper-pagination-bullet"; slider.appendChild(bullet); }
        }
    });
    assert.equal(result.boxes.length, 1);
    assert.match(result.bar.children[0].textContent, /2 张未加载/);
});

await check("builds one overlay box per distinct visible image", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/b.jpg" }));
        }
    });
    assert.equal(result.boxes.length, 2);
    assert.match(result.bar.children[0].textContent, /Selected 0 of 2/);
});

await check("excludes a photo covered by an unrelated modal", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const behind = image(doc, { src: "https://cdn.example.com/behind.jpg" });
            const shown = image(doc, { src: "https://cdn.example.com/shown.jpg" });
            doc.documentElement.append(behind, shown);
            doc.elementFromPoint = () => shown;
        }
    });
    assert.equal(result.boxes.length, 1);
    result.clickBox(0);
    const preview = result.bar.children[6];
    assert.equal(preview.hidden, false);
    assert.equal(preview.children[0].src, "https://cdn.example.com/shown.jpg");
    result.clickBox(0);
    assert.equal(preview.hidden, true);
});

await check("rejects ancestor hits and clips offscreen carousel slides", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const carousel = doc.createElement("div");
            carousel.rect = { left: 0, top: 0, right: 300, bottom: 300, width: 300, height: 300 };
            carousel.computed.overflowX = "hidden";
            carousel.computed.overflowY = "hidden";
            const hidden = image(doc, { src: "https://cdn.example.com/hidden.jpg", rect: { left: 310, top: 0, width: 200, height: 200 } });
            const behind = image(doc, { src: "https://cdn.example.com/behind.jpg", rect: { left: 0, top: 0, width: 200, height: 200 } });
            carousel.append(hidden, behind);
            doc.documentElement.appendChild(carousel);
            // An ancestor receiving pointer events is not proof its child is visible.
            doc.elementFromPoint = () => carousel;
        }
    });
    assert.equal(result.boxes.length, 0);
});

await check("clips highlight to the visible carousel frame", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const carousel = doc.createElement("div");
            carousel.rect = { left: 0, top: 0, right: 300, bottom: 300, width: 300, height: 300 };
            carousel.computed.overflowX = "hidden";
            const photo = image(doc, { src: "https://cdn.example.com/photo.jpg", rect: { left: 200, top: 0, width: 200, height: 200 } });
            carousel.appendChild(photo);
            doc.documentElement.appendChild(carousel);
            doc.elementFromPoint = () => photo;
        }
    });
    assert.equal(result.boxes.length, 1);
    assert.equal(result.boxes[0].style.width, "100px");
});

await check("deduplicates images that share one URL", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
        }
    });
    assert.equal(result.boxes.length, 1);
});

await check("filters hidden, aria-hidden, tiny and offscreen images", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/ok.jpg" }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/none.jpg", style: { display: "none" } }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/tiny.jpg", width: 4, height: 4 }));
            container.appendChild(image(doc, {
                src: "https://cdn.example.com/offscreen.jpg",
                rect: { left: 10, top: 2000, width: 320, height: 240 }
            }));
            const hiddenParent = doc.createElement("div");
            hiddenParent.setAttribute("aria-hidden", "true");
            container.appendChild(hiddenParent);
            hiddenParent.appendChild(image(doc, { src: "https://cdn.example.com/aria.jpg" }));
        }
    });
    assert.equal(result.boxes.length, 1);
});

await check("rejects non-HTTPS and embedded addresses", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "http://cdn.example.com/plain.jpg" }));
            container.appendChild(image(doc, { src: "data:image/png;base64,AAAA" }));
            container.appendChild(image(doc, { src: "blob:https://example.com/1234" }));
            container.appendChild(image(doc, { src: "https://user:pass@cdn.example.com/creds.jpg" }));
        }
    });
    assert.equal(result.boxes.length, 0);
    assert.match(result.bar.children[0].textContent, /No images available to save/);
});

await check("offers a lazy-loaded address as a hint", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            const lazy = image(doc, { src: "", width: 0, height: 0, attrs: { "data-src": "https://cdn.example.com/lazy.jpg" } });
            lazy.complete = false;
            lazy.naturalWidth = 0;
            lazy.naturalHeight = 0;
            container.appendChild(lazy);
        }
    });
    assert.equal(result.boxes.length, 1);
    assert.match(result.boxes[0].children[0].textContent, /Not loaded/);
});

await check("collects CSS background images but ignores gradients and small tiles", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            const hero = doc.createElement("div");
            hero.computed.backgroundImage = 'url("https://cdn.example.com/hero.jpg")';
            hero.rect = { left: 0, top: 0, width: 800, height: 400, right: 800, bottom: 400 };
            container.appendChild(hero);

            const gradient = doc.createElement("div");
            gradient.computed.backgroundImage = "linear-gradient(#fff, #000)";
            gradient.rect = { left: 0, top: 0, width: 800, height: 400, right: 800, bottom: 400 };
            container.appendChild(gradient);

            const tile = doc.createElement("div");
            tile.computed.backgroundImage = 'url("https://cdn.example.com/tile.png")';
            tile.rect = { left: 0, top: 0, width: 16, height: 16, right: 16, bottom: 16 };
            container.appendChild(tile);
        }
    });
    assert.equal(result.boxes.length, 1);
    assert.match(result.boxes[0].children[0].textContent, /Background/);
});

await check("exposes the largest srcset candidate as an alternate", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, {
                src: "https://cdn.example.com/small.jpg",
                currentSrc: "https://cdn.example.com/small.jpg",
                attrs: { srcset: "https://cdn.example.com/small.jpg 1x, https://cdn.example.com/large.jpg 2x" }
            }));
        }
    });
    assert.equal(result.boxes.length, 1);
    assert.match(result.boxes[0].children[0].textContent, /Larger available/);
});

await check("ignores srcset values that contain an embedded data URI", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, {
                src: "https://cdn.example.com/a.jpg",
                attrs: { srcset: "data:image/png;base64,AAAA 1x, https://cdn.example.com/b.jpg 2x" }
            }));
        }
    });
    assert.doesNotMatch(result.boxes[0].children[0].textContent, /Larger available/);
});

await check("caps selection at twenty and blocks further toggles", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            for (let index = 0; index < 25; index += 1) {
                container.appendChild(image(doc, {
                    src: `https://cdn.example.com/photo-${index}.jpg`,
                    rect: { left: 10, top: 10, width: 320, height: 240 }
                }));
            }
        }
    });
    assert.equal(result.boxes.length, 25);
    for (let index = 0; index < 25; index += 1) result.clickBox(index);
    const pressed = result.boxes.filter((box) => box.getAttribute("aria-pressed") === "true");
    assert.equal(pressed.length, 20);
    assert.match(result.bar.children[0].textContent, /Selected 20 of 20/);
    assert.match(result.bar.children[0].textContent, /Deselect an image/);
    assert.equal(result.bar.children[0].getAttribute("aria-live"), "polite");
    result.clickBox(0);
    result.clickBox(20);
    assert.equal(result.boxes[20].getAttribute("aria-pressed"), "true");
});

await check("sends the selected URLs with a batch id and page URL", async () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/b.jpg" }));
        }
    });
    result.clickBox(1);
    const save = result.bar.children[3];
    await save.dispatch("click", { preventDefault() {} });
    assert.equal(result.sent.length, 1);
    const message = result.sent[0];
    assert.equal(message.type, "imagegallery:selection");
    assert.equal(message.batchID, BATCH_ID);
    assert.equal(message.pageURL, "https://example.com/articles/post.html?ref=home#top");
    assert.deepEqual(plain(message.images), [{ url: "https://cdn.example.com/b.jpg" }]);
});

await check("uses the alternate address when preferring the largest image", async () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, {
                src: "https://cdn.example.com/small.jpg",
                attrs: { srcset: "https://cdn.example.com/small.jpg 1x, https://cdn.example.com/large.jpg 2x" }
            }));
        }
    });
    result.clickBox(0);
    const toggle = result.bar.children[2].children[0];
    toggle.checked = true;
    await result.bar.children[3].dispatch("click", { preventDefault() {} });
    assert.deepEqual(plain(result.sent[0].images), [{ url: "https://cdn.example.com/large.jpg" }]);
});

await check("reports transport failures without leaving the overlay stuck", async () => {
    const result = runPicker({
        sendMessage: () => ({ sent: 0, rejected: 0, failed: 2 }),
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
        }
    });
    result.clickBox(0);
    const save = result.bar.children[3];
    await save.dispatch("click", { preventDefault() {} });
    assert.match(result.bar.children[0].textContent, /did not open/);
    assert.equal(save.disabled, false);
});

await check("partial delivery retries only images not accepted by the host", async () => {
    let calls = 0;
    const result = runPicker({
        sendMessage: () => ++calls === 1
            ? { sent: 1, rejected: 0, failed: 1, acceptedIndexes: [0] }
            : { sent: 1, rejected: 0, failed: 0, acceptedIndexes: [0] },
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/b.jpg" }));
        }
    });
    result.clickBox(0);
    result.clickBox(1);
    const save = result.bar.children[3];
    await save.dispatch("click", { preventDefault() {} });
    assert.equal(result.boxes[0].getAttribute("aria-pressed"), "false");
    assert.equal(result.boxes[1].getAttribute("aria-pressed"), "true");
    await save.dispatch("click", { preventDefault() {} });
    assert.deepEqual(plain(result.sent[1].images), [{ url: "https://cdn.example.com/b.jpg" }]);
});

await check("reads a promise reply as well as a callback reply", async () => {
    const result = runPicker({
        replyStyle: "promise",
        sendMessage: () => ({ sent: 3, rejected: 1, failed: 0 }),
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
        }
    });
    result.clickBox(0);
    await result.bar.children[3].dispatch("click", { preventDefault() {} });
    // A promise-only mock would leave the overlay stuck at "Sending…" if the
    // picker had hardcoded the callback form, and vice versa.
    assert.match(result.bar.children[0].textContent, /Sent 3/);
    assert.equal(result.sent.length, 1);
});

await check("runs when only the chrome namespace exists", async () => {
    const result = runPicker({
        namespace: "chrome",
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/b.jpg" }));
        }
    });
    assert.equal(result.boxes.length, 2);
    result.clickBox(0);
    await result.bar.children[3].dispatch("click", { preventDefault() {} });
    assert.equal(result.sent.length, 1);
    assert.equal(result.sent[0].batchID, BATCH_ID);
    assert.equal(result.sent[0].type, "imagegallery:selection");
});

await check("Escape tears the overlay down and unbinds global listeners", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
        }
    });
    assert.equal(result.windowListeners.get("keydown").length, 1);
    result.pressEscape();
    assert.equal(result.doc.getElementById("imagegallery-picker-root"), null);
    assert.equal(result.windowListeners.get("keydown").length, 0);
});

await check("labels the overlay in the browser UI language", () => {
    const result = runPicker({
        language: "zh-TW",
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));
        }
    });
    assert.equal(result.bar.children[3].textContent, "儲存選取圖片");
    assert.match(result.bar.children[0].textContent, /已選取 0/);
});

await check("re-injection toggles the overlay off and rebinds once", () => {
    const window = { innerWidth: 1280, innerHeight: 800 };
    const doc = new StubDocument(window);
    window.document = doc;
    window.parent = window;
    const windowListeners = new Map();
    window.addEventListener = (type, handler) => {
        if (!windowListeners.has(type)) windowListeners.set(type, []);
        windowListeners.get(type).push(handler);
    };
    window.removeEventListener = (type, handler) => {
        const handlers = windowListeners.get(type) || [];
        const index = handlers.indexOf(handler);
        if (index >= 0) handlers.splice(index, 1);
    };
    window.dispatchEvent = (event) => {
        for (const handler of windowListeners.get(event.type) || []) handler(event);
    };
    window.getComputedStyle = (element) => element.computed;
    window.requestAnimationFrame = () => 1;
    window.cancelAnimationFrame = () => {};

    const container = doc.createElement("div");
    doc.documentElement.appendChild(container);
    container.appendChild(image(doc, { src: "https://cdn.example.com/a.jpg" }));

    const sandbox = {
        document: doc,
        window,
        navigator: { language: "en-US" },
        location: { href: "https://example.com/" },
        innerWidth: 1280,
        innerHeight: 800,
        getComputedStyle: window.getComputedStyle,
        addEventListener: window.addEventListener,
        removeEventListener: window.removeEventListener,
        dispatchEvent: window.dispatchEvent,
        requestAnimationFrame: window.requestAnimationFrame,
        cancelAnimationFrame: window.cancelAnimationFrame,
        setTimeout: () => 0,
        crypto: { randomUUID: () => BATCH_ID },
        URL,
        Event: class {
            constructor(type) {
                this.type = type;
            }
        },
        browser: { runtime: { sendMessage: async () => ({ sent: 0 }) } },
        console
    };
    sandbox.globalThis = sandbox;
    vm.createContext(sandbox);
    vm.runInContext(SOURCE, sandbox, { filename: "picker.js" });
    const rootSelector = '[id="imagegallery-picker-root"]';
    assert.equal(doc.documentElement.querySelectorAll(rootSelector).length, 1);
    assert.equal(windowListeners.get("keydown").length, 1);

    // Injecting again toggles the overlay off and unbinds the first instance.
    vm.runInContext(SOURCE, sandbox, { filename: "picker.js" });
    assert.equal(doc.documentElement.querySelectorAll(rootSelector).length, 0);
    assert.equal(windowListeners.get("keydown").length, 0);

    // A third injection opens a fresh overlay with exactly one handler.
    vm.runInContext(SOURCE, sandbox, { filename: "picker.js" });
    assert.equal(doc.documentElement.querySelectorAll(rootSelector).length, 1);
    assert.equal(windowListeners.get("keydown").length, 1);
});

await check("diagnostics count every skipped source", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "https://cdn.example.com/ok.jpg" }));
            container.appendChild(image(doc, { src: "data:image/png;base64,AAAA" }));
            container.appendChild(image(doc, { src: "blob:https://example.com/1" }));
            container.appendChild(image(doc, { src: "http://cdn.example.com/plain.jpg" }));
        }
    });
    const infoButton = result.bar.children[1];
    infoButton.dispatch("click", { preventDefault() {} });
    const panel = result.bar.children[5];
    assert.equal(panel.hidden, false);
    const text = panel.textContent;
    assert.match(text, /3 more images/);
    assert.match(text, /2: embedded image/);
    assert.match(text, /1: unsupported address scheme/);
});

await check("Escape closes the diagnostics panel before the overlay", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, { src: "data:image/png;base64,AAAA" }));
        }
    });
    const infoButton = result.bar.children[1];
    infoButton.dispatch("click", { preventDefault() {} });
    const panel = result.bar.children[5];
    assert.equal(panel.hidden, false);
    result.pressEscape();
    assert.equal(panel.hidden, true);
    assert.notEqual(result.doc.getElementById("imagegallery-picker-root"), null);
    assert.equal(infoButton.getAttribute("aria-expanded"), "false");
});

await check("hides highlights that scroll out of the viewport", () => {
    let target = null;
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            target = image(doc, { src: "https://cdn.example.com/a.jpg" });
            container.appendChild(target);
        }
    });
    assert.equal(result.boxes[0].hidden, false);
    // Scroll the image far above the viewport, then let the overlay resync.
    target.rect = { left: 10, top: -4000, width: 320, height: 240, right: 330, bottom: -3760 };
    result.window.dispatchEvent({ type: "scroll" });
    assert.equal(result.boxes[0].hidden, true);
});

await check("names each highlight for assistive technology", () => {
    const result = runPicker({
        build: ({ doc }) => {
            const container = doc.createElement("div");
            doc.documentElement.appendChild(container);
            container.appendChild(image(doc, {
                src: "https://cdn.example.com/a.jpg",
                attrs: { alt: "A cat on a sofa" }
            }));
            container.appendChild(image(doc, { src: "https://cdn.example.com/b.jpg" }));
        }
    });
    assert.equal(result.boxes[0].getAttribute("aria-label"), "Image 1 (Image): A cat on a sofa");
    assert.equal(result.boxes[1].getAttribute("aria-label"), "Image 2 (Image)");
});

if (failures > 0) {
    console.error(`\n${failures} picker check(s) failed`);
    process.exit(1);
}
console.log(`\n${checks.length} picker checks passed`);
