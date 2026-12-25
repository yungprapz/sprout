import Foundation

public enum Season: String, CaseIterable, Sendable {
    case spring, summer, autumn, winter

    public init(month: Int, isSouthern: Bool = false) {
        switch isSouthern ? (month + 5) % 12 + 1 : month {
        case 3...5: self = .spring
        case 6...8: self = .summer
        case 9...11: self = .autumn
        default: self = .winter
        }
    }
}

public enum DayPhase: String, CaseIterable, Sendable {
    case dawn, day, dusk, night

    public init(hour: Double) {
        switch hour {
        case 5..<8: self = .dawn
        case 8..<17: self = .day
        case 17..<21: self = .dusk
        default: self = .night
        }
    }
}

/// Hills, sky lights and recent plants. Coordinates run from 0 to `width` and 0
/// to `height`, in points. The sky's own colour is left to the client.
public enum GardenScene {
    public static let capacity = 12
    typealias P = Drawing.Point

    /// Where one plant stands and how large it is drawn.
    public struct Placement: Equatable, Sendable {
        /// Position in the list the caller passed in.
        public var index: Int
        public var plant: Plant
        public var origin: Drawing.Point
        public var size: Double
    }

    /// The latest `capacity` plants, back to front.
    /// - Parameter plants: oldest first.
    public static func placements(plants: [Plant], width: Double, height: Double) -> [Placement] {
        let shown = min(plants.count, capacity)
        // A young garden is drawn larger, so the first plant is not lost in it.
        let zoom = 1 + 0.6 * (1 - Double(shown) / Double(capacity))
        // On a tall screen the width limits how large plants can be.
        let base = min(height, width) * 0.3
        return (plants.count - shown..<plants.count).map { index in
            // Each plant keeps its place as new ones arrive.
            let spot = spots[index % capacity], plant = plants[index]
            return Placement(index: index, plant: plant, origin: P(spot.x * width, spot.y * height),
                             size: base * zoom * plant.stature * (0.5 + 0.62 * (spot.y - 0.6) / 0.35))
        }
        .sorted { $0.origin.y < $1.origin.y }
    }

    /// Everything that stands still behind the plants, with their shadows.
    public static func landscape(placements: [Placement] = [], hour: Double, season: Season,
                                 width: Double, height: Double) -> Drawing {
        var art = Drawing()
        let phase = DayPhase(hour: hour), radius = min(height, width * 1.1) * 0.1
        if phase == .night {
            for index in 0..<22 {
                let size = 0.9 + Double(index * 7 % 5) * 0.3
                art.ellipse(0xFFFBEA, P(width * fraction(index, 0.618), height * 0.4 * fraction(index, 0.7549)), size, size)
            }
            art.ellipse(0xFFF9E3, P(width * 0.84, height * 0.36), radius * 0.8, radius * 0.8)
            art.ellipse(0xEFE8D2, P(width * 0.84 - radius * 0.25, height * 0.36 + radius * 0.1), radius * 0.16, radius * 0.16)
            art.ellipse(0xEFE8D2, P(width * 0.84 + radius * 0.25, height * 0.36 - radius * 0.25), radius * 0.11, radius * 0.11)
        } else {
            // Rises on the left at 5 and sets on the right at 21.
            let passed = (hour - 5) / 16
            art.ellipse(phase == .day ? 0xF8E7A9 : 0xF7D79A,
                        P(width * (0.12 + 0.76 * passed), height * (0.46 - 0.2 * sin(.pi * passed))), radius, radius)
        }
        let colors = hills(season).map { color -> UInt32 in
            switch phase {
            case .night: return mix(color, 0x4F5C86, 0.3)
            case .dusk: return mix(color, 0xD98F6C, 0.1)
            case .dawn: return mix(color, 0xF3C9B4, 0.1)
            case .day: return color
            }
        }
        hill(&art, colors[0], from: 0.56, to: 0.5, crest: 0.36, width, height)
        hill(&art, colors[1], from: 0.57, to: 0.66, crest: 0.5, width, height)
        hill(&art, colors[2], from: 0.7, to: 0.64, crest: 0.6, width, height)
        hill(&art, colors[3], from: 0.8, to: 0.83, crest: 0.74, width, height)
        let shadow = mix(colors[3], 0x2F4538, 0.3)
        for place in placements { art.ellipse(shadow, place.origin, place.size * 0.26, place.size * 0.045) }
        return art
    }

    /// Weather and visitors, `time` seconds into a loop that never jumps.
    /// Visitors come as the garden fills, at fixed numbers of plants.
    public static func ambience(plantCount: Int, season: Season, phase: DayPhase, time: Double,
                                width: Double, height: Double) -> Drawing {
        var art = Drawing()
        let unit = min(height, width * 1.1)
        switch season {
        case .winter: drift(&art, 0xFFFFFF, count: 24, size: 2.2, stretch: 1, speed: 0.035, time, width, height)
        case .autumn: drift(&art, 0xC98249, count: 6, size: 4, stretch: 0.55, speed: 0.045, time, width, height)
        case .spring: drift(&art, 0xF2CDC5, count: 6, size: 3.6, stretch: 0.6, speed: 0.04, time, width, height)
        case .summer: break
        }
        if season == .winter {
            if plantCount >= 3 {
                // Hops now and then rather than bobbing without pause.
                let beat = time.truncatingRemainder(dividingBy: 5)
                let hop = beat < 0.5 ? sin(beat / 0.5 * .pi) : 0
                art.add(Visitor.robin, at: P(width * 0.4, height * 0.86 - hop * unit * 0.03), scale: unit * 0.085)
            }
        } else if phase != .night {
            let flap = 0.35 + 0.65 * abs(cos(time * 7))
            if plantCount >= 3 { art.add(Visitor.butterfly(0xE8A07A, wings: flap), at: flight(time, 0, width, height), scale: unit * 0.06, turn: 0.35) }
            if plantCount >= 6 { art.add(Visitor.bee, at: flight(time * 1.4, 2.1, width, height), scale: unit * 0.045) }
            if plantCount >= 10 { art.add(Visitor.butterfly(0xB9A5D6, wings: flap), at: flight(time * 0.8, 4.4, width, height), scale: unit * 0.05, turn: -0.3) }
        }
        return art
    }

    // MARK: Parts

    private static let spots: [Drawing.Point] = [
        .init(0.5, 0.9), .init(0.24, 0.8), .init(0.76, 0.82), .init(0.15, 0.92), .init(0.85, 0.93), .init(0.38, 0.72),
        .init(0.63, 0.72), .init(0.31, 0.95), .init(0.69, 0.96), .init(0.14, 0.71), .init(0.86, 0.72), .init(0.51, 0.77),
    ]

    private static func hills(_ season: Season) -> [UInt32] {
        switch season {
        case .spring: return [0xD0DBB4, 0xB5C99A, 0x9BB683, 0x83A36C]
        case .summer: return [0xC3CDB2, 0xA8B59A, 0x8FA37F, 0x7A926B]
        case .autumn: return [0xE0CFA6, 0xCDB585, 0xB3A06E, 0x96895A]
        case .winter: return [0xE9EEEC, 0xD3DFDC, 0xBCCFC9, 0xA3BBB3]
        }
    }

    private static func fraction(_ index: Int, _ step: Double) -> Double {
        (Double(index + 1) * step).truncatingRemainder(dividingBy: 1)
    }

    private static func flight(_ time: Double, _ offset: Double, _ width: Double, _ height: Double) -> Drawing.Point {
        P(width * (0.5 + 0.36 * sin(time * 0.21 + offset) + 0.05 * sin(time * 0.9 + offset)),
          height * (0.6 + 0.1 * sin(time * 0.33 + offset * 2) + 0.02 * sin(time * 1.7)))
    }

    private static func drift(_ art: inout Drawing, _ color: UInt32, count: Int, size: Double, stretch: Double, speed: Double,
                              _ time: Double, _ width: Double, _ height: Double) {
        for index in 0..<count {
            let pace = speed * (0.7 + 0.6 * fraction(index, 0.27))
            let fallen = (fraction(index, 0.618) + time * pace).truncatingRemainder(dividingBy: 1)
            let radius = size * (0.6 + 0.7 * fraction(index, 0.41))
            var flake = Drawing()
            flake.ellipse(color, P(0, 0), radius, radius * stretch)
            // Starts and ends outside the picture, so nothing pops in or out.
            art.add(flake, at: P(width * fraction(index, 0.7549) + 14 * sin(time * 0.6 + Double(index)), -10 + fallen * (height + 20)),
                    turn: stretch < 1 ? time * 0.8 + Double(index) : 0)
        }
    }

    static func mix(_ a: UInt32, _ b: UInt32, _ amount: Double) -> UInt32 {
        [16, 8, 0].reduce(0) { result, shift in
            let x = Double(a >> shift & 0xFF), y = Double(b >> shift & 0xFF)
            return result | UInt32(x + (y - x) * amount) << shift
        }
    }

    private static func hill(_ art: inout Drawing, _ color: UInt32, from: Double, to: Double, crest: Double,
                             _ width: Double, _ height: Double) {
        art.fill(color, [.move(.init(0, height)), .line(.init(0, from * height)),
                         .quad(.init(width, to * height), control: .init(width * (from < to ? 0.35 : 0.65), crest * height * 0.96)),
                         .line(.init(width, height)), .close])
    }
}

/// Small animals, about one unit across and centred on (0, 0).
enum Visitor {
    private typealias P = Drawing.Point

    static func butterfly(_ color: UInt32, wings: Double) -> Drawing {
        var art = Drawing()
        let shade = GardenScene.mix(color, 0x5A3B33, 0.25)
        for side in [-1.0, 1.0] {
            art.ellipse(shade, P(side * 0.2 * wings, 0.16), 0.17 * wings, 0.17)
            art.ellipse(color, P(side * 0.26 * wings, -0.12), 0.24 * wings, 0.24)
            art.ellipse(0xFFF6E4, P(side * 0.32 * wings, -0.16), 0.07 * wings, 0.07)
            art.stroke(0x4A3B34, 0.025, [.move(P(0, -0.2)), .quad(P(side * 0.13, -0.42), control: P(side * 0.02, -0.36))])
        }
        art.ellipse(0x4A3B34, P(0, 0), 0.045, 0.27)
        return art
    }

    static let bee: Drawing = {
        var art = Drawing()
        art.ellipse(0xF4F7F5, P(-0.04, -0.27), 0.13, 0.22)
        art.ellipse(0xFFFFFF, P(0.13, -0.25), 0.12, 0.2)
        art.ellipse(0xF0C04E, P(0, 0), 0.38, 0.25)
        for x in [-0.14, 0.06] { art.stroke(0x4A3B34, 0.09, [.move(P(x, -0.18)), .quad(P(x, 0.18), control: P(x + 0.06, 0))]) }
        art.ellipse(0x4A3B34, P(0.33, -0.02), 0.13, 0.14)
        return art
    }()

    /// Stands on (0, 0.5).
    static let robin: Drawing = {
        var art = Drawing()
        for x in [-0.05, 0.08] { art.stroke(0x7A5A45, 0.035, [.move(P(x, 0.28)), .line(P(x + 0.02, 0.5))]) }
        art.fill(0x7D6652, [.move(P(-0.25, 0.02)), .line(P(-0.62, 0.02)), .line(P(-0.58, 0.14)), .line(P(-0.2, 0.2)), .close])
        art.ellipse(0x8C735D, P(0, 0.05), 0.36, 0.3)
        art.ellipse(0xF3EBDD, P(0.08, 0.16), 0.24, 0.18)
        art.ellipse(0x8C735D, P(0.2, -0.2), 0.22, 0.21)
        art.ellipse(0xD9734E, P(0.22, -0.02), 0.2, 0.21)
        art.ellipse(0x7D6652, P(-0.1, 0.05), 0.2, 0.14)
        art.fill(0xE0A94A, [.move(P(0.4, -0.24)), .line(P(0.55, -0.18)), .line(P(0.4, -0.13)), .close])
        art.ellipse(0x2F2A27, P(0.27, -0.24), 0.035, 0.035)
        return art
    }()
}
