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

struct PrimaryButton: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.title3.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 60)
            .background(Palette.forest.opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4),
                        in: .rect(cornerRadius: 20))
            .foregroundStyle(Palette.cream)
    }
}

struct SecondaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(Palette.sage.opacity(configuration.isPressed ? 0.6 : 0.35), in: .rect(cornerRadius: 20))
            .foregroundStyle(Palette.forest)
    }
}

extension View {
    func card() -> some View {
        padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: .rect(cornerRadius: 24))
    }
}

enum Format {
    /// "1 hour, 15 minutes"
    static func words(_ seconds: TimeInterval) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = .full
        return formatter.string(from: max(0, seconds)) ?? ""
    }

    /// "1:14:59". Rounded up, so it never reads zero while time remains.
    static func countdown(_ seconds: TimeInterval) -> String {
        let total = Int(max(0, seconds).rounded(.up))
        let (hours, minutes, rest) = (total / 3600, total / 60 % 60, total % 60)
        return hours > 0 ? String(format: "%d:%02d:%02d", hours, minutes, rest) : String(format: "%d:%02d", minutes, rest)
    }
}
