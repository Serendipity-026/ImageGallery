const nativeHost = "com.iridescent.ImageGallery.WebCollectionExtension";
const menuID = "save-image-to-imagegallery";

browser.runtime.onInstalled.addListener(() => {
    browser.contextMenus.create({
        id: menuID,
        title: "保存图片到 ImageGallery",
        contexts: ["image"]
    });
});

browser.contextMenus.onClicked.addListener(async (info, tab) => {
    if (info.menuItemId !== menuID || typeof info.srcUrl !== "string") {
        return;
    }

    try {
        const imageURL = new URL(info.srcUrl);
        const pageURL = tab?.url ? new URL(tab.url) : null;
        if (imageURL.protocol !== "https:" || (pageURL && pageURL.protocol !== "https:")) {
            return;
        }

        await browser.runtime.sendNativeMessage(nativeHost, {
            imageURL: imageURL.href,
            pageURL: pageURL?.href ?? null
        });
    } catch {
        // The browser ignores unavailable or malformed image targets.
    }
});
