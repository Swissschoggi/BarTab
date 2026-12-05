import SwiftUI

/* Hallmark · macrostructure: in-place native shell · theme: warm burgundy/cream · genre: editorial
 * pre-emit critique: P5 H5 E5 S4 R5 V4
 * slop test: pass
 */

// MARK: - Spacing scale

enum BartapSpacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 28
    static let xxl: CGFloat = 40
}

// MARK: - Corner radius scale

enum BartapRadius {
    static let sheet: CGFloat = 24
    static let card: CGFloat = 20
    static let control: CGFloat = 14
    static let chip: CGFloat = 8
}

// MARK: - Layered background

/// Warm layered gradient used behind every screen, mirroring the
/// canvas + radial glow treatment from the reference design system.
struct BartapBackground: View {
    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    Color.BartapBackground,
                    Color.BartapBackground,
                    Color.BartapPrimary.opacity(0.07)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.BartapAccent.opacity(0.16), .clear],
                center: .topTrailing,
                startRadius: 10,
                endRadius: 520
            )
        }
        .ignoresSafeArea()
    }
}

/// Subtle scale/opacity press feedback shared by pill and tab controls.
struct BartapPressableStyle: ButtonStyle {
    var scale: CGFloat = 0.96

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? scale : 1)
            .opacity(configuration.isPressed ? 0.86 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.65), value: configuration.isPressed)
    }
}

/// Capsule segmented control with a sliding fill, matching the
/// reference design system's mode switcher.
struct BartapSegmentedControl<Item: Hashable>: View {
    let items: [Item]
    @Binding var selection: Item
    let title: (Item) -> String
    @Namespace private var namespace

    init(items: [Item],
         selection: Binding<Item>,
         title: @escaping (Item) -> String) {
        self.items = items
        self._selection = selection
        self.title = title
    }

    var body: some View {
        HStack(spacing: 4) {
            ForEach(items, id: \.self) { item in
                Button {
                    HapticEngine.lightTap()
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.78)) {
                        selection = item
                    }
                } label: {
                    Text(title(item))
                        .font(.caption.weight(selection == item ? .semibold : .regular))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.vertical, 8)
                        .frame(maxWidth: .infinity)
                        .foregroundColor(selection == item ? .BartapOnPrimary : .BartapText)
                        .background {
                            if selection == item {
                                Capsule(style: .continuous)
                                    .fill(Color.BartapPrimary)
                                    .matchedGeometryEffect(id: "segment", in: namespace)
                            }
                        }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
        .background(Color.BartapCardFill, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .stroke(Color.BartapCardBorder, lineWidth: 1)
        )
    }
}

// MARK: - Typographic scale

extension Font {

    /// Screen title.
    static let BartapDisplay = Font.system(size: 28, weight: .bold, design: .rounded)

    /// Large in-content title.
    static let BartapTitle = Font.system(size: 22, weight: .bold, design: .rounded)

    /// Section / card heading.
    static let BartapHeading = Font.system(size: 15, weight: .semibold, design: .default)

    /// Big numeric stat.
    static let BartapStat = Font.system(size: 20, weight: .bold, design: .rounded)

    /// Primary body text.
    static let BartapBody = Font.system(size: 15, weight: .regular, design: .default)

    /// Emphasized body text.
    static let BartapBodySemibold = Font.system(size: 15, weight: .semibold, design: .default)

    /// Secondary text / captions.
    static let BartapCaption = Font.system(size: 13, weight: .medium, design: .default)

    /// Small captions.
    static let BartapSmall = Font.system(size: 12, weight: .regular, design: .default)

    /// Tiny labels / counts.
    static let BartapTiny = Font.system(size: 11, weight: .medium, design: .default)

    /// Counts inside badge dots.
    static let BartapBadge = Font.system(size: 9, weight: .bold, design: .rounded)

    /// Tab-bar glyph.
    static let BartapTabIcon = Font.system(size: 18, weight: .semibold)

    /// Tab-bar label under the glyph.
    static let BartapTabLabel = Font.system(size: 10, weight: .semibold, design: .rounded)

    // MARK: - SF Symbol icon scale

    /// Standard empty-state glyph.
    static let BartapEmptyIcon = Font.system(size: 36, weight: .regular)

    /// Large hero / onboarding glyph.
    static let BartapEmptyIconLarge = Font.system(size: 44, weight: .regular)
}

// MARK: - Date relative formatting

extension Date {
    var relativeFormatted: String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: self, relativeTo: Date())
    }
}

// MARK: - Screen header

struct BartapScreenHeader: View {

    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Capsule(style: .continuous)
                .fill(Color.BartapPrimary)
                .frame(width: 30, height: 3)
                .padding(.bottom, 2)

            Text(title)
                .font(.BartapDisplay)
                .tracking(-0.4)
                .foregroundColor(.BartapText)

            Text(subtitle)
                .font(.BartapBody)
                .foregroundColor(.BartapSecondary)
                .lineSpacing(4)
        }
        .padding(.top, BartapSpacing.xs)
    }
}

// MARK: - Cards

extension View {

    func BartapCard(
        cornerRadius: CGFloat = BartapRadius.card,
        fill: Color = Color.BartapCardFill,
        padding: CGFloat = BartapSpacing.md,
        shadow: Bool = true
    ) -> some View {
        self
            .padding(padding)
            .frame(
                maxWidth: .infinity,
                alignment: .leading
            )
            .background(
                RoundedRectangle(
                    cornerRadius: cornerRadius,
                    style: .continuous
                )
                .fill(fill)
            )
            .overlay(
                RoundedRectangle(
                    cornerRadius: cornerRadius,
                    style: .continuous
                )
                .stroke(Color.BartapCardBorder, lineWidth: 1)
            )
            .shadow(
                color: Color.BartapShadow.opacity(shadow ? 0.06 : 0),
                radius: shadow ? 14 : 0,
                x: 0,
                y: shadow ? 8 : 0
            )
    }
}

// MARK: - Primary button

extension View {

    func BartapPrimaryButton(
        cornerRadius: CGFloat = 16
    ) -> some View {
        self
            .font(.BartapBodySemibold)
            .foregroundColor(.BartapOnPrimary)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(
                LinearGradient(
                    colors: [Color.BartapPrimary, Color.BartapPrimaryDeep],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(
                RoundedRectangle(
                    cornerRadius: cornerRadius,
                    style: .continuous
                )
            )
            .shadow(color: Color.BartapPrimary.opacity(0.32), radius: 14, x: 0, y: 7)
    }

    /// Quiet secondary action.
    func BartapSecondaryButton(
        cornerRadius: CGFloat = BartapRadius.control
    ) -> some View {
        self
            .font(.BartapBodySemibold)
            .foregroundColor(.BartapText)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity)
            .background(Color.BartapCardFill)
            .clipShape(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(Color.BartapCardBorder, lineWidth: 1)
            )
            .shadow(color: Color.BartapShadow.opacity(0.06), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Pill button

extension View {

    func BartapPillButton(
        color: Color = .BartapPrimary
    ) -> some View {
        self
            .font(.BartapCaption.weight(.semibold))
            .foregroundColor(color)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(color.opacity(0.13), in: Capsule(style: .continuous))
            .overlay(
                Capsule(style: .continuous)
                    .stroke(color.opacity(0.18), lineWidth: 1)
            )
    }
}

// MARK: - Section header

struct BartapSectionHeader: View {

    let title: String
    var count: Int? = nil

    var body: some View {
        HStack {
            Text(title.uppercased())
                .font(.BartapCaption.weight(.bold))
                .tracking(1.8)
                .foregroundColor(.BartapPrimary)

            Spacer()

            if let count = count {
                Text("\(count)")
                    .font(.BartapSmall.weight(.semibold))
                    .foregroundColor(.BartapPrimary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 3)
                    .background(
                        Capsule(style: .continuous)
                            .fill(Color.BartapPrimary.opacity(0.12))
                    )
            }
        }
    }
}

// MARK: - List container

struct BartapListContainer<Data: RandomAccessCollection, RowContent: View>: View
where Data.Element: Identifiable {

    let data: Data
    @ViewBuilder let rowContent: (Data.Element) -> RowContent

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Array(data.enumerated()), id: \.element.id) { index, element in
                rowContent(element)
                    .padding(.vertical, BartapSpacing.sm)
                    .padding(.horizontal, BartapSpacing.md)

                if index < data.count - 1 {
                    Divider()
                        .padding(.leading, BartapSpacing.md)
                }
            }
        }
        .background(
            RoundedRectangle(cornerRadius: BartapRadius.card, style: .continuous)
                .fill(Color.BartapCardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: BartapRadius.card, style: .continuous)
                .stroke(Color.BartapCardBorder, lineWidth: 1)
        )
        .shadow(color: Color.BartapShadow.opacity(0.05), radius: 12, x: 0, y: 6)
    }
}

// MARK: - Compact info bar

struct BartapInfoBar: View {

    let icon: String
    let title: String
    let value: String
    var trailingValue: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: BartapSpacing.sm) {
                ZStack {
                    Circle()
                        .fill(Color.BartapPrimary.opacity(0.1))
                        .frame(width: 34, height: 34)
                    Image(systemName: icon)
                        .font(.BartapCaption)
                        .foregroundColor(.BartapPrimary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.BartapTiny)
                        .foregroundColor(.BartapSecondary)
                    Text(value)
                        .font(.BartapBodySemibold)
                        .foregroundColor(.BartapText)
                        .lineLimit(1)
                }

                Spacer(minLength: BartapSpacing.xs)

                if let trailingValue {
                    Text(trailingValue)
                        .font(.BartapCaption)
                        .foregroundColor(.BartapPrimary)
                }

                Image(systemName: "chevron.down")
                    .font(.BartapTiny.weight(.semibold))
                    .foregroundColor(.BartapSecondary)
            }
            .padding(.horizontal, BartapSpacing.md)
            .padding(.vertical, BartapSpacing.xs)
        }
        .buttonStyle(.plain)
        .background(Color.BartapCardFill)
        .clipShape(RoundedRectangle(cornerRadius: BartapRadius.control, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: BartapRadius.control, style: .continuous)
                .stroke(Color.BartapCardBorder, lineWidth: 1)
        )
        .shadow(color: Color.BartapShadow.opacity(0.05), radius: 10, x: 0, y: 5)
    }
}

// MARK: - Input field

struct BartapFieldStyle: TextFieldStyle {
    func _body(configuration: TextField<Self._Label>) -> some View {
        configuration
            .font(.BartapBody)
            .padding(.horizontal, BartapSpacing.md)
            .padding(.vertical, 12)
            .background(Color.BartapCardFill)
            .clipShape(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.BartapCardBorder, lineWidth: 1)
            )
    }
}

extension View {
    func BartapFieldSurface() -> some View {
        self
            .padding(.horizontal, BartapSpacing.md)
            .padding(.vertical, 12)
            .background(Color.BartapCardFill)
            .clipShape(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.BartapCardBorder, lineWidth: 1)
            )
    }
}

// MARK: - Price formatting

extension Decimal {

    var formattedAmount: String {

        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        formatter.minimumFractionDigits = 2
        formatter.maximumFractionDigits = 2

        return formatter.string(
            from: self as NSDecimalNumber
        ) ?? description
    }
}

// MARK: - Input validation

enum InputValidator {

    static let maxDisplayNameLength = 40
    static let maxBrandNameLength = 60
    static let maxCommentLength = 200

    static func validateDisplayName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Please enter a name." }
        if trimmed.count > maxDisplayNameLength {
            return "Name must be \(maxDisplayNameLength) characters or fewer."
        }
        return nil
    }

    static func validateBrandName(_ name: String) -> String? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return "Please enter a brand name." }
        if trimmed.count > maxBrandNameLength {
            return "Name must be \(maxBrandNameLength) characters or fewer."
        }
        return nil
    }

    static func validateEmail(_ email: String) -> Bool {
        let trimmed = email.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.range(
            of: #"^[A-Z0-9a-z._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$"#,
            options: .regularExpression
        ) != nil
    }
}

// MARK: - Skeleton loading

struct SkeletonModifier: ViewModifier {

    @State private var phase: CGFloat = -1

    func body(content: Content) -> some View {
        content
            .overlay(
                LinearGradient(
                    colors: [
                        Color.BartapPillFill,
                        Color.BartapCardBorder,
                        Color.BartapPillFill
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .offset(x: phase * 400)
                .mask(content)
            )
            .onAppear {
                withAnimation(
                    .linear(duration: 1.2)
                    .repeatForever(autoreverses: false)
                ) {
                    phase = 1
                }
            }
    }
}

extension View {

    func skeleton() -> some View {
        modifier(SkeletonModifier())
    }
}

// MARK: - Empty state

struct EmptyStateView: View {

    let icon: String
    let title: String
    let message: String

    var body: some View {
        VStack(spacing: 16) {
            ZStack {
                Circle()
                    .fill(Color.BartapPrimary.opacity(0.12))
                    .frame(width: 92, height: 92)
                Image(systemName: icon)
                    .font(.system(size: 36, weight: .semibold))
                    .foregroundColor(.BartapPrimary)
                    .accessibilityHidden(true)
            }

            Text(title)
                .font(.BartapTitle)
                .foregroundColor(.BartapText)

            Text(message)
                .font(.BartapCaption)
                .foregroundColor(.BartapSecondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
                .padding(.horizontal, BartapSpacing.lg)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .background(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .fill(Color.BartapCardFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 26, style: .continuous)
                .stroke(Color.BartapCardBorder, lineWidth: 1)
        )
        .shadow(color: Color.BartapShadow.opacity(0.06), radius: 18, x: 0, y: 10)
    }
}

// MARK: - Search field

struct BartapSearchField: View {

    @Binding var text: String
    var placeholder: String = "Search..."

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .foregroundColor(.BartapPrimary)
                .font(.BartapBody.weight(.semibold))

            TextField(placeholder, text: $text)
                .font(.BartapBody)
                .textFieldStyle(.plain)
                .autocorrectionDisabled()

            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundColor(.BartapSecondary)
                }
                .buttonStyle(BartapPressableStyle(scale: 0.85))
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        .background(Color.BartapCardFill, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.BartapCardBorder, lineWidth: 1)
        )
    }
}

struct BarRowSkeleton: View {

    var body: some View {
        HStack(spacing: BartapSpacing.sm) {
            RoundedRectangle(cornerRadius: BartapRadius.chip)
                .fill(Color.BartapSurface)
                .frame(width: 50, height: 50)

            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.BartapSurface)
                    .frame(width: 140, height: 14)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.BartapCardBorder.opacity(0.7))
                    .frame(width: 100, height: 10)

                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.BartapCardBorder.opacity(0.7))
                    .frame(width: 80, height: 10)
            }

            Spacer()
        }
        .padding(.vertical, 4)
        .skeleton()
    }
}
