import SproutCore
import SwiftUI

enum Palette {
    static let sage = Color(hex: 0xA8B59A)
    static let cream = Color(hex: 0xF8F5EF)
    static let forest = Color(hex: 0x344C40)
    static let butter = Color(hex: 0xF1DCA2)
    static let rose = Color(hex: 0xD5ABA4)
    static let terracotta = Color(hex: 0xC98268)
    static let charcoal = Color(hex: 0x393A38)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

extension Font {
    static let display = Font.system(.largeTitle, design: .rounded, weight: .heavy)
    static let heading = Font.system(.title2, design: .rounded, weight: .bold)
}

struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.bold))
            .frame(maxWidth: .infinity, minHeight: 62)
            .background(Palette.forest.opacity(isEnabled ? 1 : 0.4), in: .capsule)
            .foregroundStyle(Palette.cream)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(duration: 0.25), value: configuration.isPressed)
    }
}

struct SecondaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 54)
            .background(Palette.sage.opacity(0.35), in: .capsule)
            .foregroundStyle(Palette.forest)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
    }
}

/// For actions that should be findable without inviting a tap.
struct QuietButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .frame(minHeight: 44)
            .padding(.horizontal, 12)
            .contentShape(.rect)
            .foregroundStyle(Palette.forest.opacity(configuration.isPressed ? 0.6 : 1))
    }
}

extension View {
    func card() -> some View {
        padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: .rect(cornerRadius: 28))
    }

    /// Keeps the main action in reach while the rest scrolls.
    func bottomBar(@ViewBuilder _ content: () -> some View) -> some View {
        safeAreaInset(edge: .bottom) {
            VStack(spacing: 6, content: content)
                .padding(.horizontal, 24)
                .padding(.vertical, 12)
                .frame(maxWidth: .infinity)
                .background(Palette.cream)
        }
    }

    /// Sky above and cream below, so pulling past either edge looks intended.
    func skyBackdrop() -> some View {
        background {
            VStack(spacing: 0) {
                Sky.top
                Palette.cream
            }
            .ignoresSafeArea()
        }
    }
}

enum Format {
    /// "1 hour, 15 minutes"
    static func words(_ seconds: TimeInterval) -> String { string(seconds, .full) }

    /// "1h 15m"
    static func short(_ seconds: TimeInterval) -> String { string(seconds, .abbreviated) }

    private static func string(_ seconds: TimeInterval, _ style: DateComponentsFormatter.UnitsStyle) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = style
        return formatter.string(from: max(0, seconds)) ?? ""
    }

    /// "1:14:59". Rounded up, so it never reads zero while time remains.
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds).rounded(.up))
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }

    static func days(_ count: Int) -> String { count == 1 ? "1 day" : "\(count) days" }

    static func count(_ count: Int, _ unit: Milestone.Unit) -> String {
        switch unit {
        case .sessions: return count == 1 ? "1 session" : "\(count) sessions"
        case .streakDays: return "\(days(count)) in a row"
        case .hours: return count == 1 ? "1 hour" : "\(count) hours"
        }
    }
}
