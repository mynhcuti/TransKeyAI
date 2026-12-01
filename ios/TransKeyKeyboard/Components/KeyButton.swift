import UIKit
import TransKeyCore

final class KeyButton: UIButton {
    let definition: KeyDefinition
    private var currentShiftState: ShiftState = .off
    private var isPrimaryReturnAction: Bool = false
    private var repeatTimer: Timer?
    private var didTriggerRepeat: Bool = false

    // Spacebar trackpad state
    private var isTrackpadActive: Bool = false
    private var suppressNextSpaceTap: Bool = false
    private var lastTrackpadX: CGFloat = 0
    private static let trackpadStepPoints: CGFloat = 10

    /// Called on normal key tap (suppressed for Backspace when a long-press repeat already fired).
    var onTap: (() -> Void)?
    /// Called repeatedly while holding Backspace.
    var onRepeatTrigger: (() -> Void)?
    /// Called on touch down/up for character keys so the keyboard renders a floating native key pop-up.
    var onKeyPreview: ((KeyButton, String?) -> Void)?
    /// Called while dragging horizontally in Spacebar trackpad mode.
    var onCursorMove: ((Int) -> Void)?
    /// Called when Spacebar trackpad mode begins or ends (for subtle haptic feedback).
    var onTrackpadStateChanged: ((Bool) -> Void)?

    init(definition: KeyDefinition, isPrimaryReturnAction: Bool = false) {
        self.definition = definition
        self.isPrimaryReturnAction = isPrimaryReturnAction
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
        } else if case .character = definition.action {
            addTarget(self, action: #selector(handleCharacterDown), for: .touchDown)
            addTarget(self, action: #selector(handleCharacterUpInside), for: .touchUpInside)
            addTarget(self, action: #selector(handleCharacterCancel), for: [.touchUpOutside, .touchCancel])
        } else if case .space = definition.action {
            addTarget(self, action: #selector(handleSpaceTap), for: .touchUpInside)
            let longPress = UILongPressGestureRecognizer(target: self, action: #selector(handleSpaceTrackpad(_:)))
            longPress.minimumPressDuration = 0.28
            longPress.allowableMovement = 24
            longPress.cancelsTouchesInView = false
            addGestureRecognizer(longPress)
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

        if case .returnKey = definition.action, isPrimaryReturnAction {
            setTitleColor(.white, for: .normal)
            tintColor = .white
            titleLabel?.font = .systemFont(ofSize: 15, weight: .semibold)
        } else {
            setTitleColor(KeyboardTheme.keyForeground, for: .normal)
            tintColor = KeyboardTheme.keyForeground
        }

        if !isHighlighted {
            backgroundColor = restingBackgroundColor()
        }
    }

    private func restingBackgroundColor() -> UIColor {
        if case .returnKey = definition.action, isPrimaryReturnAction {
            return KeyboardTheme.accent
        }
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

    @objc private func handleCharacterDown() {
        onKeyPreview?(self, currentTitle)
    }

    @objc private func handleCharacterUpInside() {
        onKeyPreview?(self, nil)
        onTap?()
    }

    @objc private func handleCharacterCancel() {
        onKeyPreview?(self, nil)
    }

    @objc private func handleSpaceTap() {
        if suppressNextSpaceTap || isTrackpadActive {
            suppressNextSpaceTap = false
            return
        }
        onTap?()
    }

    @objc private func handleSpaceTrackpad(_ gesture: UILongPressGestureRecognizer) {
        let currentX = gesture.location(in: self).x
        switch gesture.state {
        case .began:
            isTrackpadActive = true
            suppressNextSpaceTap = true
            lastTrackpadX = currentX
            setTitle("◀  di chuyển con trỏ  ▶", for: .normal)
            titleLabel?.font = .systemFont(ofSize: 12, weight: .medium)
            backgroundColor = KeyboardTheme.accentSoft
            onTrackpadStateChanged?(true)

        case .changed:
            guard isTrackpadActive else { return }
            let deltaX = currentX - lastTrackpadX
            let steps = Int(deltaX / Self.trackpadStepPoints)
            if steps != 0 {
                lastTrackpadX += CGFloat(steps) * Self.trackpadStepPoints
                onCursorMove?(steps)
            }

        case .ended, .cancelled, .failed:
            isTrackpadActive = false
            setTitle(definition.title, for: .normal)
            titleLabel?.font = .systemFont(ofSize: 15, weight: .regular)
            backgroundColor = restingBackgroundColor()
            onTrackpadStateChanged?(false)

        default:
            break
        }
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
