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
photos = Path(__file__).resolve().parent / "photos"
names = ["coffee.png", "apollo.jpg", "rocket.jpg", "chelsea.png", "gravel.png", "grass.png"]
for name in names:
    shutil.copy2(photos / name, dest / "ImageGallery" / name)

def replace(path, old, new):
    target = dest / "ImageGallery/App" / path
    text = target.read_text()
    if text.count(old) != 1:
        raise ValueError(f"Check capture hook in {path}")
    target.write_text(text.replace(old, new))

replace("MainWindowReopenBridge.swift", "libraryMinimum : 1470", "libraryMinimum : 1440")
replace("MainWindowReopenBridge.swift", "500 : 923", "500 : 900")
replace("AppRuntimeEnvironment.swift", "            var urls = try (1...count).map { index in", '''
            if isUITesting(), ProcessInfo.processInfo.arguments.contains("-design-library") {
                return try ["coffee.png", "apollo.jpg", "rocket.jpg", "chelsea.png", "gravel.png", "grass.png"].map { name in
                    guard let source = Bundle.main.url(forResource: name, withExtension: nil) else {
                        throw CocoaError(.fileNoSuchFile)
                    }
                    let target = fixtureDirectory.appendingPathComponent(name)
                    try Data(contentsOf: source).write(to: target, options: .atomic)
                    return target
                }
            }
            var urls = try (1...count).map { index in''')
tests = """import XCTest

extension BaseUITestCase {
    func captureLibrary(_ name: String) {
        let window = app.windows["ImageGallery.MainWindow"]
        XCTAssertTrue(window.waitForExistence(timeout: 10))
        let cells = app.groups.matching(NSPredicate(format: "identifier BEGINSWITH 'photoCell-'"))
        let selected = cells.matching(NSPredicate(format: "label == %@", "chelsea.png")).firstMatch
        XCTAssertTrue(selected.waitForExistence(timeout: 10))
        if name.contains("wide") {
            print("INITIAL", name, selected.frame)
            let slider = app.sliders["libraryThumbnailZoomSlider"]
            let initial = String(describing: slider.value)
            app.buttons["libraryToolbarZoomIn"].click()
            app.buttons["libraryToolbarZoomOut"].click()
            XCTAssertEqual(String(describing: slider.value), initial)
        }
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate { _, _ in
            selected.exists && selected.isHittable && selected.frame.width < 260
                && selected.frame.midX > window.frame.minX + 400
        }, object: nil)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 15), .completed)
        selected.click()
        print("DESIGN", name, window.frame, cells.allElementsBoundByIndex.map { $0.label })
        captureDesignWindow(name)
    }
}
"""
for width in ["wide", "narrow"]:
    for theme in ["light", "dark"]:
        args = '["-design-library", "1", "-uitest-appearance", "' + theme + '"'
        if width == "narrow":
            args += ', "-uitest-narrow-window", "1"'
        tests += f"""
final class Design{width.title()}{theme.title()}Test: BaseUITestCase {{
    override class var requiresUITestImportFixture: Bool {{ true }}
    override class var additionalLaunchArguments: [String] {{ {args}] }}
    func test_compare() {{ captureLibrary("01-{width}-{theme}-before") }}
}}
"""
(dest / "ImageGalleryUITests/Library/DesignLibraryTest.swift").write_text(tests)
