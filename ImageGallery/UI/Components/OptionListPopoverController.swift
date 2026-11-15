//
//  OptionListPopoverController.swift
//  ImageGallery
//
//  Generic AppKit popover for choosing one item from an option list.
//  Item rendering, lifecycle helpers, and testing hooks live in sibling extensions.
//
import AppKit

/// Presents a single-selection option list with accent-highlighted selected rows.
final class OptionListPopoverController<T: OptionListItem>: NSViewController {
    /// Called after the user chooses a new option.
    var onSelect: ((T) -> Void)?

    /// Currently selected item. Updates row visuals immediately when changed.
    var currentItem: T {
        didSet {
            guard oldValue != currentItem else { return }
            refreshSelectionVisuals()
        }
    }

    /// Minimum popover width.
    let minWidth: CGFloat

    let stackView: NSStackView

    init(currentItem: T, minWidth: CGFloat = 140) {
        self.currentItem = currentItem
        self.minWidth = minWidth
        self.stackView = NSStackView()
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("not implemented") }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    /// Handles row selection and dismisses after a short confirmation delay.
    @objc func handleItemClick(_ sender: NSClickGestureRecognizer) {
        guard let rowView = sender.view as? OptionItemView<T> else { return }
        let selectedItem = rowView.item
        currentItem = selectedItem
        onSelect?(selectedItem)
        // Keep the selection visible briefly before the popover closes.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.view.window?.contentViewController?.dismiss(nil)
        }
    }

    /// Builds the AppKit host view and option stack.
    override func loadView() {
        let container = NSView()
        container.translatesAutoresizingMaskIntoConstraints = false

        let visualEffect = NSVisualEffectView.popoverHost()
        visualEffect.translatesAutoresizingMaskIntoConstraints = false

        stackView.orientation = .vertical
        stackView.alignment = .leading
        stackView.spacing = 2
        stackView.translatesAutoresizingMaskIntoConstraints = false

        for item in T.allCases {
            let row = makeOptionItem(for: item)
            stackView.addArrangedSubview(row)
        }

        visualEffect.addSubview(stackView)
        container.addSubview(visualEffect)

        NSLayoutConstraint.activate([
            visualEffect.leadingAnchor.constraint(equalTo: container.leadingAnchor),
            visualEffect.trailingAnchor.constraint(equalTo: container.trailingAnchor),
            visualEffect.topAnchor.constraint(equalTo: container.topAnchor),
            visualEffect.bottomAnchor.constraint(equalTo: container.bottomAnchor),
            stackView.leadingAnchor.constraint(equalTo: visualEffect.leadingAnchor, constant: 12),
            stackView.trailingAnchor.constraint(equalTo: visualEffect.trailingAnchor, constant: -12),
            stackView.topAnchor.constraint(equalTo: visualEffect.topAnchor, constant: 4),
            stackView.bottomAnchor.constraint(equalTo: visualEffect.bottomAnchor, constant: -4)
        ])

        self.view = container
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        // AppKit popovers can remain open while display preferences change.
        // Repaint the selected row immediately instead of waiting for another
        // user selection to make its state readable.
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(accessibilityDisplayPreferencesDidChange),
            name: .imageGalleryAccessibilityDisplayPreferencesDidChange,
            object: nil
        )
    }

    @objc private func accessibilityDisplayPreferencesDidChange() {
        refreshSelectionVisuals()
    }

}
