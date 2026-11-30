import UIKit
import TransKeyCore

final class KeyboardViewController: UIInputViewController {
    private let settingsStore: SettingsStoring = SharedSettingsStore()
    private let textCoordinator = TextDocumentCoordinator()
    private let reachability = NetworkReachabilityMonitor()

    private let rootStack = UIStackView()
    private let toolbarView = TranslationToolbarView()
    private let panelView = TranslationPanelView()
    private let rowsView = KeyboardRowsView()

    private var settings: TransKeySettings = TransKeySettings()
    private var stateMachine = KeyboardStateMachine()
    private var translationState: TranslationState = .idle {
        didSet {
            renderTranslationState()
        }
    }

    private var activeTranslationTask: Task<Void, Never>?

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        settings = settingsStore.load()
        reachability.start()
        setupHierarchy()
        wireCallbacks()
        refreshKeyboardLayout()
        renderTranslationState()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        settings = settingsStore.load()
        textCoordinator.updateSecureEntryStatus(proxy: textDocumentProxy)
        updateShiftForContext()
        refreshKeyboardLayout()
        updateToolbar()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        rowsView.stopAllRepeatingKeys()
        cancelActiveTranslation()
    }

    deinit {
        activeTranslationTask?.cancel()
        reachability.stop()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        textCoordinator.handleTextDidChange(proxy: textDocumentProxy)

        if textDocumentProxy.isSecureTextEntry == true {
            cancelActiveTranslation()
            translationState = .idle
        }

        updateShiftForContext()
        refreshKeyboardLayout()
        updateToolbar()
    }

    // MARK: - Setup

    private func setupHierarchy() {
        view.backgroundColor = KeyboardTheme.keyboardBackground

        rootStack.translatesAutoresizingMaskIntoConstraints = false
        rootStack.axis = .vertical
        rootStack.spacing = 0
        rootStack.addArrangedSubview(toolbarView)
        rootStack.addArrangedSubview(panelView)
        rootStack.addArrangedSubview(rowsView)

        view.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rootStack.topAnchor.constraint(equalTo: view.topAnchor),
            rootStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        panelView.isHidden = true
    }

    private func wireCallbacks() {
        toolbarView.onToggleTargetLanguage = { [weak self] in
            guard let self else { return }
            self.settings.targetLanguage = self.settings.targetLanguage.toggled()
            self.settingsStore.save(self.settings)
            self.updateToolbar()
        }

        toolbarView.onToggleTelex = { [weak self] in
            guard let self else { return }
            self.settings.telexEnabled.toggle()
            self.settingsStore.save(self.settings)
            self.updateToolbar()
        }

        toolbarView.onTapTranslate = { [weak self] in
            self?.triggerTranslation()
        }

        panelView.onInsert = { [weak self] translated in
            guard let self else { return }
            self.textCoordinator.insertTranslation(translated, proxy: self.textDocumentProxy)
            self.translationState = .idle
            self.updateToolbar()
        }

        panelView.onReplace = { [weak self] translated in
            guard let self else { return }
            let outcome = self.textCoordinator.replaceWithTranslation(translated, proxy: self.textDocumentProxy)
            switch outcome {
            case .replaced:
                self.translationState = .idle
                self.updateToolbar()
            case .cannotReplace(let reason):
                // Preserve original and translated result; guide user to tap Insert safely.
                self.panelView.showInlineNotice(reason)
            }
        }

        panelView.onEdit = { [weak self] in
            guard let self else { return }
            self.cancelActiveTranslation()
            self.translationState = .idle
            self.updateToolbar()
        }

        panelView.onRetry = { [weak self] originalText in
            self?.performTranslation(of: originalText)
        }

        panelView.onCancel = { [weak self] in
            guard let self else { return }
            self.cancelActiveTranslation()
            self.translationState = .idle
            self.updateToolbar()
        }

        panelView.onDismiss = { [weak self] in
            guard let self else { return }
            self.cancelActiveTranslation()
            self.translationState = .idle
            self.updateToolbar()
        }

        rowsView.onConfigureGlobeButton = { [weak self] button in
            guard let self else { return }
            button.addTarget(
                self,
                action: #selector(UIInputViewController.handleInputModeList(from:with:)),
                for: .allTouchEvents
            )
        }

        rowsView.onKeyAction = { [weak self] action in
            self?.handleKeyAction(action)
        }
    }

    // MARK: - Key Input

    private func handleKeyAction(_ action: KeyAction) {
        switch action {
        case .character(let char):
            let output: String
            if stateMachine.page == .letters {
                output = stateMachine.shiftState.isUppercase ? char.uppercased() : char.lowercased()
            } else {
                output = char
            }
            textCoordinator.insertCharacter(
                output,
                telexEnabled: settings.telexEnabled && stateMachine.page == .letters,
                proxy: textDocumentProxy
            )
            stateMachine.handleCharacterInserted()
            refreshKeyboardLayout()

        case .shift:
            stateMachine.handleShiftTap(at: ProcessInfo.processInfo.systemUptime)
            refreshKeyboardLayout()

        case .backspace:
            textCoordinator.deleteBackward(proxy: textDocumentProxy)
            updateShiftForContext()
            refreshKeyboardLayout()

        case .switchPage(let page):
            stateMachine.switchPage(to: page)
            refreshKeyboardLayout()

        case .nextKeyboard:
            advanceToNextInputMode()

        case .space:
            textCoordinator.insertSpace(proxy: textDocumentProxy)
            stateMachine.handleSpaceInserted()
            updateShiftForContext()
            refreshKeyboardLayout()

        case .returnKey:
            textCoordinator.insertNewline(proxy: textDocumentProxy)
            cancelActiveTranslation()
            translationState = .idle
            stateMachine.handleReturnInserted()
            updateShiftForContext()
            refreshKeyboardLayout()
        }

        updateToolbar()
    }

    // MARK: - Translation Workflow

    private func triggerTranslation() {
        // Prevent duplicate concurrent requests
        if case .translating = translationState {
            return
        }

        guard textDocumentProxy.isSecureTextEntry != true else {
            return
        }

        settings = settingsStore.load()

        let textToTranslate = textCoordinator.resolveTextForTranslation(proxy: textDocumentProxy)
        guard !textToTranslate.isEmpty else {
            translationState = .emptyInput
            return
        }

        performTranslation(of: textToTranslate)
    }

    private func performTranslation(of text: String) {
        // Cancel any lingering task before starting a fresh request
        cancelActiveTranslation()

        // Verify Full Access unless user explicitly enabled offline Demo/Mock mode
        if !settings.useMockTranslation && !hasFullAccess {
            translationState = .fullAccessUnavailable(original: text)
            return
        }

        // Check offline state early
        if !settings.useMockTranslation && !reachability.isOnline {
            translationState = .offline(original: text)
            return
        }

        let client: TranslationClientProtocol
        if settings.useMockTranslation {
            client = MockTranslationClient()
        } else {
            guard let backendURL = settings.normalizedBackendURL else {
                translationState = .failed(
                    original: text,
                    message: TranslationClientError.invalidEndpointURL.localizedDescription
                )
                return
            }
            client = TranslationAPIClient(baseURL: backendURL)
        }

        let request = TranslationRequest(
            text: text,
            sourceLanguage: .vietnamese,
            targetLanguage: settings.targetLanguage,
            tone: settings.tone
        )

        translationState = .translating(original: text)

        activeTranslationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let response = try await client.translate(request)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.translationState = .success(
                        original: text,
                        translated: response.translatedText,
                        targetLanguage: response.targetLanguage
                    )
                    self.activeTranslationTask = nil
                }
            } catch let error as TranslationClientError {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    switch error {
                    case .cancelled:
                        self.translationState = .idle
                    case .offline:
                        self.translationState = .offline(original: text)
                    case .emptyInput:
                        self.translationState = .emptyInput
                    default:
                        self.translationState = .failed(
                            original: text,
                            message: error.localizedDescription
                        )
                    }
                    self.activeTranslationTask = nil
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    self.translationState = .failed(
                        original: text,
                        message: error.localizedDescription
                    )
                    self.activeTranslationTask = nil
                }
            }
        }
    }

    private func cancelActiveTranslation() {
        activeTranslationTask?.cancel()
        activeTranslationTask = nil
    }

    // MARK: - Rendering

    private func renderTranslationState() {
        UIView.animate(withDuration: 0.18, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
            self.panelView.render(state: self.translationState)
            self.view.layoutIfNeeded()
        }
        updateToolbar()
    }

    private func updateToolbar() {
        let isTranslating: Bool
        if case .translating = translationState {
            isTranslating = true
        } else {
            isTranslating = false
        }

        toolbarView.update(
            targetLanguage: settings.targetLanguage,
            telexEnabled: settings.telexEnabled,
            bufferPreview: textCoordinator.currentBufferText,
            isTranslating: isTranslating,
            isSecureField: textDocumentProxy.isSecureTextEntry == true,
            isMockMode: settings.useMockTranslation
        )
    }

    private func updateShiftForContext() {
        let shouldCap = textCoordinator.shouldAutoCapitalize(
            proxy: textDocumentProxy,
            autoCapitalizeEnabled: settings.autoCapitalize
        )
        stateMachine.applyAutoCapitalization(shouldCapitalize: shouldCap)
    }

    private func refreshKeyboardLayout() {
        let returnTitle = KeyboardLayout.returnKeyTitle(for: textDocumentProxy.returnKeyType)
        rowsView.render(
            page: stateMachine.page,
            shiftState: stateMachine.shiftState,
            needsGlobeKey: needsInputModeSwitchKey,
            returnKeyTitle: returnTitle
        )
    }
}
