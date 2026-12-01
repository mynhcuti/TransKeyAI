import UIKit

enum KeyboardTheme {
    static let keyCornerRadius: CGFloat = 6.0
    static let panelCornerRadius: CGFloat = 12.0
    static let pillCornerRadius: CGFloat = 8.0
    static let paneCornerRadius: CGFloat = 8.0

    static let keyboardBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1.0)
            : UIColor(red: 0.82, green: 0.83, blue: 0.86, alpha: 1.0)
    }

    static let keyBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.27, green: 0.27, blue: 0.29, alpha: 1.0)
            : UIColor.white
    }

    static let keyHighlightedBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.40, green: 0.40, blue: 0.43, alpha: 1.0)
            : UIColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1.0)
    }

    static let systemKeyBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.20, green: 0.20, blue: 0.22, alpha: 1.0)
            : UIColor(red: 0.68, green: 0.70, blue: 0.74, alpha: 1.0)
    }

    static let keyForeground = UIColor { trait in
        trait.userInterfaceStyle == .dark ? .white : UIColor(white: 0.10, alpha: 1.0)
    }

    static let secondaryText = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.72, alpha: 1.0)
            : UIColor(white: 0.36, alpha: 1.0)
    }

    static let tertiaryText = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.54, alpha: 1.0)
            : UIColor(white: 0.50, alpha: 1.0)
    }

    static let keyShadow = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.black.withAlphaComponent(0.55)
            : UIColor.black.withAlphaComponent(0.24)
    }

    static let surfaceBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.16, green: 0.16, blue: 0.18, alpha: 1.0)
            : UIColor(red: 0.96, green: 0.97, blue: 0.98, alpha: 1.0)
    }

    static let paneBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.12, green: 0.12, blue: 0.14, alpha: 1.0)
            : UIColor.white
    }

    static let surfaceBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.11)
            : UIColor.black.withAlphaComponent(0.09)
    }

    static let secondaryButtonBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.24, green: 0.24, blue: 0.27, alpha: 1.0)
            : UIColor(red: 0.89, green: 0.90, blue: 0.93, alpha: 1.0)
    }

    static let disabledButtonBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.21, green: 0.21, blue: 0.23, alpha: 1.0)
            : UIColor(red: 0.90, green: 0.91, blue: 0.93, alpha: 1.0)
    }

    static let disabledButtonForeground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(white: 0.48, alpha: 1.0)
            : UIColor(white: 0.56, alpha: 1.0)
    }

    static let accent = UIColor(red: 0.09, green: 0.48, blue: 0.96, alpha: 1.0)

    static let accentSoft = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.09, green: 0.48, blue: 0.96, alpha: 0.22)
            : UIColor(red: 0.09, green: 0.48, blue: 0.96, alpha: 0.12)
    }

    static let warningBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.32, green: 0.22, blue: 0.09, alpha: 1.0)
            : UIColor(red: 1.0, green: 0.95, blue: 0.85, alpha: 1.0)
    }

    static let warningForeground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 1.0, green: 0.78, blue: 0.36, alpha: 1.0)
            : UIColor(red: 0.65, green: 0.39, blue: 0.03, alpha: 1.0)
    }

    static let errorBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.32, green: 0.13, blue: 0.14, alpha: 1.0)
            : UIColor(red: 0.99, green: 0.91, blue: 0.91, alpha: 1.0)
    }

    static let errorForeground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 1.0, green: 0.54, blue: 0.54, alpha: 1.0)
            : UIColor(red: 0.75, green: 0.16, blue: 0.16, alpha: 1.0)
    }

    static let successBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.11, green: 0.27, blue: 0.16, alpha: 1.0)
            : UIColor(red: 0.89, green: 0.97, blue: 0.91, alpha: 1.0)
    }

    static let successForeground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.45, green: 0.90, blue: 0.56, alpha: 1.0)
            : UIColor(red: 0.10, green: 0.52, blue: 0.22, alpha: 1.0)
    }

    static let keyPreviewBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.34, green: 0.34, blue: 0.37, alpha: 1.0)
            : UIColor.white
    }

    static let keyPreviewBorder = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor.white.withAlphaComponent(0.16)
            : UIColor.black.withAlphaComponent(0.12)
    }

    static let calloutChipBackground = UIColor { trait in
        trait.userInterfaceStyle == .dark
            ? UIColor(red: 0.22, green: 0.22, blue: 0.25, alpha: 1.0)
            : UIColor.white.withAlphaComponent(0.92)
    }
}
