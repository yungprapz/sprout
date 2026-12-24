import SproutCore
import SwiftUI

enum Motion {
    /// UI tests turn endless motion off, because XCTest waits for screens to settle.
    static let isStill = ProcessInfo.processInfo.arguments.contains("-stillImages")
}

extension GraphicsContext {
    func draw(_ drawing: Drawing, at origin: CGPoint = .zero, scale: CGFloat = 1) {
        func map(_ p: Drawing.Point) -> CGPoint { CGPoint(x: origin.x + p.x * scale, y: origin.y + p.y * scale) }
        for shape in drawing.shapes {
            let path = Path { path in
                for segment in shape.segments {
                    switch segment {
                    case .move(let p): path.move(to: map(p))
                    case .line(let p): path.addLine(to: map(p))
                    case .quad(let p, let control): path.addQuadCurve(to: map(p), control: map(control))
                    case .close: path.closeSubpath()
                    }
                }
            }
            if let width = shape.strokeWidth {
                stroke(path, with: .color(Color(hex: shape.color)), style: StrokeStyle(lineWidth: width * scale, lineCap: .round))
            } else {
                fill(path, with: .color(Color(hex: shape.color)))
            }
        }
    }
}

/// One plant, standing on the bottom edge of its frame. Growth animates.
struct PlantView: View, Animatable {
    let plant: Plant
    var growth: Double

    var animatableData: Double {
        get { growth }
        set { growth = newValue }
    }

    var body: some View {
        Canvas { context, size in
            // Drawings reach about 0.5 either side and 1.12 up.
            let scale = min(size.height / 1.16, size.width / 1.06)
            context.draw(plant.drawing(growth: growth), at: CGPoint(x: size.width / 2, y: size.height - scale * 0.03), scale: scale)
        }
        .accessibilityHidden(true)
    }
}

/// A gentle lean from side to side, as if in a light breeze.
struct Breeze: ViewModifier {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var leansRight = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(leansRight ? 1.6 : -1.6), anchor: .bottom)
            .onAppear {
                guard !reduceMotion, !Motion.isStill else { return }
                withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: true)) { leansRight = true }
            }
    }
}

struct GardenView: View {
    var plants: [Plant] = []

    var body: some View {
        Canvas { context, size in
            context.draw(GardenScene.drawing(plants: plants, width: size.width, height: size.height))
        }
        .background(Sky.gradient)
        .accessibilityElement()
        .accessibilityLabel(plants.isEmpty ? "An empty garden, ready for its first plant" : "Your garden, with \(plants.count) plants")
    }
}

/// Follows the time of day. Every version is light enough for dark text.
enum Sky {
    static var top: Color {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<10: return Color(hex: 0xF7DDCB)
        case 10..<17: return Color(hex: 0xC9DED9)
        case 17..<21: return Color(hex: 0xEFC9B4)
        default: return Color(hex: 0xC5CBE0)
        }
    }

    static var gradient: LinearGradient {
        LinearGradient(colors: [top, Color(hex: 0xFAF0DA)], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.6))
    }

    static var greeting: String {
        switch Calendar.current.component(.hour, from: Date()) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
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
