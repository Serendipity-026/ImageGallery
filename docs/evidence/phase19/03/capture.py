"""Extend the disposable 01 fixture with filter panel checks."""
from pathlib import Path
import subprocess
import sys

study = Path(__file__).resolve().parent
dest = Path(sys.argv[1]).resolve()
subprocess.run([sys.executable, str(study.parent / '01/capture.py'), str(dest)], check=True)
path = dest / 'ImageGalleryUITests/Library/DesignLibraryTest.swift'
text = path.read_text().replace('01-', '03-')
hook = '        captureDesignWindow(name)'
assert text.count(hook) == 1
path.write_text(text.replace(hook, '''
        let size = window.frame.size
        app.buttons["libraryToolbarFilter"].click()
        let panel = app.descendants(matching: .any)["libraryFilterInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 5))
        captureDesignWindow(name + "-default")
        panel.buttons["filterMediaKind-image"].click()
        panel.buttons["filterMediaKind-video"].click()
        XCTAssertTrue(panel.staticTexts["filterMultipleTypesHint"].waitForExistence(timeout: 3))
        panel.buttons["filterUnratedOnly"].click()
        let save = panel.buttons["activeFiltersCreateSmartFolder"]
        XCTAssertTrue(save.waitForExistence(timeout: 3))
        print("FILTER", name, panel.frame, save.frame, save.isHittable)
        captureDesignWindow(name + "-active")
        let clear = panel.buttons["activeFiltersClearAll"]
        clear.click()
        XCTAssertTrue(clear.waitForNonExistence(timeout: 3))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        XCTAssertEqual(window.frame.size, size)
'''))
