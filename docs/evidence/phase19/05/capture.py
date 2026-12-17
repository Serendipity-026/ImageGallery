"""Prepare a disposable Xcode project with a fixed design fixture. Run from the Git root."""
from pathlib import Path
import shutil
import sys

source = Path.cwd()
dest = Path(sys.argv[1]).resolve()
dest.mkdir(exist_ok=False)
for name in ("ImageGallery", "ImageGalleryTests", "ImageGalleryUITests", "ImageGallerySafariExtension",
             "ImageGallery.xcodeproj", "Shared", "NativeHost", "BrowserExtensions", "scripts"):
    shutil.copytree(source / name, dest / name, ignore=shutil.ignore_patterns("xcuserdata", ".DS_Store", "__pycache__"))
for name in ("ImageGalleryInfo.plist", "ImageGallery.xctestplan"):
    shutil.copy2(source / name, dest / name)
library = dest / "ImageGallery/Scenes/Settings/Views/SettingsView+Library.swift"
key = "AppRuntimeEnvironment.libraryBackupRoot().path"
assert library.read_text().count(key) == 1
library.write_text(library.read_text().replace(key, '"/Users/Demo/Library/Application Support/ImageGallery"'))
compact = "--compact" in sys.argv[2:]
if compact:
    metrics = library.with_name("SettingsView+Body.swift")
    metrics.write_text(metrics.read_text().replace("contentWidth: CGFloat = 820", "contentWidth: CGFloat = 720")
                       .replace("contentHeight: CGFloat = 600", "contentHeight: CGFloat = 480"))
path = dest / "ImageGalleryUITests/Settings/DesignSettingsTest.swift"
for theme in ["light", "dark"]:
    code = '''
final class DesignSettingsTHEME: BaseUITestCase {
    override class var additionalLaunchArguments: [String] { ["-uitest-appearance", "THEME"] }
    func test_window() {
        app.typeKey(",", modifierFlags: .command)
        let window = app.windows.matching(NSPredicate(format: "identifier != %@", "ImageGallery.MainWindow")).firstMatch
        XCTAssertTrue(window.waitForExistence(timeout: 5))
        let size = window.frame.size
        print("SETTINGS", size)
        XCTAssertEqual(size, CGSize(width: WIDTH, height: HEIGHT))
        func capture(_ page: String) {
            XCTAssertEqual(size, window.frame.size)
            let shot = XCTAttachment(screenshot: window.screenshot())
            shot.name = "05-THEME-" + page + "-actual"
            shot.lifetime = .keepAlways
            add(shot)
        }
        for (title, page, key) in [
            ("通用","general","settingsViewModePicker"),
            ("查看","viewing","settingsThumbnailDensityPicker"),
            ("浏览器","browser","settingsInstallSafariExtensionButton"),
            ("图库","library","settingsCreateLibraryBackup")
        ] {
            window.buttons[title].click()
            XCTAssertTrue(window.descendants(matching: .any)[key].waitForExistence(timeout: 4))
            capture(page)
        }
        let title = window.staticTexts["settingsPaneTitle"]
        let original = title.frame
        let reset = window.buttons["settingsRestoreLibraryBackup"]
        // The final empty portion of the visible vertical scroll track.
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.99, dy: 0.955)).click()
        print("RESET", window.frame, reset.frame, reset.isHittable)

        let visible = NSPredicate { _, _ in
            reset.isHittable && window.frame.contains(reset.frame)
        }
        expectation(for: visible, evaluatedWith: reset)
        waitForExpectations(timeout: 4)
        XCTAssertEqual(title.frame, original)
        capture("risk")
    }
}
'''.replace("THEME", theme)
    code = code.replace("WIDTH", "720" if compact else "820").replace("HEIGHT", "480" if compact else "600")
    with path.open('a') as f:
        if theme == 'light':
            f.write('import XCTest\n')
        f.write(code)
