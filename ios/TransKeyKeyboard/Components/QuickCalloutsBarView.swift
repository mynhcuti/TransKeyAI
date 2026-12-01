import UIKit
import TransKeyCore

/// Compact horizontal strip of 1-tap 0ms gaming/chat callouts displayed above the letter rows.
final class QuickCalloutsBarView: UIView {
    var onSelectCallout: ((QuickCallout) -> Void)?

    private let scrollView = UIScrollView()
    private let stackView = UIStackView()
    private let bottomDivider = UIView()
    private var heightConstraint: NSLayoutConstraint?

    private var renderedLanguage: TargetLanguage?
    private var currentCallouts: [QuickCallout] = []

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

        scrollView.translatesAutoresizingMaskIntoConstraints = false
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.alwaysBounceHorizontal = true
        addSubview(scrollView)

        stackView.translatesAutoresizingMaskIntoConstraints = false
        stackView.axis = .horizontal
        stackView.alignment = .center
        stackView.spacing = 6
        scrollView.addSubview(stackView)

        bottomDivider.translatesAutoresizingMaskIntoConstraints = false
        bottomDivider.backgroundColor = KeyboardTheme.surfaceBorder
        addSubview(bottomDivider)

        let height = heightAnchor.constraint(equalToConstant: 32)
        height.priority = .defaultHigh
        heightConstraint = height

        NSLayoutConstraint.activate([
            height,
            scrollView.leadingAnchor.constraint(equalTo: leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: trailingAnchor),
            scrollView.topAnchor.constraint(equalTo: topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: bottomAnchor),

            stackView.leadingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.leadingAnchor, constant: 8),
            stackView.trailingAnchor.constraint(equalTo: scrollView.contentLayoutGuide.trailingAnchor, constant: -8),
            stackView.topAnchor.constraint(equalTo: scrollView.frameLayoutGuide.topAnchor),
            stackView.bottomAnchor.constraint(equalTo: scrollView.frameLayoutGuide.bottomAnchor),

            bottomDivider.leadingAnchor.constraint(equalTo: leadingAnchor),
            bottomDivider.trailingAnchor.constraint(equalTo: trailingAnchor),
            bottomDivider.bottomAnchor.constraint(equalTo: bottomAnchor),
            bottomDivider.heightAnchor.constraint(equalToConstant: 0.5),
        ])
    }

    func applyCompactHeight(_ isCompact: Bool) {
        heightConstraint?.constant = isCompact ? 28 : 32
    }

    func update(for targetLanguage: TargetLanguage) {
        guard renderedLanguage != targetLanguage else { return }
        renderedLanguage = targetLanguage
        currentCallouts = QuickCallout.presets(for: targetLanguage)

        stackView.arrangedSubviews.forEach { subview in
            stackView.removeArrangedSubview(subview)
            subview.removeFromSuperview()
        }

        let badge = UIImageView(image: UIImage(systemName: "bolt.fill"))
        badge.translatesAutoresizingMaskIntoConstraints = false
        badge.tintColor = KeyboardTheme.accent
        badge.contentMode = .scaleAspectFit
        NSLayoutConstraint.activate([
            badge.widthAnchor.constraint(equalToConstant: 12),
            badge.heightAnchor.constraint(equalToConstant: 12),
        ])
        stackView.addArrangedSubview(badge)

        for (index, callout) in currentCallouts.enumerated() {
            let button = UIButton(type: .system)
            button.tag = index
            button.setTitle(callout.label, for: .normal)
            button.titleLabel?.font = .systemFont(ofSize: 11.5, weight: .medium)
            button.setTitleColor(KeyboardTheme.keyForeground, for: .normal)
            button.backgroundColor = KeyboardTheme.calloutChipBackground
            button.layer.cornerRadius = 11
            button.layer.borderWidth = 0.5
            button.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
            button.contentEdgeInsets = UIEdgeInsets(top: 4, left: 9, bottom: 4, right: 9)
            button.accessibilityLabel = "Gửi nhanh: \(callout.label)"
            button.accessibilityHint = "Chèn ngay \(callout.text)"
            button.addTarget(self, action: #selector(calloutTapped(_:)), for: .touchUpInside)
            stackView.addArrangedSubview(button)
        }
    }

    override func traitCollectionDidChange(_ previousTraitCollection: UITraitCollection?) {
        super.traitCollectionDidChange(previousTraitCollection)
        for view in stackView.arrangedSubviews {
            if let button = view as? UIButton {
                button.layer.borderColor = KeyboardTheme.surfaceBorder.cgColor
            }
        }
    }

    @objc private func calloutTapped(_ sender: UIButton) {
        guard sender.tag >= 0 && sender.tag < currentCallouts.count else { return }
        onSelectCallout?(currentCallouts[sender.tag])
    }
}
