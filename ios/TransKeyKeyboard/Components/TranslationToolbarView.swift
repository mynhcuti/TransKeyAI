import UIKit
import TransKeyCore

final class TranslationToolbarView: UIView {
    var onToggleTargetLanguage: (() -> Void)?
    var onToggleTelex: (() -> Void)?
    var onTapTranslate: (() -> Void)?

    private let languageButton = UIButton(type: .system)
    private let telexButton = UIButton(type: .system)
    private let previewLabel = UILabel()
    private let translateButton = UIButton(type: .system)
    private let spinner = UIActivityIndicatorView(style: .medium)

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

        // Language selector pill: VI -> ZH
        languageButton.translatesAutoresizingMaskIntoConstraints = false
        languageButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        languageButton.setTitleColor(KeyboardTheme.keyForeground, for: .normal)
        languageButton.backgroundColor = KeyboardTheme.accentSoft
        languageButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        languageButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 9, bottom: 5, right: 9)
        languageButton.accessibilityHint = "Switches between Simplified and Traditional Chinese"
        languageButton.addTarget(self, action: #selector(languageTapped), for: .touchUpInside)

        // Telex toggle pill
        telexButton.translatesAutoresizingMaskIntoConstraints = false
        telexButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        telexButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        telexButton.contentEdgeInsets = UIEdgeInsets(top: 5, left: 7, bottom: 5, right: 7)
        telexButton.accessibilityHint = "Toggles Vietnamese Telex typing mode"
        telexButton.addTarget(self, action: #selector(telexTapped), for: .touchUpInside)

        // Live preview / status label
        previewLabel.translatesAutoresizingMaskIntoConstraints = false
        previewLabel.font = .systemFont(ofSize: 12, weight: .regular)
        previewLabel.textColor = KeyboardTheme.secondaryText
        previewLabel.lineBreakMode = .byTruncatingHead
        previewLabel.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        previewLabel.setContentHuggingPriority(.defaultLow, for: .horizontal)

        // Primary Translate CTA
        translateButton.translatesAutoresizingMaskIntoConstraints = false
        translateButton.setTitle("Translate", for: .normal)
        translateButton.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        translateButton.setTitleColor(.white, for: .normal)
        translateButton.backgroundColor = KeyboardTheme.accent
        translateButton.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        translateButton.contentEdgeInsets = UIEdgeInsets(top: 6, left: 12, bottom: 6, right: 12)
        translateButton.addTarget(self, action: #selector(translateTapped), for: .touchUpInside)

        spinner.translatesAutoresizingMaskIntoConstraints = false
        spinner.color = .white
        spinner.hidesWhenStopped = true
        translateButton.addSubview(spinner)

        let stack = UIStackView(arrangedSubviews: [languageButton, telexButton, previewLabel, translateButton])
        stack.translatesAutoresizingMaskIntoConstraints = false
        stack.axis = .horizontal
        stack.alignment = .center
        stack.spacing = 6
        addSubview(stack)

        languageButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        telexButton.setContentCompressionResistancePriority(.required, for: .horizontal)
        translateButton.setContentCompressionResistancePriority(.required, for: .horizontal)

        NSLayoutConstraint.activate([
            heightAnchor.constraint(equalToConstant: 44),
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

    func update(
        targetLanguage: TargetLanguage,
        telexEnabled: Bool,
        bufferPreview: String,
        isTranslating: Bool,
        isSecureField: Bool,
        isMockMode: Bool
    ) {
        languageButton.setTitle("VI → \(targetLanguage.shortCode)", for: .normal)
        languageButton.accessibilityLabel = "Vietnamese to \(targetLanguage.displayName)"

        telexButton.setTitle(telexEnabled ? "Telex" : "ABC", for: .normal)
        telexButton.backgroundColor = telexEnabled ? KeyboardTheme.accentSoft : KeyboardTheme.surfaceBorder
        telexButton.setTitleColor(telexEnabled ? KeyboardTheme.accent : KeyboardTheme.secondaryText, for: .normal)

        if isSecureField {
            previewLabel.text = "Password field — translation paused"
            translateButton.isEnabled = false
            translateButton.alpha = 0.4
            spinner.stopAnimating()
            translateButton.setTitle("Translate", for: .normal)
            return
        }

        translateButton.alpha = 1.0
        if isTranslating {
            translateButton.isEnabled = false
            translateButton.setTitle("       ", for: .normal)
            spinner.startAnimating()
        } else {
            translateButton.isEnabled = true
            spinner.stopAnimating()
            translateButton.setTitle("Translate", for: .normal)
        }

        if bufferPreview.isEmpty {
            previewLabel.text = isMockMode ? "Demo mode" : "Type Vietnamese..."
        } else {
            previewLabel.text = bufferPreview
        }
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
