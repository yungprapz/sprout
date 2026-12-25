import SproutCore
import SwiftUI

// Colours and drawing used by the app and by the Lock Screen countdown.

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
