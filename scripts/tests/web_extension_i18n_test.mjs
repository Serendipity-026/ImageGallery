// Executes the localization blocks of the extension scripts in a sandbox so
// language resolution, key parity and placeholder rendering are verified by
// behavior rather than by string matching.
import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { fileURLToPath } from "node:url";

const TESTS_DIR = path.dirname(fileURLToPath(import.meta.url));
const RESOURCES = path.resolve(TESTS_DIR, "..", "..", "ImageGallerySafariExtension", "Resources");
const END_MARKER = "const text = copy[uiLanguage()] || copy.en;";
// The localization block reads the browser API namespace, so the slice has to
// start at the namespace resolution rather than at the table itself.
const NAMESPACE_PATTERN = /^.*\bconst api = .*$/m;

const checks = [];
let failures = 0;

function check(name, fn) {
    try {
        fn();
        checks.push(name);
        console.log(`  ok - ${name}`);
    } catch (error) {
        failures += 1;
        console.error(`  FAIL - ${name}`);
        console.error(`         ${error.message}`);
    }
}

function localizationBlock(file) {
    const source = fs.readFileSync(file, "utf8");
    const namespace = NAMESPACE_PATTERN.exec(source);
    assert.ok(namespace, `namespace resolution missing in ${path.basename(file)}`);
    const start = namespace.index;
    const end = source.indexOf(END_MARKER);
    assert.ok(end > start, `localization block is not terminated in ${path.basename(file)}`);
    return source.slice(start, end + END_MARKER.length);
}

function loadLocalization(file, { language = "en-US", uiLanguage = "", namespace = "browser" } = {}) {
    const sandbox = { navigator: { language }, console };
    // An empty object mirrors a browser namespace without i18n support.
    const api = uiLanguage ? { i18n: { getUILanguage: () => uiLanguage } } : {};
    if (namespace === "chrome") sandbox.chrome = api;
    else sandbox.browser = api;
    const context = vm.createContext(sandbox);
    vm.runInContext(localizationBlock(file), context);
    const extracted = vm.runInContext(
        "({ text, copy, hasFill: typeof fill === 'function' })",
        context
    );
    return {
        text: { ...extracted.text },
        copy: JSON.parse(JSON.stringify(extracted.copy)),
        hasFill: extracted.hasFill
    };
}

const PICKER = path.join(RESOURCES, "picker.js");
const BACKGROUND = path.join(RESOURCES, "background.js");

check("picker resolves English for en-US", () => {
    const { text } = loadLocalization(PICKER, { language: "en-US" });
    assert.equal(text.save, "Save selected");
    assert.equal(text.cancel, "Cancel");
});

check("picker resolves Simplified Chinese for zh-CN", () => {
    const { text } = loadLocalization(PICKER, { language: "zh-CN" });
    assert.equal(text.save, "保存选中图片");
});

check("picker resolves Traditional Chinese for zh-TW and zh-HK", () => {
    for (const language of ["zh-TW", "zh-HK", "zh-Hant"]) {
        const { text } = loadLocalization(PICKER, { language });
        assert.equal(text.save, "儲存選取圖片", `failed for ${language}`);
    }
});

check("uiLanguage prefers the namespace over navigator.language", () => {
    const { text } = loadLocalization(PICKER, { language: "en-US", uiLanguage: "zh-Hant" });
    assert.equal(text.save, "儲存選取圖片");
});

check("a Chromium-only namespace resolves the same table", () => {
    const traditional = loadLocalization(PICKER, {
        language: "en-US",
        uiLanguage: "zh-Hant",
        namespace: "chrome"
    });
    assert.equal(traditional.text.save, "儲存選取圖片");
    const simplified = loadLocalization(BACKGROUND, {
        language: "en-US",
        uiLanguage: "zh-CN",
        namespace: "chrome"
    });
    assert.equal(simplified.text.actionTitle, "选择网页图片");
});

check("unsupported languages fall back to English", () => {
    for (const language of ["fr-FR", "de", ""]) {
        const { text } = loadLocalization(PICKER, { language });
        assert.equal(text.save, "Save selected", `failed for ${language}`);
    }
});

check("locale tables share one key set", () => {
    const { copy } = loadLocalization(PICKER);
    const reference = Object.keys(copy.en).sort();
    for (const locale of ["zh-Hans", "zh-Hant"]) {
        assert.deepEqual(Object.keys(copy[locale]).sort(), reference, `${locale} keys differ`);
    }
});

check("placeholders match across locales", () => {
    const { copy } = loadLocalization(PICKER);
    const placeholders = (value) => (value.match(/\{\d+\}/g) || []).sort().join(",");
    for (const key of Object.keys(copy.en)) {
        const expected = placeholders(copy.en[key]);
        for (const locale of ["zh-Hans", "zh-Hant"]) {
            assert.equal(placeholders(copy[locale][key]), expected, `${locale}.${key} placeholders differ`);
        }
    }
});

check("fill renders positional placeholders", () => {
    const { text } = loadLocalization(PICKER, { language: "zh-CN" });
    const sandbox = { navigator: { language: "zh-CN" }, browser: {}, console };
    const context = vm.createContext(sandbox);
    vm.runInContext(localizationBlock(PICKER), context);
    const render = vm.runInContext("fill", context);
    assert.equal(render(text.selected, 2, 5), "已选择 2 / 5 张");
    // Missing arguments keep the placeholder instead of printing "undefined".
    assert.equal(render("{0} of {1}", 3), "3 of {1}");
});

check("no user-facing literals escape the table", () => {
    for (const file of [PICKER, BACKGROUND]) {
        const source = fs.readFileSync(file, "utf8");
        const withoutTable = source.replace(localizationBlock(file), "");
        const cjk = withoutTable.match(/[\u4e00-\u9fff]/g);
        assert.equal(cjk, null, `${path.basename(file)} still has hardcoded CJK text outside the table`);
    }
});

check("background localizes the menu and action titles", () => {
    const simplified = loadLocalization(BACKGROUND, { language: "zh-CN" }).text;
    assert.equal(simplified.menuTitle, "保存图片到 ImageGallery");
    assert.equal(simplified.actionTitle, "选择网页图片");
    const traditional = loadLocalization(BACKGROUND, { language: "zh-TW" }).text;
    assert.equal(traditional.menuTitle, "儲存圖片到 ImageGallery");
    const english = loadLocalization(BACKGROUND, { language: "en-GB" }).text;
    assert.equal(english.actionTitle, "Pick images on this page");
});

if (failures > 0) {
    console.error(`\n${failures} localization check(s) failed`);
    process.exit(1);
}
console.log(`\n${checks.length} localization checks passed`);
