import Foundation
import Testing
@testable import ImageGallery

struct WebImportLocalizationTests {
    @Test(arguments: ["en", "zh-Hans", "zh-Hant"])
    func batchConfirmationFormatsCountAndSource(language: String) throws {
        let url = try #require(Bundle.main.url(forResource: language, withExtension: "lproj"))
        let localized = try #require(Bundle(url: url))
        let format = localized.localizedString(forKey: "webImportBatchConfirmMessage", value: nil, table: nil)
        let message = String(format: format, Int64(23), "images.example.com")
        let expected = [
            "en": "23 images from images.example.com are requesting to be saved to your library. Downloading starts only after you confirm.",
            "zh-Hans": "23 张来自 images.example.com 的图片请求保存到图库。确认后才会开始下载。",
            "zh-Hant": "23 張來自 images.example.com 的圖片請求儲存到圖庫。確認後才會開始下載。"
        ]
        #expect(message == expected[language])
    }
}
