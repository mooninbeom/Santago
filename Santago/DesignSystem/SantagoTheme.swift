import SwiftUI

enum SantagoTheme {
    static let appIconBackground = Color(red: 0.9843137255, green: 0.9647058824, blue: 0.9333333333)
    static let cream = Color(red: 0.98, green: 0.95, blue: 0.88)
    static let sage = Color(red: 0.45, green: 0.62, blue: 0.47)
    static let deepGreen = Color(red: 0.18, green: 0.36, blue: 0.27)
    static let sky = Color(red: 0.72, green: 0.86, blue: 0.91)
    static let peach = Color(red: 0.96, green: 0.68, blue: 0.52)
    static let softWhite = Color(red: 1.0, green: 0.99, blue: 0.96)
    static let ink = Color(red: 0.12, green: 0.18, blue: 0.15)
    static let mutedText = Color(red: 0.42, green: 0.47, blue: 0.42)
    static let card = Color(red: 1.0, green: 0.99, blue: 0.96)
    static let mist = Color(red: 0.88, green: 0.94, blue: 0.93)
    static let meadow = Color(red: 0.78, green: 0.87, blue: 0.70)
    static let albumShadow = Color.black.opacity(0.09)
    static let hairline = Color(red: 0.82, green: 0.86, blue: 0.78)

    static var backgroundGradient: LinearGradient {
        LinearGradient(
            colors: [
                Color(red: 0.94, green: 0.98, blue: 0.96),
                Color(red: 1.0, green: 0.97, blue: 0.91),
                cream
            ],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    static var cardGradient: LinearGradient {
        LinearGradient(
            colors: [
                card,
                Color(red: 0.97, green: 0.98, blue: 0.94)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

struct SantagoCardModifier: ViewModifier {
    var cornerRadius: CGFloat = 24
    var shadowOpacity: Double = 1

    func body(content: Content) -> some View {
        content
            .background(SantagoTheme.cardGradient)
            .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .stroke(.white.opacity(0.72), lineWidth: 1)
            }
            .shadow(color: SantagoTheme.albumShadow.opacity(shadowOpacity), radius: 22, x: 0, y: 12)
    }
}

extension View {
    func santagoCard(cornerRadius: CGFloat = 24, shadowOpacity: Double = 1) -> some View {
        modifier(SantagoCardModifier(cornerRadius: cornerRadius, shadowOpacity: shadowOpacity))
    }
}

struct SantagoPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 15)
            .background(
                LinearGradient(
                    colors: [
                        SantagoTheme.deepGreen.opacity(configuration.isPressed ? 0.8 : 1.0),
                        Color(red: 0.25, green: 0.45, blue: 0.34).opacity(configuration.isPressed ? 0.78 : 1.0)
                    ],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .shadow(color: SantagoTheme.deepGreen.opacity(configuration.isPressed ? 0.10 : 0.22), radius: 14, y: 7)
    }
}

struct SantagoSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(SantagoTheme.deepGreen)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 14)
            .background(SantagoTheme.softWhite.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(SantagoTheme.sage.opacity(0.25), lineWidth: 1)
            }
    }
}

struct SantagoCoachMarkButtonStyle: ButtonStyle {
    enum Variant {
        case primary
        case secondary
    }

    var variant: Variant = .primary

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.bold))
            .foregroundStyle(foregroundStyle)
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 48)
            .padding(.horizontal, 12)
            .background(backgroundStyle(isPressed: configuration.isPressed))
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var foregroundStyle: Color {
        switch variant {
        case .primary:
            .white
        case .secondary:
            SantagoTheme.deepGreen
        }
    }

    private func backgroundStyle(isPressed: Bool) -> Color {
        switch variant {
        case .primary:
            SantagoTheme.deepGreen.opacity(isPressed ? 0.82 : 1)
        case .secondary:
            SantagoTheme.mist.opacity(isPressed ? 0.58 : 0.72)
        }
    }
}
