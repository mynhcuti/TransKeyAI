import UIKit
import TransKeyCore

/// Compact top toolbar displayed in Normal Vietnamese Keyboard mode.
/// Provides mode switching into Translation Mode, VI -> ZH variant toggle, Telex toggle,
/// live composing text preview, and an explicit manual Translate CTA.
final class TranslationToolbarView: UIView {
    var onOpenTranslationMode: (() -> Void)?
    var onToggleTargetLanguage: (() -> Void)?
    var onSelectTargetLanguage: ((TargetLanguage) -> Void)?
    var onToggleTelex: (() -> Void)?
    var onTapTranslate: (() -> Void)?

    private let modeButton = UIButton(type: .system)
    private let languageButton = UIButton(type: .system)
    private let telexButton = UIButton(type: .system)
    private let previewLabel = UILabel()
    private let translateButton = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)
    private var heightConstraint: NSLayoutConstraint?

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
        backgroundColor = KeyboardTheme.surfaceBackground

        let bottomDivider = UIView()
        bottomDivider.translatesAutoresizingMaskIntoConstraints = false
        bottomDivider.backgroundColor = KeyboardTheme.surfaceBorder
        addSubview(bottomDivider)

        // Translation Mode toggle button
        modeButton.translatesAutoresizingMaskIntoConstraints = false
        modeButton.setImage(UIImage(systemName: "character.bubble"), for: .normal)
        modeButton.tintColor = KeyboardTheme.accent
        modeButton.backgroundColor = KeyboardTheme.accentSoft
        modeButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        modeButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 7, bottom: 5, right: 7)
        modeButton.accessibilityLabel = "Open Translation Mode"
        modeButton.accessibilityHint = "Switches to the Vietnamese-to-Chinese translation workspace"
        modeButton.addTarget(self, action: #selector(modeTapped), for: .touchUpInside)

        // Language direction pill: VI -> Target Language (1-tap menu picker)
        languageButton.translatesAutoresizingMaskIntoConstraints = false
        languageButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        languageButton.setTitleColor(KeyboardTheme.keyForeground, for: .normal)
        languageButton.backgroundColor = KeyboardTheme.secondaryButtonBackground
        languageButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        languageButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 8, bottom: 5, right: 8)
        languageButton.accessibilityHint = "Choose target translation language"
        languageButton.showsMenuAsPrimaryAction = true

        // Telex toggle pill
        telexButton.translatesAutoresizingMaskIntoConstraints = false
        telexButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        telexButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        telexButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 7, bottom: 5, right: 7)
        telexButton.accessibilityHint = "Toggles Vietnamese Telex typing mode"
        telexButton.addTarget(self, action: #selector(telexTapped), for: .touchUpInside)

        // Live composing preview / status label
        previewLabel.translatesAutoresizingMaskIntoConstraints = false
        previewLabel.font = .systemFont(ofSize: 12, weight: .regular)
        previewLabel.textColor = KeyboardTheme.secondaryText
        previewLabel.lineBreakMode = .byTruncatingHead
        previewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        previewLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Explicit Translate CTA (disabled when empty, translating, or in secure fields)
        translateButton.translatesAutoresizingMaskIntoConstraints = false
        translateButton.setTitle("Translate", for: .normal)
        translateButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        translateButton.setTitleColor(.white, for: .normal)
        translateButton.setTitleColor(KeyboardTheme.disabledButtonForeground, for: .disabled)
        translateButton.backgroundColor = KeyboardTheme.accent
        translateButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        translateButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 11, bottom: 6, right: 11)
        translateButton.accessibilityLabel = "Translate Vietnamese to Chinese"
        translateButton.accessibilityHint = "Translates your current Vietnamese text on demand"
        translateButton.addTarget(self, action: #selector(translateTapped), for: .touchUpInside)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = .white
        spinner.hidesWhenStopped = true
        translateButton.addSubview(spinner)

        let stack = UIStackView(arrangedSubviews: [
            modeButton,
            languageButton,
            telexButton,
            previewLabel,
            translateButton,
        ])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 5
        addSubview(stack)

        [modeButton, languageButton, telexButton, translateButton].forEach {
            $0.setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        let height = heightAnchor.constraint(equalToConstant: 44)
        height.priority = .defaultHigh
        heightConstraint = height

        NSLayoutConstraint.activate([
            height,
            stack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            stack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            stack.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            stack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -5),

            spinner.centerXAnchor.constraint(equalTo: translateButton.centerXAnchor),
            spinner.centerYAnchor.constraint(equalTo: translateButton.centerYAnchor),

            bottomDivider.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomDivider.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomDivider.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomDivider.heightAnchor.constraint(equalToConstant: 0.5),
        ])
    }

    func applyLayoutMetrics(_ metrics: TranslationLayoutMetrics) {
        heightConstraint?.constant = CGFloat(metrics.headerHeight)
    }

    func update(
        targetLanguage: TargetLanguage,
        telexEnabled: Bool,
        bufferPreview: String,
        canTranslate: Bool,
        isTranslating: Bool,
        isSecureField: Bool,
        isMockMode: Bool
    ) {
        languageButton.setTitle("VI → \(targetLanguage.shortCode)", for: .normal)
        languageButton.accessibilityLabel = "Vietnamese to \(targetLanguage.displayName)"
        languageButton.menu = UIMenu(
            title: "Target Language",
            children: TargetLanguage.allCases.map { language in
                UIAction(
                    title: language.displayName,
                    state: language == targetLanguage ? .on : .off
                ) { [weak self] _ in
                    if let onSelect = self?.onSelectTargetLanguage {
                        onSelect(language)
                    } else {
                        self?.onToggleTargetLanguage?()
                    }
                }
            }
        )

        telexButton.setTitle(telexEnabled ? "Telex" : "ABC", for: .normal)
        telexButton.backgroundColor = telexEnabled ? KeyboardTheme.accentSoft : KeyboardTheme.secondaryButtonBackground
        telexButton.setTitleColor(telexEnabled ? KeyboardTheme.accent : KeyboardTheme.secondaryText, for: .normal)

        modeButton.isEnabled = !isSecureField
        modeButton.alpha = isSecureField ? 0.45 : 1.0

        if isSecureField {
            previewLabel.text = "Password field — translation paused"
            applyTranslateButtonState(enabled: false, loading: false)
            return
        }

        applyTranslateButtonState(enabled: canTranslate, loading: isTranslating)

        if bufferPreview.isEmpty {
            previewLabel.text = isMockMode ? "TransKey AI · Mock" : "Type Vietnamese…"
        } else {
            previewLabel.text = bufferPreview
        }
    }

    private func applyTranslateButtonState(enabled: Bool, loading: Bool) {
        if loading {
            translateButton.isEnabled = false
            translateButton.backgroundColor = KeyboardTheme.accent
            translateButton.setTitle("       ", for: .normal)
            spinner.startAnimating()
        } else if enabled {
            translateButton.isEnabled = true
            translateButton.backgroundColor = KeyboardTheme.accent
            spinner.stopAnimating()
            translateButton.setTitle("Translate", for: .normal)
        } else {
            translateButton.isEnabled = false
            translateButton.backgroundColor = KeyboardTheme.disabledButtonBackground
            spinner.stopAnimating()
            translateButton.setTitle("Translate", for: .normal)
        }
    }

    @objc private func modeTapped() {
        onOpenTranslationMode?()
    }

    @objc private func languageTapped() {
        onToggleTargetLanguage?()
    }

    @objc private func telexTapped() {
        onToggleTelex?()
    }

    @objc private func translateTapped() {
        onTapTranslate?()
    }
}
