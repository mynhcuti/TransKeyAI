import UIKit
import TransKeyCore

final class KeyboardRowsView: UIView {
    var onKeyAction: ((KeyAction) -> Void)?
    var onConfigureGlobeButton: ((UIButton) -> Void)?
    var onKeyPreview: ((KeyButton, String?) -> Void)?
    var onCursorMove: ((Int) -> Void)?
    var onTrackpadStateChanged: ((Bool) -> Void)?

    private let verticalStack = UIStackView()
    private var activeButtons: [KeyButton] = []
    private var heightConstraint: NSLayoutConstraint?

    private var renderedPage: KeyboardPage?
    private var renderedNeedsGlobeKey: Bool?
    private var renderedReturnKeyTitle: String?
    private var renderedPrimaryReturn: Bool?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupUI() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = KeyboardTheme.keyboardBackground

        verticalStack.translatesAutoresizingMaskIntoConstraints = false
        verticalStack.axis = .vertical
        verticalStack.distribution = .fillEqually
        verticalStack.spacing = 9
        addSubview(verticalStack)

        let height = heightAnchor.constraint(equalToConstant: 216)
        height.priority = .defaultHigh
        heightConstraint = height

        NSLayoutConstraint.activate([
            verticalStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            verticalStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            verticalStack.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            verticalStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            height,
        ])
    }

    /// Adapts keyboard row height and vertical spacing for Normal vs Translation mode
    /// and Portrait vs Landscape (compact height) orientations without rebuilding key buttons.
    func applyLayoutMetrics(_ metrics: TranslationLayoutMetrics) {
        heightConstraint?.constant = CGFloat(metrics.keyboardRowsHeight)
        verticalStack.spacing = metrics.isCompactHeight ? 6 : 9
    }

    /// Updates keyboard rows efficiently: rebuilds the view hierarchy only when page,
    /// Globe visibility, or Return title changes; otherwise updates Shift state in-place
    /// so hold-to-repeat Backspace and touch tracking are never interrupted.
    func render(
        page: KeyboardPage,
        shiftState: ShiftState,
        needsGlobeKey: Bool,
        returnKeyTitle: String,
        isPrimaryReturnAction: Bool = false
    ) {
        let needsStructuralRebuild =
            renderedPage != page
            || renderedNeedsGlobeKey != needsGlobeKey
            || renderedReturnKeyTitle != returnKeyTitle
            || renderedPrimaryReturn != isPrimaryReturnAction

        if !needsStructuralRebuild {
            updateShiftState(shiftState)
            return
        }

        renderedPage = page
        renderedNeedsGlobeKey = needsGlobeKey
        renderedReturnKeyTitle = returnKeyTitle
        renderedPrimaryReturn = isPrimaryReturnAction

        rebuildRows(
            page: page,
            shiftState: shiftState,
            needsGlobeKey: needsGlobeKey,
            returnKeyTitle: returnKeyTitle,
            isPrimaryReturnAction: isPrimaryReturnAction
        )
    }

    func updateShiftState(_ shiftState: ShiftState) {
        for button in activeButtons {
            button.applyVisualState(shiftState: shiftState)
        }
    }

    func stopAllRepeatingKeys() {
        activeButtons.forEach { $0.stopRepeating() }
    }

    private func rebuildRows(
        page: KeyboardPage,
        shiftState: ShiftState,
        needsGlobeKey: Bool,
        returnKeyTitle: String,
        isPrimaryReturnAction: Bool
    ) {
        stopAllRepeatingKeys()
        activeButtons.removeAll()

        verticalStack.arrangedSubviews.forEach { subview in
            verticalStack.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }

        let rows = KeyboardLayout.rows(
            for: page,
            shiftState: shiftState,
            needsGlobeKey: needsGlobeKey,
            returnKeyTitle: returnKeyTitle
        )

        for (rowIndex, rowDefinitions) in rows.enumerated() {
            let rowContainer = UIView()
            rowContainer.translatesAutoresizingMaskIntoConstraints = false

            let rowStack = UIStackView()
            rowStack.translatesAutoresizingMaskIntoConstraints = false
            rowStack.axis = .horizontal
            rowStack.spacing = 5
            rowStack.alignment = .fill
            rowContainer.addSubview(rowStack)

            // Center row 2 (a-l) slightly like native iOS QWERTY
            let horizontalInset: CGFloat = (page == .letters && rowIndex == 1) ? 16 : 0
            NSLayoutConstraint.activate([
                rowStack.leadingAnchor.constraint(equalTo: rowContainer.leadingAnchor, constant: horizontalInset),
                rowStack.trailingAnchor.constraint(equalTo: rowContainer.trailingAnchor, constant: -horizontalInset),
                rowStack.topAnchor.constraint(equalTo: rowContainer.topAnchor),
                rowStack.bottomAnchor.constraint(equalTo: rowContainer.bottomAnchor),
            ])

            var firstButton: KeyButton?
            for definition in rowDefinitions {
                let button = KeyButton(
                    definition: definition,
                    isPrimaryReturnAction: definition.action == .returnKey && isPrimaryReturnAction
                )
                button.applyVisualState(shiftState: shiftState)

                if case .nextKeyboard = definition.action {
                    onConfigureGlobeButton?(button)
                } else {
                    button.onTap = { [weak self] in
                        self?.onKeyAction?(definition.action)
                    }
                }

                if case .backspace = definition.action {
                    button.onRepeatTrigger = { [weak self] in
                        self?.onKeyAction?(.backspace)
                    }
                }

                if case .character = definition.action {
                    button.onKeyPreview = { [weak self] keyBtn, previewText in
                        self?.onKeyPreview?(keyBtn, previewText)
                    }
                }

                if case .space = definition.action {
                    button.onCursorMove = { [weak self] delta in
                        self?.onCursorMove?(delta)
                    }
                    button.onTrackpadStateChanged = { [weak self] active in
                        self?.onTrackpadStateChanged?(active)
                    }
                }

                rowStack.addArrangedSubview(button)
                activeButtons.append(button)

                if let anchorButton = firstButton {
                    let ratio = definition.widthMultiplier / anchorButton.definition.widthMultiplier
                    button.widthAnchor.constraint(
                        equalTo: anchorButton.widthAnchor,
                        multiplier: ratio
                    ).isActive = true
                } else {
                    firstButton = button
                }
            }

            verticalStack.addArrangedSubview(rowContainer)
        }
    }
}
