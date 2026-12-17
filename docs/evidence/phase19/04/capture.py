"""Extend the disposable 01 fixture with single-photo viewer and return checks."""
from pathlib import Path
import subprocess
import sys

study = Path(__file__).resolve().parent
dest = Path(sys.argv[1]).resolve()
subprocess.run([sys.executable, str(study.parent / '01/capture.py'), str(dest)], check=True)
path = dest / 'ImageGalleryUITests/Library/DesignLibraryTest.swift'
text = path.read_text().replace('01-', '04-')
hook = '        captureDesignWindow(name)'
assert text.count(hook) == 1
path.write_text(text.replace(hook, '''
        let original = selected.frame
        let size = window.frame.size
        captureDesignWindow(name + "-grid")
        selected.doubleClick()
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        let zoomIn = app.buttons["viewerToolbarZoomIn"]
        XCTAssertTrue(zoomIn.waitForExistence(timeout: 5))
        captureDesignWindow(name + "-fit")
        zoomIn.click()
        captureDesignWindow(name + "-zoom")
        let feedback = app.descendants(matching: .any)["viewerZoomFeedback"]
        XCTAssertTrue(feedback.waitForNonExistence(timeout: 4))
        back.click()
        XCTAssertTrue(selected.waitForExistence(timeout: 5))
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        captureDesignWindow(name + "-return")
        XCTAssertEqual(window.frame.size, size)
        XCTAssertEqual(selected.frame.width, original.width, accuracy: 1)
        XCTAssertEqual(selected.frame.height, original.height, accuracy: 1)
        print("RETURN", name, original, selected.frame)
        XCTAssertEqual(selected.frame.minX, original.minX, accuracy: 1)
        XCTAssertEqual(selected.frame.minY, original.minY, accuracy: 1)
'''))
