"""Extend the disposable 01 fixture with single-photo viewer and return checks."""
from pathlib import Path
import subprocess
import sys

study = Path(__file__).resolve().parent
dest = Path(sys.argv[1]).resolve()
subprocess.run([sys.executable, str(study.parent / '01/capture.py'), str(dest)], check=True)
path = dest / 'ImageGalleryUITests/Library/DesignLibraryTest.swift'
text = path.read_text().replace('01-', '02-')
hook = '        captureDesignWindow(name)'
assert text.count(hook) == 1
path.write_text(text.replace(hook, '''
        let original = selected.frame
        let size = window.frame.size
        captureDesignWindow(name + "-grid")
        selected.doubleClick()
        let back = app.buttons["viewerToolbarBack"]
        XCTAssertTrue(back.waitForExistence(timeout: 5))
        let info = app.buttons["viewerToolbarInspector"]
        XCTAssertTrue(info.waitForExistence(timeout: 5))
        captureDesignWindow(name + "-viewer")
        info.click()
        let panel = app.descendants(matching: .any)["photoInfoInspector"]
        XCTAssertTrue(panel.waitForExistence(timeout: 4))
        let filename = app.descendants(matching: .any)["photoInfoInspectorFilename"]
        XCTAssertTrue(filename.waitForExistence(timeout: 3))
        XCTAssertEqual(filename.value as? String, "chelsea.png")
        print("DETAIL", name, panel.frame, filename.label, filename.value ?? "")
        captureDesignWindow(name + "-open")
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertTrue(panel.waitForNonExistence(timeout: 3))
        XCTAssertTrue(back.exists)
        captureDesignWindow(name + "-closed")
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

# Do not export the local account and sandbox path from the inspector.
inspector = dest / "ImageGallery/Features/PhotoViewer/Views/Inspector/PhotoInfoInspectorView.swift"
source = inspector.read_text()
key = 'photo?.fileURL.path ?? "—"'
if source.count(key) != 1:
    raise ValueError("Review the inspector path before capturing evidence")
inspector.write_text(source.replace(key, 'photo.map { "隔离图库/原片/" + $0.filename } ?? "—"'))
