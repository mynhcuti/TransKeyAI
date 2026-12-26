import UIKit
import TransKeyCore

final class KeyboardViewController: UIInputViewController {
    private let settingsStore: SettingsStoring = SharedSettingsStore()
    private let textCoordinator = TextDocumentCoordinator()
    private let reachability = NetworkReachabilityMonitor()
    private let apiSession = URLSession(configuration: TranslationAPIClient.makeExtensionSafeConfiguration())

    private let rootStack = UIStackView()
    private let toolbarView = TranslationToolbarView()
    private let quickCalloutsBar = QuickCalloutsBarView()
    private let panelView = TranslationPanelView()
    private let rowsView = KeyboardRowsView()
    private let keyPreviewOverlay = UILabel()

    private let impactFeedback = UIImpactFeedbackGenerator(style: .light)
    private let notificationFeedback = UINotificationFeedbackGenerator()

    private var settings: TransKeySettings = TransKeySettings()
    private var stateMachine = KeyboardStateMachine()
    private var translationMachine = TranslationSessionStateMachine()
    private var activeTranslationTask: Task<Void, Never>?

    // MARK: - Lifecycle

    override func viewDidLoad() {
        super.viewDidLoad()
        settings = settingsStore.load()
        translationMachine.handleTargetLanguageChanged(settings.targetLanguage)
        translationMachine.handleToneChanged(settings.tone)
        reachability.start()
        setupHierarchy()
        wireCallbacks()
        applyResponsiveLayout()
        refreshKeyboardLayout()
        renderUI()
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        settings = settingsStore.load()
        translationMachine.handleTargetLanguageChanged(settings.targetLanguage)
        translationMachine.handleToneChanged(settings.tone)
        textCoordinator.updateSecureEntryStatus(proxy: textDocumentProxy)
        syncInputState(fromLocalKeystroke: false)
        updateShiftForContext()
        applyResponsiveLayout()
        refreshKeyboardLayout()
        renderUI()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        hideKeyPreview()
        rowsView.stopAllRepeatingKeys()
        resetDocumentSession()
        renderUI()
    }

    deinit {
        activeTranslationTask?.cancel()
        apiSession.invalidateAndCancel()
        reachability.stop()
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        if previousTraitCollection?.verticalSizeClass != traitCollection.verticalSizeClass {
            applyResponsiveLayout()
        }
    }

    override func viewWillTransition(to size: CGSize, with coordinator: UIViewControllerTransitionCoordinator) {
        super.viewWillTransition(to: size, with: coordinator)
        coordinator.animate(alongsideTransition: { [weak self] _ in
            self?.applyResponsiveLayout()
            self?.view.layoutIfNeeded()
        })
    }

    private func resetDocumentSession() {
        cancelActiveTaskOnly()
        textCoordinator.clearTrackedComposition()
        translationMachine.clear()
    }

    override func textDidChange(_ textInput: UITextInput?) {
        super.textDidChange(textInput)
        textCoordinator.handleTextDidChange(proxy: textDocumentProxy)

        if textDocumentProxy.isSecureTextEntry == true {
            cancelActiveTranslation()
        }

        syncInputState(fromLocalKeystroke: false)
        updateShiftForContext()
        refreshKeyboardLayout()
        renderUI()
    }

    // MARK: - Setup

    private func setupHierarchy() {
        view.backgroundColor = KeyboardTheme.keyboardBackground

        rootStack.translatesAutoresizingMaskIntoConstraints = false
        rootStack.axis = .vertical
        rootStack.spacing = 0
        rootStack.addArrangedSubview(toolbarView)
        rootStack.addArrangedSubview(quickCalloutsBar)
        rootStack.addArrangedSubview(panelView)
        rootStack.addArrangedSubview(rowsView)

        view.addSubview(rootStack)

        NSLayoutConstraint.activate([
            rootStack.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            rootStack.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            rootStack.topAnchor.constraint(equalTo: view.topAnchor),
            rootStack.bottomAnchor.constraint(equalTo: view.bottomAnchor),
        ])

        // Floating native-style character pop-up overlay (reused across all keys, zero clipping)
        keyPreviewOverlay.font = .systemFont(ofSize: 30, weight: .regular)
        keyPreviewOverlay.textAlignment = .center
        keyPreviewOverlay.textColor = KeyboardTheme.keyForeground
        keyPreviewOverlay.backgroundColor = KeyboardTheme.keyPreviewBackground
        keyPreviewOverlay.layer.cornerRadius = 10
        keyPreviewOverlay.layer.borderWidth = 0.5
        keyPreviewOverlay.layer.borderColor = KeyboardTheme.keyPreviewBorder.cgColor
        keyPreviewOverlay.layer.shadowColor = UIColor.black.cgColor
        keyPreviewOverlay.layer.shadowOpacity = 0.24
        keyPreviewOverlay.layer.shadowOffset = CGSize(width: 0, height: 3)
        keyPreviewOverlay.layer.shadowRadius = 6
        keyPreviewOverlay.layer.masksToBounds = false
        keyPreviewOverlay.isUserInteractionEnabled = false
        keyPreviewOverlay.isHidden = true
        view.addSubview(keyPreviewOverlay)

        panelView.isHidden = true
    }

    private func wireCallbacks() {
        // Normal mode toolbar callbacks
        toolbarView.onOpenTranslationMode = { [weak self] in
            self?.switchKeyboardMode(to: .translation)
        }

        toolbarView.onToggleTargetLanguage = { [weak self] in
            self?.toggleTargetLanguage()
        }

        toolbarView.onSelectTargetLanguage = { [weak self] language in
            self?.selectTargetLanguage(language)
        }

        toolbarView.onToggleTelex = { [weak self] in
            self?.toggleTelex()
        }

        toolbarView.onTapTranslate = { [weak self] in
            self?.triggerTranslation()
        }

        // Translation mode workspace callbacks
        panelView.onCloseTranslationMode = { [weak self] in
            self?.switchKeyboardMode(to: .normal)
        }

        panelView.onToggleTargetLanguage = { [weak self] in
            self?.toggleTargetLanguage()
        }

        panelView.onSelectTargetLanguage = { [weak self] language in
            self?.selectTargetLanguage(language)
        }

        panelView.onCycleTone = { [weak self] in
            self?.cycleTone()
        }

        panelView.onToggleTelex = { [weak self] in
            self?.toggleTelex()
        }

        panelView.onTranslate = { [weak self] in
            self?.triggerTranslation()
        }

        panelView.onInsert = { [weak self] in
            self?.handleInsertAction()
        }

        panelView.onReplace = { [weak self] in
            self?.handleReplaceAction()
        }

        panelView.onCopy = { [weak self] in
            self?.handleCopyAction()
        }

        panelView.onRetry = { [weak self] in
            self?.retryTranslation()
        }

        panelView.onClear = { [weak self] in
            self?.handleClearAction()
        }

        quickCalloutsBar.onSelectCallout = { [weak self] callout in
            self?.handleQuickCallout(callout)
        }

        // Shared keyboard rows callbacks (never duplicated across modes)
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

        rowsView.onKeyPreview = { [weak self] keyButton, text in
            self?.updateKeyPreview(for: keyButton, text: text)
        }

        rowsView.onCursorMove = { [weak self] delta in
            self?.handleCursorMove(by: delta)
        }

        rowsView.onTrackpadStateChanged = { [weak self] active in
            if active {
                self?.triggerLightHaptic()
            }
        }
    }

    // MARK: - Mode & Preference Actions

    private func switchKeyboardMode(to newMode: KeyboardMode) {
        let currentSource = currentResolvedSourceText()
        let isSecure = textDocumentProxy.isSecureTextEntry == true
        translationMachine.setMode(newMode, currentSourceText: currentSource, isSecureField: isSecure)
        applyResponsiveLayout()
        renderUI(animated: true)
    }

    private func toggleTargetLanguage() {
        selectTargetLanguage(settings.targetLanguage.toggled())
    }

    private func selectTargetLanguage(_ newLanguage: TargetLanguage) {
        guard settings.targetLanguage != newLanguage else { return }
        cancelActiveTaskOnly()
        settings.targetLanguage = newLanguage
        settingsStore.save(settings)
        translationMachine.handleTargetLanguageChanged(settings.targetLanguage)
        renderUI()
    }

    private func cycleTone() {
        cancelActiveTaskOnly()
        let allTones = TranslationTone.allCases
        if let idx = allTones.firstIndex(of: settings.tone) {
            settings.tone = allTones[(idx + 1) % allTones.count]
        } else {
            settings.tone = .gaming
        }
        settingsStore.save(settings)
        translationMachine.handleToneChanged(settings.tone)
        renderUI()
    }

    private func toggleTelex() {
        settings.telexEnabled.toggle()
        settingsStore.save(settings)
        renderUI()
    }

    // MARK: - Key Input

    private func handleKeyAction(_ action: KeyAction) {
        triggerLightHaptic()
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
            translationMachine.clear()
            stateMachine.handleReturnInserted()
            updateShiftForContext()
            refreshKeyboardLayout()
        }

        syncInputState(fromLocalKeystroke: true)
        renderUI()
    }

    // MARK: - Explicit Translation Workflow

    private func triggerTranslation() {
        settings = settingsStore.load()
        translationMachine.handleTargetLanguageChanged(settings.targetLanguage)
        translationMachine.handleToneChanged(settings.tone)

        let sourceText = currentResolvedSourceText()
        // When text came from the host instead of our composition, show it before sending.
        let displayed = translationMachine.state.preservedOriginalText?.trimmingCharacters(in: .whitespacesAndNewlines)
        if !sourceText.isEmpty, sourceText != textCoordinator.currentBufferText,
           translationMachine.mode == .normal || displayed != sourceText {
            resetDocumentSession()
            switchKeyboardMode(to: .translation)
            return
        }
        let availability = currentAvailability()
        let decision = translationMachine.beginTranslation(
            sourceText: sourceText,
            availability: availability
        )
        executeTranslationDecision(decision)
    }

    private func retryTranslation() {
        settings = settingsStore.load()
        translationMachine.handleTargetLanguageChanged(settings.targetLanguage)
        translationMachine.handleToneChanged(settings.tone)

        let availability = currentAvailability()
        let source = currentResolvedSourceText()
        guard translationMachine.state.preservedOriginalText?.trimmingCharacters(in: .whitespacesAndNewlines) == source else {
            translationMachine.handleInputChanged(source, isSecureField: textDocumentProxy.isSecureTextEntry == true)
            renderUI()
            return
        }
        let decision = translationMachine.retryTranslation(availability: availability)
        executeTranslationDecision(decision)
    }

    private func executeTranslationDecision(_ decision: TranslationRequestStart) {
        applyResponsiveLayout()
        renderUI(animated: true)

        guard case .started(let requestID, let sanitizedText, let targetLanguage, let isMock) = decision else {
            return
        }

        cancelActiveTaskOnly()

        let client: TranslationClientProtocol
        if isMock {
            client = MockTranslationClient()
        } else if let backendURL = settings.normalizedBackendURL {
            client = TranslationAPIClient(baseURL: backendURL, session: apiSession, mobileSession: SessionKeychain.load())
        } else {
            _ = translationMachine.failTranslation(requestID: requestID, error: .invalidEndpointURL)
            renderUI()
            return
        }

        let request = TranslationRequest(
            text: sanitizedText,
            sourceLanguage: .vietnamese,
            targetLanguage: targetLanguage,
            tone: settings.tone
        )

        activeTranslationTask = Task { [weak self] in
            guard let self else { return }
            do {
                let response = try await client.translate(request)
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard self.translationMachine.activeRequestID == requestID else { return }
                    guard self.currentResolvedSourceText() == sanitizedText else {
                        self.activeTranslationTask = nil
                        self.translationMachine.clear()
                        self.renderUI()
                        return
                    }
                    _ = self.translationMachine.completeTranslation(
                        requestID: requestID,
                        translatedText: response.translatedText,
                        targetLanguage: response.targetLanguage,
                        isMockResult: response.isMock ?? isMock
                    )
                    self.activeTranslationTask = nil
                    self.triggerSuccessHaptic()
                    self.renderUI()
                }
            } catch let error as TranslationClientError {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard self.translationMachine.activeRequestID == requestID else { return }
                    _ = self.translationMachine.failTranslation(requestID: requestID, error: error)
                    self.activeTranslationTask = nil
                    self.renderUI()
                }
            } catch {
                guard !Task.isCancelled else { return }
                await MainActor.run {
                    guard self.translationMachine.activeRequestID == requestID else { return }
                    _ = self.translationMachine.failTranslation(
                        requestID: requestID,
                        error: .networkFailure("Unable to complete translation request.")
                    )
                    self.activeTranslationTask = nil
                    self.renderUI()
                }
            }
        }
    }

    // MARK: - Result Actions

    private func handleInsertAction() {
        guard textDocumentProxy.isSecureTextEntry != true,
              translationMachine.canInsert(),
              let translated = translationMachine.state.translatedText else {
            return
        }

        let outcome = textCoordinator.insertTranslation(translated, proxy: textDocumentProxy)
        if case .inserted = outcome {
            translationMachine.markInserted()
            triggerSuccessHaptic()
            renderUI()
        }
    }

    private func handleReplaceAction() {
        guard let translated = translationMachine.state.translatedText else { return }
        let plan = textCoordinator.replacementPlan(proxy: textDocumentProxy)
        guard translationMachine.canReplace(replacementPlan: plan) else {
            if case .unsafe(let reason) = plan {
                panelView.showInlineNotice(reason)
            }
            return
        }

        let outcome = textCoordinator.replaceWithTranslation(translated, proxy: textDocumentProxy)
        switch outcome {
        case .replaced:
            translationMachine.markReplaced()
            triggerSuccessHaptic()
            renderUI()
        case .cannotReplace(let reason):
            panelView.showInlineNotice(reason)
            renderUI()
        }
    }

    private func handleCopyAction() {
        guard let translated = translationMachine.state.translatedText,
              !translated.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return
        }
        UIPasteboard.general.string = translated
        triggerSuccessHaptic()
        panelView.showInlineNotice("Đã sao chép bản dịch ✓", isSuccess: true)
    }

    private func handleQuickCallout(_ callout: QuickCallout) {
        guard textDocumentProxy.isSecureTextEntry != true else { return }
        triggerLightHaptic()
        textDocumentProxy.insertText(callout.text)
        textCoordinator.clearTrackedComposition()
        syncInputState(fromLocalKeystroke: false)
        renderUI()
    }

    private func handleCursorMove(by delta: Int) {
        guard delta != 0 else { return }
        textDocumentProxy.adjustTextPosition(byCharacterOffset: delta)
        resetDocumentSession()
        renderUI()
        triggerLightHaptic()
    }

    private func updateKeyPreview(for button: KeyButton, text: String?) {
        guard let text, !text.isEmpty else {
            hideKeyPreview()
            return
        }
        let keyFrame = button.convert(button.bounds, to: view)
        let previewWidth = max(keyFrame.width + 18, 48)
        let previewHeight: CGFloat = 56
        let rawX = keyFrame.midX - (previewWidth / 2)
        let clampedX = max(4, min(view.bounds.width - previewWidth - 4, rawX))
        let y = max(2, keyFrame.minY - previewHeight - 4)

        keyPreviewOverlay.text = text
        keyPreviewOverlay.textColor = KeyboardTheme.keyForeground
        keyPreviewOverlay.backgroundColor = KeyboardTheme.keyPreviewBackground
        keyPreviewOverlay.layer.borderColor = KeyboardTheme.keyPreviewBorder.cgColor
        keyPreviewOverlay.frame = CGRect(x: clampedX, y: y, width: previewWidth, height: previewHeight)
        keyPreviewOverlay.isHidden = false
        view.bringSubviewToFront(keyPreviewOverlay)
    }

    private func hideKeyPreview() {
        keyPreviewOverlay.isHidden = true
    }

    private func triggerLightHaptic() {
        guard settings.hapticFeedbackEnabled else { return }
        impactFeedback.impactOccurred()
    }

    private func triggerSuccessHaptic() {
        guard settings.hapticFeedbackEnabled else { return }
        notificationFeedback.notificationOccurred(.success)
    }

    private func handleClearAction() {
        if translationMachine.state.isTranslating {
            cancelActiveTranslation()
            renderUI()
            return
        }
        cancelActiveTaskOnly()
        textCoordinator.clearTrackedComposition()
        translationMachine.clear()
        renderUI()
    }

    private func cancelActiveTranslation() {
        cancelActiveTaskOnly()
        translationMachine.cancelActiveTranslation()
    }

    private func cancelActiveTaskOnly() {
        activeTranslationTask?.cancel()
        activeTranslationTask = nil
    }

    // MARK: - Helpers & Rendering

    private func currentAvailability() -> TranslationAvailability {
        TranslationAvailabilityResolver.resolve(
            settings: settings,
            hasFullAccess: hasFullAccess,
            isOnline: reachability.isOnline,
            isSecureField: textDocumentProxy.isSecureTextEntry == true
        )
    }

    private func currentResolvedSourceText() -> String {
        return textCoordinator.resolveTextForTranslation(proxy: textDocumentProxy)
    }

    private func syncInputState(fromLocalKeystroke: Bool) {
        let isSecure = textDocumentProxy.isSecureTextEntry == true
        if isSecure {
            cancelActiveTaskOnly()
            translationMachine.handleInputChanged("", isSecureField: true)
            return
        }

        // If the host field was explicitly cleared (e.g., user sent the message in chat),
        // reset translation state cleanly so previous text is never left lingering.
        if !fromLocalKeystroke, textDocumentProxy.documentContextBeforeInput == "" {
            cancelActiveTaskOnly()
            translationMachine.clear()
            return
        }

        let trackedText = fromLocalKeystroke ? textCoordinator.rawBufferText : currentResolvedSourceText()
        if fromLocalKeystroke || translationMachine.state.preservedOriginalText != nil || !textCoordinator.rawBufferText.isEmpty {
            let previousRequestID = translationMachine.activeRequestID
            translationMachine.handleInputChanged(trackedText, isSecureField: false)
            if previousRequestID != nil && translationMachine.activeRequestID == nil {
                cancelActiveTaskOnly()
            }
        }
    }

    private func applyResponsiveLayout() {
        let isCompactHeight = traitCollection.verticalSizeClass == .compact
        let metrics = TranslationLayoutMetrics.metrics(
            for: translationMachine.mode,
            isCompactHeight: isCompactHeight,
            sizePreset: settings.keyboardSizePreset
        )
        toolbarView.applyLayoutMetrics(metrics)
        quickCalloutsBar.applyCompactHeight(isCompactHeight)
        panelView.applyLayoutMetrics(metrics)
        rowsView.applyLayoutMetrics(metrics)
    }

    private func renderUI(animated: Bool = false) {
        let isSecure = textDocumentProxy.isSecureTextEntry == true
        let sourceText = currentResolvedSourceText()
        let plan = textCoordinator.replacementPlan(proxy: textDocumentProxy)
        let presentation = TranslationWorkspacePresentation.make(
            machine: translationMachine,
            currentSourceText: sourceText,
            replacementPlan: plan,
            isSecureField: isSecure,
            isMockMode: settings.useMockTranslation
        )

        let applyVisibility = {
            let isTranslationMode = self.translationMachine.mode == .translation
            self.toolbarView.isHidden = isTranslationMode
            self.quickCalloutsBar.isHidden = isTranslationMode || isSecure || !self.settings.showQuickCallouts
            self.quickCalloutsBar.update(for: self.settings.targetLanguage)
            self.panelView.isHidden = !isTranslationMode
            self.panelView.render(
                presentation: presentation,
                targetLanguage: self.settings.targetLanguage,
                telexEnabled: self.settings.telexEnabled
            )
            self.toolbarView.update(
                targetLanguage: self.settings.targetLanguage,
                telexEnabled: self.settings.telexEnabled,
                bufferPreview: self.textCoordinator.currentBufferText,
                canTranslate: presentation.isTranslateEnabled,
                isTranslating: presentation.isLoading,
                isSecureField: isSecure,
                isMockMode: self.settings.useMockTranslation
            )
        }

        if animated {
            UIView.animate(withDuration: 0.16, delay: 0, options: [.curveEaseInOut, .allowUserInteraction]) {
                applyVisibility()
                self.view.layoutIfNeeded()
            }
        } else {
            applyVisibility()
        }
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
        let isPrimaryReturn = KeyboardLayout.isPrimaryReturnAction(for: textDocumentProxy.returnKeyType)
        rowsView.render(
            page: stateMachine.page,
            shiftState: stateMachine.shiftState,
            needsGlobeKey: needsInputModeSwitchKey,
            returnKeyTitle: returnTitle,
            isPrimaryReturnAction: isPrimaryReturn
        )
    }
}
