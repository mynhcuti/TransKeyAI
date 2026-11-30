import UIKit
import TransKeyCore

final class KeyButton: UIButton {
    let definition: KeyDefinition
    private var currentShiftState: ShiftState = .off
    private var repeatTimer: Timer?
    private var didTriggerRepeat: Bool = false

    /// Called on normal key tap (suppressed for Backspace when a long-press repeat already fired).
    var onTap: (() -> Void)?
    /// Called repeatedly while holding Backspace.
    var onRepeatTrigger: (() -> Void)?

    init(definition: KeyDefinition) {
        self.definition = definition
        super.init(frame: .zero)
        configureAppearance()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        stopRepeating()
    }

    private func configureAppearance() {
        translatesAutoresizingMaskIntoConstraints = false
        layer.cornerRadius = KeyboardTheme.keyCornerRadius
        layer.shadowColor = KeyboardTheme.keyShadow.cgColor
        layer.shadowOpacity = 1.0
        layer.shadowOffset = CGSize(width: 0, height: 1)
        layer.shadowRadius = 0.5
        layer.masksToBounds = false

        accessibilityLabel = definition.accessibilityLabel
        setTitleColor(KeyboardTheme.keyForeground, for: .normal)
        tintColor = KeyboardTheme.keyForeground

        let fontSize: CGFloat
        if case .character = definition.action {
            fontSize = 21
        } else {
            fontSize = 15
        }
        titleLabel?.font = .systemFont(ofSize: fontSize, weight: definition.isSystemKey ? .medium : .regular)
        titleLabel?.adjustsFontSizeToFitWidth = true
        titleLabel?.minimumScaleFactor = 0.75

        applyVisualState(shiftState: .off)

        if case .nextKeyboard = definition.action {
            // Globe button target is configured directly by KeyboardViewController
        } else if case .backspace = definition.action {
            addTarget(self, action: #selector(handleBackspaceDown), for: .touchDown)
            addTarget(self, action: #selector(handleBackspaceUpInside), for: .touchUpInside)
            addTarget(self, action: #selector(handleBackspaceCancel), for: [.touchUpOutside, .touchCancel])
        } else {
            addTarget(self, action: #selector(handleStandardTap), for: .touchUpInside)
        }
    }

    func applyVisualState(shiftState: ShiftState) {
        currentShiftState = shiftState

        switch definition.action {
        case .shift:
            let symbolName: String
            switch shiftState {
            case .off: symbolName = "shift"
            case .shifted: symbolName = "shift.fill"
            case .capsLock: symbolName = "capslock.fill"
            }
            setImage(UIImage(systemName: symbolName), for: .normal)
            setTitle(nil, for: .normal)

        case .backspace:
            setImage(UIImage(systemName: "delete.left"), for: .normal)
            setTitle(nil, for: .normal)

        case .nextKeyboard:
            setImage(UIImage(systemName: "globe"), for: .normal)
            setTitle(nil, for: .normal)

        case .character(let raw):
            let display = shiftState.isUppercase ? raw.uppercased() : raw.lowercased()
            setImage(nil, for: .normal)
            setTitle(display, for: .normal)
            accessibilityLabel = display

        default:
            setImage(nil, for: .normal)
            setTitle(definition.title, for: .normal)
        }

        if !isHighlighted {
            backgroundColor = restingBackgroundColor()
        }
    }

    private func restingBackgroundColor() -> UIColor {
        if case .shift = definition.action {
            return currentShiftState.isUppercase
                ? KeyboardTheme.keyBackground
                : KeyboardTheme.systemKeyBackground
        }
        return definition.isSystemKey
            ? KeyboardTheme.systemKeyBackground
            : KeyboardTheme.keyBackground
    }

    override var isHighlighted: Bool {
        didSet {
            UIView.animate(withDuration: 0.06, delay: 0, options: [.allowUserInteraction, .beginFromCurrentState]) {
                self.transform = self.isHighlighted ? CGAffineTransform(scaleX: 0.96, y: 0.96) : .identity
                self.backgroundColor = self.isHighlighted
                    ? KeyboardTheme.keyHighlightedBackground
                    : self.restingBackgroundColor()
            }
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        layer.shadowColor = KeyboardTheme.keyShadow.cgColor
        if !isHighlighted {
            backgroundColor = restingBackgroundColor()
        }
    }

    @objc private func handleStandardTap() {
        onTap?()
    }

    @objc private func handleBackspaceDown() {
        stopRepeating()
        didTriggerRepeat = false
        repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.42, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.didTriggerRepeat = true
            self.onRepeatTrigger?()
            self.repeatTimer = Timer.scheduledTimer(withTimeInterval: 0.085, repeats: true) { [weak self] _ in
                self?.onRepeatTrigger?()
            }
        }
    }

    @objc private func handleBackspaceUpInside() {
        let alreadyRepeated = didTriggerRepeat
        stopRepeating()
        if !alreadyRepeated {
            onTap?()
        }
    }

    @objc private func handleBackspaceCancel() {
        stopRepeating()
    }

    func stopRepeating() {
        repeatTimer?.invalidate()
        repeatTimer = nil
        didTriggerRepeat = false
    }
}
