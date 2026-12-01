import UIKit
import TransKeyCore

/// Compact, native iOS Translation Mode workspace integrated above the keyboard rows.
/// Displays:
/// 1. Compact header (TransKey AI branding, Translation mode indicator, Mock badge, VI -> ZH direction, Keyboard switch).
/// 2. Multiline scrollable Vietnamese input area + explicit Translate CTA (disabled when empty or in-flight).
/// 3. Multiline selectable Chinese translation result area (empty, loading, stale, translated, failed, unavailable).
/// 4. Contextual result actions (Insert, Replace, Retry, Clear).
/// Automatically switches between stacked (Portrait) and side-by-side (Landscape compact height) panes.
final class TranslationPanelView: UIView {
    var onCloseTranslationMode: (() -> Void)?
    var onToggleTargetLanguage: (() -> Void)?
    var onSelectTargetLanguage: ((TargetLanguage) -> Void)?
    var onCycleTone: (() -> Void)?
    var onToggleTelex: (() -> Void)?
    var onTranslate: (() -> Void)?
    var onInsert: (() -> Void)?
    var onReplace: (() -> Void)?
    var onCopy: (() -> Void)?
    var onRetry: (() -> Void)?
    var onClear: (() -> Void)?

    // Header controls
    private let headerContainer = UIView()
    private let brandLabel = UILabel()
    private let modeBadgeLabel = UILabel()
    private let mockBadgeLabel = UILabel()
    private let directionButton = UIButton(type: .system)
    private let toneButton = UIButton(type: .system)
    private let telexButton = UIButton(type: .system)
    private let keyboardModeButton = UIButton(type: .system)

    // Adaptive input + result panes
    private let panesStack = UIStackView()

    private let inputPaneView = UIView()
    private let inputCaptionLabel = UILabel()
    private let translateButton = UIButton(type: .system)
    private let translateSpinner = UIActivityIndicatorView(style: .medium)
    private let inputTextView = UITextView()
    private let inputPlaceholderLabel = UILabel()

    private let resultPaneView = UIView()
    private let resultCaptionLabel = UILabel()
    private let resultTextView = UITextView()
    private let resultPlaceholderLabel = UILabel()

    // Status banner
    private let statusBanner = UIView()
    private let statusIcon = UIImageView()
    private let statusSpinner = UIActivityIndicatorView(style: .medium)
    private let statusLabel = UILabel()

    // Action buttons
    private let actionsStack = UIStackView()
    private let insertButton = UIButton(type: .system)
    private let replaceButton = UIButton(type: .system)
    private let copyButton = UIButton(type: .system)
    private let retryButton = UIButton(type: .system)
    private let clearButton = UIButton(type: .system)
    private var isPulseAnimating = false

    // Dynamic height constraints for portrait/landscape adaptation
    private var headerHeightConstraint: NSLayoutConstraint?
    private var inputHeightConstraint: NSLayoutConstraint?
    private var resultHeightConstraint: NSLayoutConstraint?
    private var actionBarHeightConstraint: NSLayoutConstraint?

    override init(frame: CGRect) {
        super.init(frame: frame)
        setupUI()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    // MARK: - Setup

    private func setupUI() {
        translatesAutoresizingMaskIntoConstraints = false
        backgroundColor = KeyboardTheme.surfaceBackground

        let bottomDivider = UIView()
        bottomDivider.translatesAutoresizingMaskIntoConstraints = false
        bottomDivider.backgroundColor = KeyboardTheme.surfaceBorder
        addSubview(bottomDivider)

        configureHeader()
        configureInputPane()
        configureResultPane()
        configureStatusBanner()
        configureActionsBar()

        panesStack.translatesAutoresizingMaskIntoConstraints = false
        panesStack.axis = .vertical
        panesStack.distribution = .fill
        panesStack.spacing = 5
        panesStack.addArrangedSubview(inputPaneView)
        panesStack.addArrangedSubview(resultPaneView)

        let rootStack = UIStackView(arrangedSubviews: [
            headerContainer,
            panesStack,
            statusBanner,
            actionsStack,
        ])
        rootStack.translatesAutoresizingMaskIntoConstraints = false
        rootStack.axis = .vertical
        rootStack.spacing = 5
        addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            rootStack.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            rootStack.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            rootStack.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),

            bottomDivider.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomDivider.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomDivider.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomDivider.heightAnchor.constraint(equalToConstant: 0.5),
        ])
    }

    private func configureHeader() {
        headerContainer.translatesAutoresizingMaskIntoConstraints = false

        brandLabel.translatesAutoresizingMaskIntoConstraints = false
        brandLabel.text = "TransKey AI"
        brandLabel.font = .systemFont(ofSize: 12, weight: .bold)
        brandLabel.textColor = KeyboardTheme.keyForeground
        brandLabel.setContentCompressionResistancePriority(.defaultHigh, for: .horizontal)

        configureBadge(modeBadgeLabel, text: "Translate", bg: KeyboardTheme.accentSoft, fg: KeyboardTheme.accent)
        configureBadge(mockBadgeLabel, text: "Mock", bg: KeyboardTheme.warningBackground, fg: KeyboardTheme.warningForeground)
        mockBadgeLabel.isHidden = true

        directionButton.translatesAutoresizingMaskIntoConstraints = false
        directionButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        directionButton.setTitleColor(KeyboardTheme.keyForeground, for: .normal)
        directionButton.backgroundColor = KeyboardTheme.secondaryButtonBackground
        directionButton.layer.cornerRadius = 6
        directionButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 7, bottom: 4, right: 7)
        directionButton.accessibilityHint = "Choose target translation language"
        directionButton.showsMenuAsPrimaryAction = true

        toneButton.translatesAutoresizingMaskIntoConstraints = false
        toneButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        toneButton.setTitleColor(KeyboardTheme.accent, for: .normal)
        toneButton.backgroundColor = KeyboardTheme.accentSoft
        toneButton.layer.cornerRadius = 6
        toneButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        toneButton.accessibilityHint = "Cycles translation tone between Natural, Casual, Polite, and Gaming"
        toneButton.addTarget(self, action: #selector(handleCycleTone), for: .touchUpInside)

        telexButton.translatesAutoresizingMaskIntoConstraints = false
        telexButton.titleLabel?.font = .systemFont(ofSize: 11, weight: .semibold)
        telexButton.layer.cornerRadius = 6
        telexButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 6, bottom: 4, right: 6)
        telexButton.accessibilityHint = "Toggles Vietnamese Telex typing mode"
        telexButton.addTarget(self, action: #selector(handleToggleTelex), for: .touchUpInside)

        keyboardModeButton.translatesAutoresizingMaskIntoConstraints = false
        keyboardModeButton.setImage(UIImage(systemName: "keyboard.chevron.compact.down"), for: .normal)
        keyboardModeButton.tintColor = KeyboardTheme.keyForeground
        keyboardModeButton.backgroundColor = KeyboardTheme.secondaryButtonBackground
        keyboardModeButton.layer.cornerRadius = 6
        keyboardModeButton.contentEdgeInsets = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        keyboardModeButton.accessibilityLabel = "Switch to Normal Keyboard"
        keyboardModeButton.accessibilityHint = "Collapses translation mode and returns to the normal Vietnamese keyboard"
        keyboardModeButton.addTarget(self, action: #selector(handleCloseMode), for: .touchUpInside)

        let spacer = UIView()
        spacer.translatesAutoresizingMaskIntoConstraints = false
        spacer.setContentHuggingPriority(.defaultLow, for: .horizontal)

        let headerStack = UIStackView(arrangedSubviews: [
            brandLabel,
            modeBadgeLabel,
            mockBadgeLabel,
            spacer,
            directionButton,
            toneButton,
            telexButton,
            keyboardModeButton,
        ])
        headerStack.translatesAutoresizingMaskIntoConstraints = false
        headerStack.axis = .horizontal
        headerStack.alignment = .center
        headerStack.spacing = 4
        headerContainer.addSubview(headerStack)

        [modeBadgeLabel, mockBadgeLabel, directionButton, toneButton, telexButton, keyboardModeButton].forEach {
            $0.setContentCompressionResistancePriority(.required, for: .horizontal)
        }

        let headerHeight = headerContainer.heightAnchor.constraint(equalToConstant: 34)
        headerHeight.priority = .defaultHigh
        headerHeightConstraint = headerHeight

        NSLayoutConstraint.activate([
            headerHeight,
            headerStack.leadingAnchor.constraint(equalTo: headerContainer.leadingAnchor),
            headerStack.trailingAnchor.constraint(equalTo: headerContainer.trailingAnchor),
            headerStack.topAnchor.constraint(equalTo: headerContainer.topAnchor),
            headerStack.bottomAnchor.constraint(equalTo: headerContainer.bottomAnchor),
        ])
    }

    private func configureInputPane() {
        stylePaneContainer(inputPaneView)

        inputCaptionLabel.translatesAutoresizingMaskIntoConstraints = false
        inputCaptionLabel.text = "Vietnamese (VI)"
        inputCaptionLabel.font = .systemFont(ofSize: 10, weight: .semibold)
        inputCaptionLabel.textColor = KeyboardTheme.secondaryText

        translateButton.translatesAutoresizingMaskIntoConstraints = false
        translateButton.setTitle("Translate", for: .normal)
        translateButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        translateButton.setTitleColor(.white, for: .normal)
        translateButton.setTitleColor(KeyboardTheme.disabledButtonForeground, for: .disabled)
        translateButton.backgroundColor = KeyboardTheme.accent
        translateButton.layer.cornerRadius = 6
        translateButton.contentEdgeInsets = UIEdgeInsets(top: 3, left: 10, bottom: 3, right: 10)
        translateButton.accessibilityLabel = "Translate Vietnamese to Chinese"
        translateButton.accessibilityHint = "Explicitly starts translating your Vietnamese text"
        translateButton.addTarget(self, action: #selector(handleTranslate), for: .touchUpInside)

        translateSpinner.translatesAutoresizingMaskIntoConstraints = false
        translateSpinner.color = .white
        translateSpinner.transform = CGAffineTransform(scaleX: 0.78, y: 0.78)
        translateSpinner.hidesWhenStopped = true
        translateButton.addSubview(translateSpinner)

        let topRow = UIStackView(arrangedSubviews: [inputCaptionLabel, UIView(), translateButton])
        topRow.translatesAutoresizingMaskIntoConstraints = false
        topRow.axis = .horizontal
        topRow.alignment = .center
        topRow.spacing = 6

        configureReadOnlyTextView(inputTextView, font: .systemFont(ofSize: 13, weight: .regular), color: KeyboardTheme.keyForeground)
        inputTextView.accessibilityLabel = "Vietnamese input"

        configurePlaceholder(inputPlaceholderLabel, size: 12)

        inputPaneView.addSubview(topRow)
        inputPaneView.addSubview(inputTextView)
        inputPaneView.addSubview(inputPlaceholderLabel)

        let inputHeight = inputTextView.heightAnchor.constraint(equalToConstant: 44)
        inputHeight.priority = .defaultHigh
        inputHeightConstraint = inputHeight

        NSLayoutConstraint.activate([
            topRow.leadingAnchor.constraint(equalTo: inputPaneView.leadingAnchor, constant: 8),
            topRow.trailingAnchor.constraint(equalTo: inputPaneView.trailingAnchor, constant: -6),
            topRow.topAnchor.constraint(equalTo: inputPaneView.topAnchor, constant: 4),

            translateSpinner.centerXAnchor.constraint(equalTo: translateButton.centerXAnchor),
            translateSpinner.centerYAnchor.constraint(equalTo: translateButton.centerYAnchor),

            inputTextView.leadingAnchor.constraint(equalTo: inputPaneView.leadingAnchor, constant: 8),
            inputTextView.trailingAnchor.constraint(equalTo: inputPaneView.trailingAnchor, constant: -8),
            inputTextView.topAnchor.constraint(equalTo: topRow.bottomAnchor, constant: 2),
            inputTextView.bottomAnchor.constraint(equalTo: inputPaneView.bottomAnchor, constant: -4),
            inputHeight,

            inputPlaceholderLabel.leadingAnchor.constraint(equalTo: inputTextView.leadingAnchor),
            inputPlaceholderLabel.trailingAnchor.constraint(equalTo: inputTextView.trailingAnchor),
            inputPlaceholderLabel.topAnchor.constraint(equalTo: inputTextView.topAnchor, constant: 2),
        ])
    }

    private func configureResultPane() {
        stylePaneContainer(resultPaneView)

        resultCaptionLabel.translatesAutoresizingMaskIntoConstraints = false
        resultCaptionLabel.text = "Chinese (ZH)"
        resultCaptionLabel.font = .systemFont(ofSize: 10, weight: .semibold)
        resultCaptionLabel.textColor = KeyboardTheme.secondaryText

        configureReadOnlyTextView(resultTextView, font: .systemFont(ofSize: 15, weight: .medium), color: KeyboardTheme.keyForeground)
        resultTextView.accessibilityLabel = "Chinese translation result"

        configurePlaceholder(resultPlaceholderLabel, size: 12)

        resultPaneView.addSubview(resultCaptionLabel)
        resultPaneView.addSubview(resultTextView)
        resultPaneView.addSubview(resultPlaceholderLabel)

        let resultHeight = resultTextView.heightAnchor.constraint(equalToConstant: 54)
        resultHeight.priority = .defaultHigh
        resultHeightConstraint = resultHeight

        NSLayoutConstraint.activate([
            resultCaptionLabel.leadingAnchor.constraint(equalTo: resultPaneView.leadingAnchor, constant: 8),
            resultCaptionLabel.trailingAnchor.constraint(equalTo: resultPaneView.trailingAnchor, constant: -8),
            resultCaptionLabel.topAnchor.constraint(equalTo: resultPaneView.topAnchor, constant: 4),

            resultTextView.leadingAnchor.constraint(equalTo: resultPaneView.leadingAnchor, constant: 8),
            resultTextView.trailingAnchor.constraint(equalTo: resultPaneView.trailingAnchor, constant: -8),
            resultTextView.topAnchor.constraint(equalTo: resultCaptionLabel.bottomAnchor, constant: 2),
            resultTextView.bottomAnchor.constraint(equalTo: resultPaneView.bottomAnchor, constant: -4),
            resultHeight,

            resultPlaceholderLabel.leadingAnchor.constraint(equalTo: resultTextView.leadingAnchor),
            resultPlaceholderLabel.trailingAnchor.constraint(equalTo: resultTextView.trailingAnchor),
            resultPlaceholderLabel.topAnchor.constraint(equalTo: resultTextView.topAnchor, constant: 2),
        ])
    }

    private func configureStatusBanner() {
        statusBanner.translatesAutoresizingMaskIntoConstraints = false
        statusBanner.layer.cornerRadius = 7
        statusBanner.isHidden = true

        statusIcon.translatesAutoresizingMaskIntoConstraints = false
        statusIcon.contentMode = .scaleAspectFit

        statusSpinner.translatesAutoresizingMaskIntoConstraints = false
        statusSpinner.transform = CGAffineTransform(scaleX: 0.8, y: 0.8)
        statusSpinner.hidesWhenStopped = true

        statusLabel.translatesAutoresizingMaskIntoConstraints = false
        statusLabel.font = .systemFont(ofSize: 11, weight: .medium)
        statusLabel.numberOfLines = 2

        let bannerStack = UIStackView(arrangedSubviews: [statusIcon, statusSpinner, statusLabel])
        bannerStack.translatesAutoresizingMaskIntoConstraints = false
        bannerStack.axis = .horizontal
        bannerStack.alignment = .center
        bannerStack.spacing = 6
        statusBanner.addSubview(bannerStack)

        NSLayoutConstraint.activate([
            statusIcon.widthAnchor.constraint(equalToConstant: 14),
            statusIcon.heightAnchor.constraint(equalToConstant: 14),
            bannerStack.leadingAnchor.constraint(equalTo: statusBanner.leadingAnchor, constant: 8),
            bannerStack.trailingAnchor.constraint(equalTo: statusBanner.trailingAnchor, constant: -8),
            bannerStack.topAnchor.constraint(equalTo: statusBanner.topAnchor, constant: 5),
            bannerStack.bottomAnchor.constraint(equalTo: statusBanner.bottomAnchor, constant: -5),
        ])
    }

    private func configureActionsBar() {
        configureActionButton(insertButton, title: "Insert", action: #selector(handleInsert))
        insertButton.accessibilityLabel = "Insert Chinese translation"
        insertButton.accessibilityHint = "Inserts the translated Chinese text at the cursor without deleting surrounding text"

        configureActionButton(replaceButton, title: "Replace", action: #selector(handleReplace))
        replaceButton.accessibilityLabel = "Replace Vietnamese composition"
        replaceButton.accessibilityHint = "Replaces your tracked Vietnamese composition with the translation"

        configureActionButton(copyButton, title: "Copy", action: #selector(handleCopy))
        copyButton.accessibilityLabel = "Copy translation"
        copyButton.accessibilityHint = "Copies the translated text to the clipboard"

        configureActionButton(retryButton, title: "Retry", action: #selector(handleRetry))
        retryButton.accessibilityLabel = "Retry translation"

        configureActionButton(clearButton, title: "Clear", action: #selector(handleClear))
        clearButton.accessibilityLabel = "Clear translation workspace"
        clearButton.accessibilityHint = "Clears the translation workspace without deleting text in the host app"

        actionsStack.translatesAutoresizingMaskIntoConstraints = false
        actionsStack.axis = .horizontal
        actionsStack.distribution = .fillEqually
        actionsStack.spacing = 6
        [insertButton, replaceButton, copyButton, retryButton, clearButton].forEach {
            actionsStack.addArrangedSubview($0)
        }

        let barHeight = actionsStack.heightAnchor.constraint(equalToConstant: 34)
        barHeight.priority = .defaultHigh
        actionBarHeightConstraint = barHeight
        barHeight.isActive = true
    }

    // MARK: - Rendering

    func applyLayoutMetrics(_ metrics: TranslationLayoutMetrics) {
        headerHeightConstraint?.constant = CGFloat(metrics.headerHeight)
        inputHeightConstraint?.constant = CGFloat(metrics.inputPaneHeight)
        resultHeightConstraint?.constant = CGFloat(metrics.resultPaneHeight)
        actionBarHeightConstraint?.constant = CGFloat(metrics.actionBarHeight)

        panesStack.axis = metrics.usesSideBySidePanes ? .horizontal : .vertical
        panesStack.distribution = metrics.usesSideBySidePanes ? .fillEqually : .fill
    }

    func render(
        presentation: TranslationWorkspacePresentation,
        targetLanguage: TargetLanguage,
        telexEnabled: Bool
    ) {
        directionButton.setTitle(presentation.directionLabel, for: .normal)
        directionButton.accessibilityLabel = "Vietnamese to \(targetLanguage.displayName)"
        directionButton.menu = UIMenu(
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

        toneButton.setTitle(presentation.toneLabel, for: .normal)
        toneButton.accessibilityLabel = "Tone: \(presentation.toneLabel)"

        telexButton.setTitle(telexEnabled ? "Telex" : "ABC", for: .normal)
        telexButton.backgroundColor = telexEnabled ? KeyboardTheme.accentSoft : KeyboardTheme.secondaryButtonBackground
        telexButton.setTitleColor(telexEnabled ? KeyboardTheme.accent : KeyboardTheme.secondaryText, for: .normal)

        mockBadgeLabel.isHidden = !presentation.isMockBadgeVisible

        // Input pane
        if inputTextView.text != presentation.inputText {
            inputTextView.text = presentation.inputText
            scrollToBottomIfNeeded(inputTextView)
        }
        inputPlaceholderLabel.text = presentation.inputPlaceholder
        inputPlaceholderLabel.isHidden = !presentation.inputText.isEmpty

        // Translate CTA
        if presentation.isLoading {
            translateButton.isEnabled = false
            translateButton.backgroundColor = KeyboardTheme.accent
            translateButton.setTitle("       ", for: .normal)
            translateSpinner.startAnimating()
        } else if presentation.isTranslateEnabled {
            translateButton.isEnabled = true
            translateButton.backgroundColor = KeyboardTheme.accent
            translateSpinner.stopAnimating()
            translateButton.setTitle("Translate", for: .normal)
        } else {
            translateButton.isEnabled = false
            translateButton.backgroundColor = KeyboardTheme.disabledButtonBackground
            translateSpinner.stopAnimating()
            translateButton.setTitle("Translate", for: .normal)
        }

        // Result pane
        resultCaptionLabel.text = presentation.isMockBadgeVisible
            ? "Translation (\(presentation.directionLabel)) · Mock Preview"
            : "Translation (\(presentation.directionLabel))"
        resultTextView.text = presentation.resultText
        resultTextView.alpha = presentation.isResultDimmed ? 0.50 : 1.0
        resultPlaceholderLabel.text = presentation.resultPlaceholder
        resultPlaceholderLabel.isHidden = !presentation.resultText.isEmpty
        updateLoadingPulse(active: presentation.isLoading)

        // Status banner
        renderBanner(
            icon: presentation.statusBannerIcon,
            text: presentation.statusBannerText,
            tone: presentation.statusTone,
            loading: presentation.isLoading
        )

        // Result actions
        insertButton.setTitle(presentation.insertButtonTitle, for: .normal)
        styleActionButton(insertButton, enabled: presentation.isInsertEnabled, primary: true)

        styleActionButton(replaceButton, enabled: presentation.isReplaceEnabled, primary: true)
        if let disabledReason = presentation.replaceDisabledReason {
            replaceButton.accessibilityHint = disabledReason
        } else {
            replaceButton.accessibilityHint = "Replaces your tracked Vietnamese composition with the translation"
        }

        let canCopy = !presentation.resultText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !presentation.isLoading
        styleActionButton(copyButton, enabled: canCopy, primary: false)

        retryButton.isHidden = !presentation.isRetryVisible
        styleActionButton(retryButton, enabled: presentation.isRetryVisible && !presentation.isLoading, primary: false)

        clearButton.setTitle(presentation.clearButtonTitle, for: .normal)
        clearButton.accessibilityLabel = presentation.isLoading
            ? "Cancel translation request"
            : "Clear translation workspace"
        styleActionButton(clearButton, enabled: presentation.isClearEnabled, primary: false)
    }

    func showInlineNotice(_ message: String, isSuccess: Bool = false) {
        if isSuccess {
            statusBanner.isHidden = false
            statusLabel.text = message
            statusBanner.backgroundColor = KeyboardTheme.successBackground
            statusLabel.textColor = KeyboardTheme.successForeground
            statusSpinner.stopAnimating()
            statusIcon.isHidden = false
            statusIcon.image = UIImage(systemName: "checkmark.circle.fill")
            statusIcon.tintColor = KeyboardTheme.successForeground
        } else {
            renderBanner(icon: "info.circle.fill", text: message, tone: .warning, loading: false)
        }
    }

    private func updateLoadingPulse(active: Bool) {
        if active && !isPulseAnimating {
            isPulseAnimating = true
            resultPaneView.alpha = 1.0
            UIView.animate(
                withDuration: 0.65,
                delay: 0,
                options: [.autoreverse, .repeat, .allowUserInteraction]
            ) {
                self.resultPaneView.alpha = 0.62
            }
        } else if !active && isPulseAnimating {
            isPulseAnimating = false
            resultPaneView.layer.removeAllAnimations()
            resultPaneView.alpha = 1.0
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        inputPaneView.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
        resultPaneView.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
    }

    // MARK: - Helpers

    private func renderBanner(
        icon: String?,
        text: String?,
        tone: TranslationWorkspacePresentation.StatusTone,
        loading: Bool
    ) {
        guard let text, !text.isEmpty else {
            statusBanner.isHidden = true
            statusSpinner.stopAnimating()
            return
        }

        statusBanner.isHidden = false
        statusLabel.text = text

        let bg: UIColor
        let fg: UIColor
        switch tone {
        case .none, .info:
            bg = KeyboardTheme.accentSoft
            fg = KeyboardTheme.accent
        case .warning:
            bg = KeyboardTheme.warningBackground
            fg = KeyboardTheme.warningForeground
        case .error:
            bg = KeyboardTheme.errorBackground
            fg = KeyboardTheme.errorForeground
        }

        statusBanner.backgroundColor = bg
        statusLabel.textColor = fg

        if loading {
            statusIcon.isHidden = true
            statusSpinner.color = fg
            statusSpinner.startAnimating()
        } else if let icon {
            statusSpinner.stopAnimating()
            statusIcon.isHidden = false
            statusIcon.image = UIImage(systemName: icon)
            statusIcon.tintColor = fg
        } else {
            statusSpinner.stopAnimating()
            statusIcon.isHidden = true
        }
    }

    private func stylePaneContainer(_ view: UIView) {
        view.translatesAutoresizingMaskIntoConstraints = false
        view.backgroundColor = KeyboardTheme.paneBackground
        view.layer.cornerRadius = KeyboardTheme.paneCornerRadius
        view.layer.borderWidth = 0.5
        view.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
    }

    private func configureReadOnlyTextView(_ textView: UITextView, font: UIFont, color: UIColor) {
        textView.translatesAutoresizingMaskIntoConstraints = false
        textView.backgroundColor = .clear
        textView.font = font
        textView.textColor = color
        textView.isEditable = false
        textView.isSelectable = true
        textView.isScrollEnabled = true
        textView.showsVerticalScrollIndicator = true
        textView.dataDetectorTypes = []
        textView.textContainerInset = UIEdgeInsets(top: 2, left: 0, bottom: 2, right: 0)
        textView.textContainer.lineFragmentPadding = 0
    }

    private func configurePlaceholder(_ label: UILabel, size: CGFloat) {
        label.translatesAutoresizingMaskIntoConstraints = false
        label.font = .systemFont(ofSize: size, weight: .regular)
        label.textColor = KeyboardTheme.tertiaryText
        label.numberOfLines = 2
        label.isUserInteractionEnabled = false
    }

    private func configureBadge(_ label: UILabel, text: String, bg: UIColor, fg: UIColor) {
        label.translatesAutoresizingMaskIntoConstraints = false
        label.text = "  \(text)  "
        label.font = .systemFont(ofSize: 10, weight: .semibold)
        label.textColor = fg
        label.backgroundColor = bg
        label.layer.cornerRadius = 5
        label.clipsToBounds = true
    }

    private func configureActionButton(_ button: UIButton, title: String, action: Selector) {
        button.translatesAutoresizingMaskIntoConstraints = false
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        button.layer.cornerRadius = KeyboardTheme.pillCornerRadius
        button.addTarget(self, action: action, for: .touchUpInside)
    }

    private func styleActionButton(_ button: UIButton, enabled: Bool, primary: Bool) {
        button.isEnabled = enabled
        if !enabled {
            button.backgroundColor = KeyboardTheme.disabledButtonBackground
            button.setTitleColor(KeyboardTheme.disabledButtonForeground, for: .normal)
            button.setTitleColor(KeyboardTheme.disabledButtonForeground, for: .disabled)
        } else if primary {
            button.backgroundColor = KeyboardTheme.accent
            button.setTitleColor(.white, for: .normal)
        } else {
            button.backgroundColor = KeyboardTheme.secondaryButtonBackground
            button.setTitleColor(KeyboardTheme.keyForeground, for: .normal)
        }
    }

    private func scrollToBottomIfNeeded(_ textView: UITextView) {
        let count = (textView.text ?? "").utf16.count
        guard count > 0 else { return }
        textView.scrollRangeToVisible(NSRange(location: count - 1, length: 1))
    }

    // MARK: - Actions

    @objc private func handleCloseMode() {
        onCloseTranslationMode?()
    }

    @objc private func handleToggleLanguage() {
        onToggleTargetLanguage?()
    }

    @objc private func handleCycleTone() {
        onCycleTone?()
    }

    @objc private func handleToggleTelex() {
        onToggleTelex?()
    }

    @objc private func handleTranslate() {
        onTranslate?()
    }

    @objc private func handleInsert() {
        onInsert?()
    }

    @objc private func handleReplace() {
        onReplace?()
    }

    @objc private func handleCopy() {
        onCopy?()
    }

    @objc private func handleRetry() {
        onRetry?()
    }

    @objc private func handleClear() {
        onClear?()
    }
}
