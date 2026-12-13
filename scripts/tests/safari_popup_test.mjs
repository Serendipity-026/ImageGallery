import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

// Keep Safari's read-only extraction aligned with the existing picker rules.
const picker = fs.readFileSync('ImageGallerySafariExtension/Resources/picker.js', 'utf8');
const scanner = fs.readFileSync('ImageGallerySafariExtension/Resources/scanner.js', 'utf8');
const candidateRules = source => source.slice(source.indexOf('    function parseCandidateURL'), source.indexOf('    const entries = collected.candidates;') === -1 ? source.indexOf('    return {\n        candidates: collected.candidates') : source.indexOf('    const entries = collected.candidates;'));
assert.equal(candidateRules(scanner), candidateRules(picker));

class Element {
    constructor() { this.children = []; this.listeners = {}; this.dataset = {}; this.attributes = {}; this.textContent = ''; this.disabled = false; this.checked = true; }
    setAttribute(name, value) { this.attributes[name] = value; }
    append(...children) { this.children.push(...children); }
    replaceChildren() { this.children = []; }
    addEventListener(name, fn) { this.listeners[name] = fn; }
    querySelector(selector) { return selector === '.mark' ? this.children[1] : null; }
    async click() { if (!this.disabled) await this.listeners.click?.(); }
}
const popupHTML = fs.readFileSync('ImageGallerySafariExtension/Resources/popup.html', 'utf8');
function popupElements() {
    return Object.fromEntries([...popupHTML.matchAll(/\sid="([^"]+)"/g)].map(([, id]) => [id, new Element()]));
}
const ids = popupElements();
const candidates = Array.from({ length: 3 }, (_, i) => ({ url: `https://cdn.example.com/${i}.jpg`, alternateURL: i === 0 ? 'https://cdn.example.com/original.jpg' : null }));
let request;
const browser = {
    tabs: { query: async () => [{ id: 9, url: 'https://example.com/post', title: 'Test page' }] },
    scripting: {
        executeScript: async ({ target, files, func }) => {
            assert.equal(target.tabId, 9);
            if (func) return [{ result: 'https://example.com/cover.png' }];
            assert.equal(files[0], 'scanner.js');
            return [{ result: { candidates, postMode: true, missing: 1, pageURL: 'https://example.com/post' } }];
        }
    },
    runtime: {
        sendMessage: async value => {
            request = value;
            if (value.type === 'imagegallery:webpage') return { accepted: true, opened: true };
            return { sent: 1, failed: 1, rejected: 0, acceptedIndexes: [0] };
        }
    }
};
const sandbox = { browser, document: { getElementById: id => ids[id], createElement: () => new Element() }, crypto: { randomUUID: () => '11111111-2222-3333-4444-555555555555' }, setTimeout, clearTimeout, console };
sandbox.globalThis = sandbox;
vm.runInNewContext(fs.readFileSync('ImageGallerySafariExtension/Resources/popup.js', 'utf8'), sandbox);
await new Promise(resolve => setImmediate(resolve));
assert.equal(ids.images.children.length, 3);
assert.equal(ids.subtitle.textContent, '当前帖子的图片');
assert.match(ids.message.textContent, /1 张帖子图片尚未加载/);
assert.equal(ids.count.textContent, '已选 3 / 3');
await ids.images.children[1].click();
assert.equal(ids.count.textContent, '已选 2 / 3');
assert.match(ids.message.textContent, /1 张帖子图片尚未加载/);
await ids.images.children[0].children[0].listeners.error();
assert.equal(ids.images.children[0].children[0].hidden, true);
assert.equal(ids.images.children[0].children[2].hidden, false);
await ids.save.click();
assert.deepEqual(JSON.parse(JSON.stringify(request.images)), [{ url: 'https://cdn.example.com/original.jpg' }, { url: 'https://cdn.example.com/2.jpg' }]);
assert.equal(request.pageURL, 'https://example.com/post');
assert.equal(ids.count.textContent, '已选 1 / 3');
assert.match(ids.message.textContent, /已发送 1 张，1 张未确认/);
console.log('Safari popup scan, selection, handoff and partial delivery checks passed');

await ids['save-page'].click();
assert.deepEqual(JSON.parse(JSON.stringify(request)), {
    type: 'imagegallery:webpage', pageURL: 'https://example.com/post',
    title: 'Test page', coverURL: 'https://example.com/cover.png'
});
assert.equal(ids['save-page'].disabled, false);
assert.equal(ids.count.textContent, '已选 1 / 3');
assert.match(ids.message.textContent, /网页已发送/);

const manyIds = popupElements();
const manyCandidates = Array.from({ length: 25 }, (_, i) => ({ url: `https://cdn.example.com/${i}.jpg` }));
const manyBrowser = { ...browser, scripting: { executeScript: async () => [{ result: { candidates: manyCandidates, postMode: true, pageURL: 'https://example.com/post' } }] } };
const manySandbox = { ...sandbox, browser: manyBrowser, document: { getElementById: id => manyIds[id], createElement: () => new Element() } };
manySandbox.globalThis = manySandbox;
vm.runInNewContext(fs.readFileSync('ImageGallerySafariExtension/Resources/popup.js', 'utf8'), manySandbox);
await new Promise(resolve => setImmediate(resolve));
assert.equal(manyIds.count.textContent, '已选 20 / 25');
await manyIds.images.children[0].click();
await manyIds.images.children[24].click();
await manyIds.images.children[1].click();
await manyIds['select-all'].click();
assert.equal(manyIds.count.textContent, '已选 20 / 25');
assert.equal(manyIds.images.children[24].attributes['aria-pressed'], 'true');
console.log('Safari popup preserves manually selected images when filling a batch');
