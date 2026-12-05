import SwiftUI
import UIKit

extension UIColor {

    /// Dynamic burgundy backing `Color.BartapPrimary`.
    /// Use this where UIKit needs a tint color (navigation bar back arrows, bar buttons).
    static let BartapPrimaryTint = UIColor { traitCollection in
        traitCollection.userInterfaceStyle == .dark
            ? UIColor(
                red: 0xD4 / 255,
                green: 0x89 / 255,
                blue: 0x9A / 255,
                alpha: 1
            )
            : UIColor(
                red: 0x6B / 255,
                green: 0x27 / 255,
                blue: 0x37 / 255,
                alpha: 1
            )
    }

    /// Dynamic warm cream backing `Color.BartapBackground`.
    /// Use this where UIKit needs the app background color (navigation bar backgrounds).
    static let BartapBackgroundTint = UIColor { traitCollection in
        traitCollection.userInterfaceStyle == .dark
            ? UIColor(
                red: 0x1A / 255,
                green: 0x16 / 255,
                blue: 0x13 / 255,
                alpha: 1
            )
            : UIColor(
                red: 0xF7 / 255,
                green: 0xF1 / 255,
                blue: 0xE3 / 255,
                alpha: 1
            )
    }
}

extension Color {

    private static func BartapAdaptive(
        light: UIColor,
        dark: UIColor
    ) -> Color {
        Color(
            UIColor { traitCollection in
                traitCollection.userInterfaceStyle == .dark
                    ? dark
                    : light
            }
        )
    }

    // MARK: - Primary (burgundy)

    static let BartapPrimary = Color(.BartapPrimaryTint)

    /// Deeper burgundy used as the second stop of the primary gradient.
    static let BartapPrimaryDeep = BartapAdaptive(
        light: UIColor(
            red: 0x4A / 255,
            green: 0x18 / 255,
            blue: 0x24 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0xB0 / 255,
            green: 0x6A / 255,
            blue: 0x7C / 255,
            alpha: 1
        )
    )

    // MARK: - Fixed semantic colors

    /// Content drawn on top of a filled primary/colored surface.
    static let BartapOnPrimary = Color.white

    /// Neutral shadow/scrim color; always used with an explicit opacity.
    static let BartapShadow = Color.black

    /// Google's brand blue, only used on the third-party sign-in mark.
    static let BartapGoogleBlue = Color(
        red: 0.26,
        green: 0.52,
        blue: 0.96
    )

    // MARK: - Accent (gold)

    static let BartapAccent = BartapAdaptive(
        light: UIColor(
            red: 0xC9 / 255,
            green: 0xA2 / 255,
            blue: 0x27 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0xC9 / 255,
            green: 0xA2 / 255,
            blue: 0x27 / 255,
            alpha: 1
        )
    )

    // MARK: - Background (warm cream)

    static let BartapBackground = Color(.BartapBackgroundTint)

    // MARK: - Text (warm charcoal)

    static let BartapText = BartapAdaptive(
        light: UIColor(
            red: 0x2C / 255,
            green: 0x26 / 255,
            blue: 0x22 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0xF5 / 255,
            green: 0xF0 / 255,
            blue: 0xE8 / 255,
            alpha: 1
        )
    )

    // MARK: - Secondary text (warm gray)

    static let BartapSecondary = BartapAdaptive(
        light: UIColor(
            red: 0x9A / 255,
            green: 0x90 / 255,
            blue: 0x84 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0xA0 / 255,
            green: 0x98 / 255,
            blue: 0x8C / 255,
            alpha: 1
        )
    )

    // MARK: - Card fill (warm cream)

    static let BartapCardFill = BartapAdaptive(
        light: UIColor(
            red: 0xFF / 255,
            green: 0xFA / 255,
            blue: 0xF0 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0x20 / 255,
            green: 0x1C / 255,
            blue: 0x18 / 255,
            alpha: 1
        )
    )

    // MARK: - Card border (crisp hairline, not a glow)

    static let BartapCardBorder = BartapAdaptive(
        light: UIColor(
            red: 0xE4 / 255,
            green: 0xDA / 255,
            blue: 0xCA / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0x33 / 255,
            green: 0x2C / 255,
            blue: 0x25 / 255,
            alpha: 1
        )
    )

    // MARK: - Elevated surface (one step above background, e.g. text fields, chips)

    static let BartapSurface = BartapAdaptive(
        light: UIColor(
            red: 0xEF / 255,
            green: 0xE8 / 255,
            blue: 0xD9 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0x24 / 255,
            green: 0x1F / 255,
            blue: 0x1A / 255,
            alpha: 1
        )
    )

    // MARK: - Danger (brick red, tuned to sit with the warm palette)

    static let BartapDanger = BartapAdaptive(
        light: UIColor(
            red: 0xB8 / 255,
            green: 0x3A / 255,
            blue: 0x33 / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0xE0 / 255,
            green: 0x8A / 255,
            blue: 0x82 / 255,
            alpha: 1
        )
    )

    // MARK: - Warning (amber, distinct from the gold accent)

    static let BartapWarning = BartapAdaptive(
        light: UIColor(
            red: 0xB8 / 255,
            green: 0x74 / 255,
            blue: 0x1F / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0xE0 / 255,
            green: 0xAB / 255,
            blue: 0x62 / 255,
            alpha: 1
        )
    )

    // MARK: - Success green (sage)

    static let BartapSuccess = BartapAdaptive(
        light: UIColor(
            red: 0x5A / 255,
            green: 0x9E / 255,
            blue: 0x6F / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0x7A / 255,
            green: 0xBE / 255,
            blue: 0x8F / 255,
            alpha: 1
        )
    )

    // MARK: - Soft pill fill (warm sand)

    static let BartapPillFill = BartapAdaptive(
        light: UIColor(
            red: 0xF2 / 255,
            green: 0xEB / 255,
            blue: 0xDF / 255,
            alpha: 1
        ),
        dark: UIColor(
            red: 0x2C / 255,
            green: 0x26 / 255,
            blue: 0x20 / 255,
            alpha: 1
        )
    )

    // MARK: - Gradient helpers

    static let BartapGradientStart = BartapPrimary

    static let BartapGradientEnd = BartapAccent

    // MARK: - Semantic tokens (modern design-system aliases)
    // Web/shadcn-style semantic names mapped onto the Bartap palette so
    // components can be expressed in background/foreground/primary/muted/
    // accent/border terms, matching the cross-platform design language.

    static let background = BartapBackground
    static let foreground = BartapText
    static let primary = BartapPrimary
    static let muted = BartapSecondary
    static let accent = BartapAccent
    static let border = BartapCardBorder
    static let surface = BartapSurface
    static let danger = BartapDanger
    static let success = BartapSuccess
    static let warning = BartapWarning
}
