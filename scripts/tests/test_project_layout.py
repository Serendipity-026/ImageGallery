import runpy
import tempfile
import unittest
from pathlib import Path

inspect = runpy.run_path(str(Path(__file__).resolve().parents[1] / "check-project-layout.py"))["inspect"]


class ProjectLayoutTests(unittest.TestCase):
    def test_size_is_advisory_but_retired_paths_and_flat_tests_fail(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            workspace = root / "ImageGallery/Scenes/MainWindow/Workspace"
            tests = root / "ImageGalleryUITests"
            workspace.mkdir(parents=True)
            (tests / "Resources/test-fixtures").mkdir(parents=True)
            for index in range(16):
                (workspace / f"View{index}.swift").touch()
            (workspace / "View0.swift").write_text("// line\n" * 401)
            errors, notes = inspect(root)
            self.assertEqual(errors, [])
            self.assertEqual(len(notes), 2)
            workspace.rename(workspace.with_name("PhotosStyle"))
            (tests / "Example.swift").touch()
            errors, _ = inspect(root)
            self.assertEqual(len(errors), 3)
