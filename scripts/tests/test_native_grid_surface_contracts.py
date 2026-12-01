import unittest
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parents[2]
GRID_SOURCE = (
    REPO_ROOT
    / "ImageGallery"
    / "Scenes"
    / "MainWindow"
    / "PhotosStyle"
    / "Grid"
    / "NativePhotosCollectionGrid.swift"
)


class NativeGridSurfaceContractTests(unittest.TestCase):
    """The AppKit grid must stay transparent so the page content canvas shows through.

    NSCollectionView fills itself with an opaque control background as soon as it
    becomes a scroll view's document view, and AppKit re-enables the scroll view's
    own background at the same time. Either paint would hide the SwiftUI content
    canvas and make the grid look like window chrome.
    """

    def setUp(self):
        self.source = GRID_SOURCE.read_text(encoding="utf-8")

    def test_collection_and_scroll_view_stay_transparent(self):
        self.assertIn("collectionView.backgroundColors = [NSColor.clear]", self.source)
        self.assertNotIn("drawsBackground = true", self.source)

    def test_background_settings_are_applied_after_installing_the_document_view(self):
        background_index = self.source.index(
            "collectionView.backgroundColors = [NSColor.clear]"
        )
        document_view_index = self.source.index("scrollView.documentView = collectionView")
        draws_background_index = self.source.index(
            "scrollView.drawsBackground = false", document_view_index
        )
        self.assertLess(
            background_index,
            document_view_index,
            "the collection background must be cleared before the document view is installed",
        )
        self.assertLess(
            document_view_index,
            draws_background_index,
            "the scroll view background must be disabled after the document view is installed",
        )


if __name__ == "__main__":
    unittest.main()
