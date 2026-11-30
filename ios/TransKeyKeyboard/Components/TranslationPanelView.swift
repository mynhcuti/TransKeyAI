import UIKit
import TransKeyCore

final class TranslationPanelView: UIView {
    var onInsert: ((String) -> Void)?
    var onReplace: ((String) -> Void)?
    var onEdit: (() -> Void)?
    var onRetry: ((String) -> Void)?
    var onCancel: (() -> Void)?
    var onDismiss: (() -> Void)?

    private var currentOriginal: String = ""
    private var currentTranslated: String = ""

    private let cardView = UIView()
    private let statusBanner = UIView()
    private let statusIcon = UIImageView()
    private let statusSpinner = UIActivityIndicatorView(style: .medium)
    private let statusLabel = UILabel()

    private let originalHeaderLabel = UILabel()
    private let originalTextLabel = UILabel()
    private let translationHeaderLabel = UILabel()
    private let translationTextLabel = UILabel()
    private let contentStack = UIStackView()
    private let actionsStack = UIStackView()

    private let insertButton = UIButton(type: .system)
    private let replaceButton = UIButton(type: .system)
    private let editButton = UIButton(type: .system)
    private let retryButton = UIButton(type: .system)
    private let cancelButton = UIButton(type: .system)
    private let dismissButton = UIButton(type: .system)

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

        cardView.translatesAutoresizingMaskIntoConstraints = false
        cardView.backgroundColor = KeyboardTheme.surfaceBackground
        cardView.layer.cornerRadius = KeyboardTheme.panelCornerRadius
        cardView.layer.borderWidth = 0.5
        cardView.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
        addSubview(cardView)

        // Status banner
        statusBanner.translatesAutoresizingMaskIntoConstraints = false
        statusBanner.layer.cornerRadius = 8

        statusIcon.translatesAutoresizingMaskIntoConstraints = false
        statusIcon.contentMode = .scaleAspectFit

        statusSpinner.translatesAutoresizingMaskIntoConstraints = false
        statusSpinner.hidesWhenStopped = true

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 12, weight: .medium)
        statusLabel.numberOfLines = 2

        let bannerStack = UIStackView(arrangedSubviews: [statusIcon, statusSpinner, statusLabel])
        bannerStack.translatesAutoresizingMaskIntoConstraints = false
        bannerStack.axis = .horizontal
        bannerStack.alignment = .center
        bannerStack.spacing = 6
        statusBanner.addSubview(bannerStack)

        NSLayoutConstraint.activate([
            statusIcon.widthAnchor.constraint(equalToConstant: 16),
            statusIcon.heightAnchor.constraint(equalToConstant: 16),
            bannerStack.leadingAnchor.constraint(equalTo: statusBanner.leadingAnchor, constant: 8),
            bannerStack.trailingAnchor.constraint(equalTo: statusBanner.trailingAnchor, constant: -8),
            bannerStack.topAnchor.constraint(equalTo: statusBanner.topAnchor, constant: 6),
            bannerStack.bottomAnchor.constraint(equalTo: statusBanner.bottomAnchor, constant: -6),
        ])

        // Text labels
        configureCaption(originalHeaderLabel, text: "Original (VI)")
        configureBody(originalTextLabel, weight: .regular, size: 13, color: KeyboardTheme.secondaryText)

        configureCaption(translationHeaderLabel, text: "Translation (ZH)")
        configureBody(translationTextLabel, weight: .semibold, size: 15, color: KeyboardTheme.keyForeground)

        // Action buttons
        configureActionButton(insertButton, title: "Insert", primary: true, action: #selector(handleInsert))
        configureActionButton(replaceButton, title: "Replace", primary: true, action: #selector(handleReplace))
        configureActionButton(editButton, title: "Edit", primary: false, action: #selector(handleEdit))
        configureActionButton(retryButton, title: "Retry", primary: false, action: #selector(handleRetry))
        configureActionButton(cancelButton, title: "Cancel", primary: false, action: #selector(handleCancel))
        configureActionButton(dismissButton, title: "Close", primary: false, action: #selector(handleDismiss))

        actionsStack.translatesAutoresizingMaskIntoConstraints = false
        actionsStack.axis = .horizontal
        actionsStack.distribution = .fillEqually
        actionsStack.spacing = 6
        [insertButton, replaceButton, editButton, retryButton, cancelButton, dismissButton].forEach {
            actionsStack.addArrangedSubview($0)
        }

        contentStack.translatesAutoresizingMaskIntoConstraints = false
        contentStack.axis = .vertical
        contentStack.spacing = 4
        [
            statusBanner,
            originalHeaderLabel,
            originalTextLabel,
            translationHeaderLabel,
            translationTextLabel,
            actionsStack,
        ].forEach { contentStack.addArrangedSubview($0) }
        contentStack.setCustomSpacing(8, after: translationTextLabel)
        contentStack.setCustomSpacing(8, after: originalTextLabel)
        contentStack.setCustomSpacing(6, after: statusBanner)

        cardView.addSubview(contentStack)

        NSLayoutConstraint.activate([
            cardView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            cardView.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            cardView.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            cardView.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -4),

            contentStack.leadingAnchor.constraint(equalTo: cardView.leadingAnchor, constant: 10),
            contentStack.trailingAnchor.constraint(equalTo: cardView.trailingAnchor, constant: -10),
            contentStack.topAnchor.constraint(equalTo: cardView.topAnchor, constant: 8),
            contentStack.bottomAnchor.constraint(equalTo: cardView.bottomAnchor, constant: -8),
        ])
    }

    func render(state: TranslationState) {
        hideAllControls()

        switch state {
        case .idle:
            isHidden = true
            return

        case .translating(let original):
            isHidden = false
            currentOriginal = original
            currentTranslated = ""

            statusBanner.isHidden = false
            statusBanner.backgroundColor = KeyboardTheme.accentSoft
            statusSpinner.startAnimating()
            statusLabel.textColor = KeyboardTheme.accent
            statusLabel.text = "Translating Vietnamese to Chinese..."

            showOriginal(original)
            cancelButton.isHidden = false

        case .success(let original, let translated, let targetLanguage):
            isHidden = false
            currentOriginal = original
            currentTranslated = translated

            showOriginal(original)
            translationHeaderLabel.text = "Translation (\(targetLanguage.shortCode))"
            translationHeaderLabel.isHidden = false
            translationTextLabel.text = translated
            translationTextLabel.isHidden = false

            insertButton.isHidden = false
            replaceButton.isHidden = false
            editButton.isHidden = false
            retryButton.isHidden = false

        case .failed(let original, let message):
            isHidden = false
            currentOriginal = original
            currentTranslated = ""

            showBanner(
                icon: "exclamationmark.triangle.fill",
                text: message,
                bg: KeyboardTheme.errorBackground,
                fg: KeyboardTheme.errorForeground
            )
            showOriginal(original)
            retryButton.isHidden = false
            editButton.isHidden = false
            dismissButton.isHidden = false

        case .offline(let original):
            isHidden = false
            currentOriginal = original
            currentTranslated = ""

            showBanner(
                icon: "wifi.slash",
                text: "No internet connection. Your text is safe — retry once online.",
                bg: KeyboardTheme.warningBackground,
                fg: KeyboardTheme.warningForeground
            )
            showOriginal(original)
            retryButton.isHidden = false
            editButton.isHidden = false
            dismissButton.isHidden = false

        case .emptyInput:
            isHidden = false
            currentOriginal = ""
            currentTranslated = ""

            showBanner(
                icon: "text.cursor",
                text: "Type Vietnamese text first, then tap Translate.",
                bg: KeyboardTheme.accentSoft,
                fg: KeyboardTheme.accent
            )
            dismissButton.isHidden = false

        case .fullAccessUnavailable(let original):
            isHidden = false
            currentOriginal = original ?? ""
            currentTranslated = ""

            showBanner(
                icon: "lock.shield",
                text: "Allow Full Access in Settings → Keyboards → TransKey AI to enable online translation. Normal typing still works.",
                bg: KeyboardTheme.warningBackground,
                fg: KeyboardTheme.warningForeground
            )
            if let original, !original.isEmpty {
                showOriginal(original)
            }
            dismissButton.isHidden = false
        }
    }

    func showInlineNotice(_ message: String) {
        showBanner(
            icon: "info.circle.fill",
            text: message,
            bg: KeyboardTheme.warningBackground,
            fg: KeyboardTheme.warningForeground
        )
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        cardView.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
    }

    // MARK: - Helpers

    private func hideAllControls() {
        statusBanner.isHidden = true
        statusIcon.isHidden = true
        statusSpinner.stopAnimating()
        originalHeaderLabel.isHidden = true
        originalTextLabel.isHidden = true
        translationHeaderLabel.isHidden = true
        translationTextLabel.isHidden = true

        [insertButton, replaceButton, editButton, retryButton, cancelButton, dismissButton].forEach {
            $0.isHidden = true
        }
    }

    private func showOriginal(_ text: String) {
        originalHeaderLabel.isHidden = false
        originalTextLabel.text = text
        originalTextLabel.isHidden = false
    }

    private func showBanner(icon: String, text: String, bg: UIColor, fg: UIColor) {
        statusBanner.isHidden = false
        statusBanner.backgroundColor = bg
        statusIcon.isHidden = false
        statusIcon.image = UIImage(systemName: icon)
        statusIcon.tintColor = fg
        statusLabel.textColor = fg
        statusLabel.text = text
    }

    private func configureCaption(_ label: UILabel, text: String) {
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = text
        label.font = .systemFont(ofSize: 10, weight: .semibold)
        label.textColor = KeyboardTheme.secondaryText
    }

    private func configureBody(_ label: UILabel, weight: UIFont.Weight, size: CGFloat, color: UIColor) {
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: size, weight: weight)
        label.textColor = color
        label.numberOfLines = 2
        label.lineBreakMode = .byTruncatingTail
    }

    private func configureActionButton(_ button: UIButton, title: String, primary: Bool, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 13, weight: .semibold)
        button.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        button.heightAnchor.constraint(equalToConstant: 32).isActive = true

        if primary {
            button.backgroundColor = KeyboardTheme.accent
            button.setTitleColor(.white, for: .normal)
        } else {
            button.backgroundColor = KeyboardTheme.surfaceBorder
            button.setTitleColor(KeyboardTheme.keyForeground, for: .normal)
        }

        button.addTarget(self, action: action, for: .touchUpInside)
    }

    // MARK: - Actions

    @objc private func handleInsert() {
        guard !currentTranslated.isEmpty else { return }
        onInsert?(currentTranslated)
    }

    @objc private func handleReplace() {
        guard !currentTranslated.isEmpty else { return }
        onReplace?(currentTranslated)
    }

    @objc private func handleEdit() {
        onEdit?()
    }

    @objc private func handleRetry() {
        guard !currentOriginal.isEmpty else { return }
        onRetry?(currentOriginal)
    }

    @objc private func handleCancel() {
        onCancel?()
    }

    @objc private func handleDismiss() {
        onDismiss?()
    }
}
