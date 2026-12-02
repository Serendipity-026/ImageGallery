(() => {
    "use strict";
    const api = globalThis.browser || globalThis.chrome;
    const limit = 20;
    const $ = (id) => document.getElementById(id);
    const images = $("images"), message = $("message"), subtitle = $("subtitle"), count = $("count"), save = $("save"), selectAll = $("select-all"), refresh = $("refresh"), original = $("original");
    let entries = [], selected = new Set(), pageURL = "", busy = false, scanMessage = "";

    function update() {
        count.textContent = `已选 ${selected.size} / ${entries.length}`;
        save.disabled = busy || selected.size === 0;
        refresh.disabled = busy;
        selectAll.disabled = busy || entries.length === 0;
        selectAll.textContent = selected.size === Math.min(entries.length, limit) && selected.size > 0 ? "取消全选" : "全选";
        for (const button of images.children) {
            const index = Number(button.dataset.index);
            const checked = selected.has(index);
            button.setAttribute("aria-pressed", String(checked));
            button.setAttribute("aria-label", accessibleName(button.dataset.name, index, checked));
            button.querySelector(".mark").textContent = checked ? "✓" : "";
            button.disabled = busy;
        }
    }
    function accessibleName(name, index, checked) {
        const state = checked ? "已选" : "未选";
        return `${name || `图片 ${index + 1}`} · 第 ${index + 1} 张 · ${state}`;
    }
    function imageName(entry, index) {
        try {
            const url = new URL(entry.url);
            if (url.protocol !== "http:" && url.protocol !== "https:") return "";
            const last = decodeURIComponent(url.pathname.split("/").filter(Boolean).pop() || "");
            return last.length > 0 && last.length <= 60 ? last : "";
        } catch { return ""; }
    }
    function draw() {
        images.replaceChildren();
        entries.forEach((entry, index) => {
            const button = document.createElement("button");
            button.type = "button"; button.className = "image"; button.dataset.index = String(index);
            button.dataset.name = imageName(entry, index);
            button.setAttribute("aria-label", accessibleName(button.dataset.name, index, false));
            const img = document.createElement("img"); img.src = entry.url; img.alt = ""; img.loading = "lazy";
            const fallback = document.createElement("span"); fallback.className = "fallback"; fallback.textContent = "预览不可用"; fallback.hidden = true;
            img.addEventListener("error", () => { img.hidden = true; fallback.hidden = false; });
            const mark = document.createElement("span"); mark.className = "mark"; mark.setAttribute("aria-hidden", "true");
            button.append(img, mark, fallback);
            button.addEventListener("click", () => {
                if (selected.has(index)) selected.delete(index);
                else if (selected.size < limit) selected.add(index);
                else { message.textContent = `每次最多选择 ${limit} 张，请先取消其他图片。`; return; }
                message.textContent = scanMessage; update();
            });
            images.append(button);
        });
        update();
    }
    function failureMessage(reason) {
        switch (reason) {
        case "hostMissing": return "未找到浏览器连接组件。请在 ImageGallery 设置的浏览器页面重新安装。";
        case "hostForbidden": return "浏览器拒绝连接。请在 ImageGallery 设置的浏览器页面重新登记连接组件。";
        case "hostUnreachable": return "连接组件未响应。请在 ImageGallery 设置的浏览器页面检查安装状态。";
        case "unsupported-image-url": return "图片地址不受支持，请尝试选择其他图片。";
        case "unsupported-page-url": return "当前网页地址不受支持。";
        case "open-failed": return "无法打开 ImageGallery，请检查应用安装和连接组件。";
        default: return "未能发送图片。请检查 ImageGallery 的浏览器连接设置。";
        }
    }
    async function scan() {
        busy = true; entries = []; selected.clear(); pageURL = ""; scanMessage = ""; images.replaceChildren();
        message.textContent = "正在查找图片…"; subtitle.textContent = "扫描当前网页"; update();
        try {
            const [tab] = await api.tabs.query({ active: true, currentWindow: true });
            if (!tab?.id) throw new Error("no-tab");
            const results = await api.scripting.executeScript({ target: { tabId: tab.id }, files: ["scanner.js"] });
            const result = results?.[0]?.result;
            if (!result || !Array.isArray(result.candidates)) throw new Error("no-result");
            entries = result.candidates; pageURL = result.pageURL;
            subtitle.textContent = result.postMode ? "当前帖子的图片" : "当前网页的可见图片";
            if (result.postMode) entries.slice(0, limit).forEach((_, i) => selected.add(i));
            scanMessage = result.missing ? `还有 ${result.missing} 张帖子图片尚未加载，显示结果可能不完整。` : entries.length ? (entries.length > limit ? `每次最多保存 ${limit} 张，可分批选择。` : "点击缩略图选择要保存的图片。") : "没有找到可保存的图片，请滚动页面或打开帖子后重新扫描。";
            message.textContent = scanMessage;
        } catch {
            message.textContent = "无法扫描此页面。请确认已允许扩展访问此网站，然后重新扫描。";
            subtitle.textContent = "扫描未完成";
        } finally { busy = false; draw(); }
    }
    selectAll.addEventListener("click", () => {
        if (selected.size === Math.min(entries.length, limit) && selected.size > 0) selected.clear();
        else { for (let i = 0; i < entries.length && selected.size < limit; i++) selected.add(i); }
        update();
    });
    refresh.addEventListener("click", scan);
    save.addEventListener("click", async () => {
        const indexes = [...selected].sort((a, b) => a - b);
        if (!indexes.length || busy) return;
        busy = true; message.textContent = "正在发送，请稍候…"; update();
        let timer;
        try {
            const request = api.runtime.sendMessage({ type: "imagegallery:selection", batchID: crypto.randomUUID(), pageURL, images: indexes.map((i) => ({ url: original.checked && entries[i].alternateURL || entries[i].url })) });
            const response = await Promise.race([request, new Promise((resolve) => { timer = setTimeout(() => resolve(null), 20000); })]);
            if (!response) message.textContent = "连接超时，部分图片可能已发送；请先在 ImageGallery 中确认，再重试。";
            else {
                const { sent = 0, failed = 0, rejected = 0, acceptedIndexes = [] } = response;
                const valid = acceptedIndexes.length === sent && new Set(acceptedIndexes).size === sent && acceptedIndexes.every((i) => Number.isInteger(i) && i >= 0 && i < indexes.length);
                if (valid) acceptedIndexes.forEach((i) => selected.delete(indexes[i]));
                if (sent && valid) message.textContent = `已发送 ${sent} 张${failed || rejected ? `，${failed + rejected} 张未确认` : ""}；请在 ImageGallery 中确认导入。`;
                else if (sent) message.textContent = "部分图片可能已发送；请先在 ImageGallery 中确认，再重新选择。";
                else message.textContent = failureMessage(response.reason);
            }
        } catch { message.textContent = "连接失败，请确认 ImageGallery 已打开后重试。"; }
        finally { clearTimeout(timer); busy = false; update(); }
    });
    $("save-page").addEventListener("click", async () => {
        if (busy) return;
        busy = true; $("save-page").disabled = true; message.textContent = "正在发送网页…"; update();
        try {
            const [tab] = await api.tabs.query({ active: true, currentWindow: true });
            if (!tab?.id || !tab.url) throw new Error("no-tab");
            let coverURL;
            try {
                const result = await api.scripting.executeScript({ target: { tabId: tab.id }, func: () => {
                    const meta = document.querySelector('meta[property="og:image"], meta[name="twitter:image"]');
                    try { return meta?.content ? new URL(meta.content, document.baseURI).href : null; } catch { return null; }
                }});
                coverURL = result?.[0]?.result;
            } catch { /* A page can still be saved without a cover. */ }
            const response = await api.runtime.sendMessage({ type: "imagegallery:webpage", pageURL: tab.url, title: tab.title || "", coverURL });
            message.textContent = response?.accepted && response?.opened !== false ? "网页已发送，请在 ImageGallery 中确认保存。" : failureMessage(response?.reason);
        } catch { message.textContent = "连接失败，请确认 ImageGallery 已打开后重试。"; }
        finally { busy = false; $("save-page").disabled = false; update(); }
    });
    scan();
})();
