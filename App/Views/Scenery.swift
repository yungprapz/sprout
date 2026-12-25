import SproutCore
import SwiftUI

enum Motion {
    /// UI tests turn endless motion off, because XCTest waits for screens to settle.
    static let isStill = ProcessInfo.processInfo.arguments.contains("-stillImages")
}

/// A gentle lean from side to side, as if in a light breeze.
struct Breeze: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    var delay = 0.0
    @State private var leansRight = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(leansRight ? 1.6 : -1.6), anchor: .bottom)
            .onAppear {
                guard !reduceMotion, !Motion.isStill else { return }
                withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true).delay(delay)) { leansRight = true }
            }
    }
}

/// The time and season the garden is drawn in.
struct Sky {
    let hour: Double
    let season: Season

    init(date: Date = Date()) {
        let parts = Calendar.current.dateComponents([.hour, .minute, .month], from: date)
        hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
        season = Season(month: parts.month ?? 6, isSouthern: Self.southern.contains(Locale.current.region?.identifier ?? ""))
    }

    private static let southern: Set = ["AR", "AU", "BO", "BR", "BW", "CL", "LS", "MG", "MU", "MZ", "NA", "NZ", "PE", "PY", "SZ", "UY", "ZA", "ZM", "ZW"]

    var phase: DayPhase { DayPhase(hour: hour) }

    /// Every version is light enough for dark text.
    var top: Color {
        switch phase {
        case .dawn: return Color(hex: 0xF7DDCB)
        case .day: return Color(hex: 0xBFDCE6)
        case .dusk: return Color(hex: 0xEFC9B4)
        case .night: return Color(hex: 0xB4BDDC)
        }
    }

    var gradient: LinearGradient {
        LinearGradient(colors: [top, phase == .night ? Color(hex: 0xE6E1EC) : Color(hex: 0xFAF0DA)],
                       startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.6))
    }

    var greeting: String {
        switch hour {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }
}

/// The hills, with any plants given. A picture only: see `LivingGarden`.
struct GardenView: View {
    var plants: [Plant] = []

    var body: some View {
        let sky = Sky()
        Canvas { context, size in
            let places = GardenScene.placements(plants: plants, width: size.width, height: size.height)
            context.draw(GardenScene.landscape(placements: places, hour: sky.hour, season: sky.season,
                                               width: size.width, height: size.height))
            for place in places {
                context.draw(place.plant.drawing(growth: 1), at: CGPoint(x: place.origin.x, y: place.origin.y), scale: place.size)
            }
        }
        .background(sky.gradient)
        .accessibilityHidden(true)
    }
}

/// Petals that drift down once when a session is finished.
struct PetalFall: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasFallen = false
    private let colors = [Palette.rose, Palette.butter, .white, Palette.terracotta]

    var body: some View {
        GeometryReader { proxy in
            ForEach(0..<18, id: \.self) { index in
                let start = Double(index * 61 % 100) / 100, drift = Double(index * 37 % 60) - 30
                Ellipse()
                    .fill(colors[index % colors.count])
                    .frame(width: 9, height: 15)
                    .rotationEffect(.degrees(hasFallen ? Double(index * 53 % 360) + 200 : Double(index * 53 % 360)))
                    .position(x: proxy.size.width * start + (hasFallen ? drift : 0),
                              y: hasFallen ? proxy.size.height + 30 : -30)
                    .animation(.easeIn(duration: 2.4 + Double(index % 5) * 0.4).delay(Double(index % 6) * 0.15), value: hasFallen)
            }
        }
        .clipped()
        .opacity(hasFallen ? 1 : 0)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { hasFallen = !reduceMotion && !Motion.isStill }
    }
}
