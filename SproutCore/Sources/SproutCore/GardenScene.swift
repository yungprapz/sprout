import Foundation

/// Hills with recent plants standing on them. Coordinates run from 0 to `width`
/// and 0 to `height`, in points. The sky is left to the client, so it can
/// follow the time of day.
public enum GardenScene {
    public static let capacity = 12

    /// - Parameter plants: oldest first. Only the latest `capacity` are drawn.
    public static func drawing(plants: [Plant], width: Double, height: Double) -> Drawing {
        typealias P = Drawing.Point
        var art = Drawing()
        art.ellipse(0xF6E6B8, P(width * 0.72, height * 0.41), height * 0.1, height * 0.1)
        hill(&art, 0xC3CDB2, from: 0.56, to: 0.5, crest: 0.36, width, height)
        hill(&art, 0xA8B59A, from: 0.57, to: 0.66, crest: 0.5, width, height)
        hill(&art, 0x8FA37F, from: 0.7, to: 0.64, crest: 0.6, width, height)
        hill(&art, 0x7A926B, from: 0.8, to: 0.83, crest: 0.74, width, height)

        let shown = Array(plants.suffix(capacity))
        // A young garden is drawn larger, so the first plant is not lost in it.
        let zoom = 1 + 0.6 * (1 - Double(shown.count) / Double(capacity))
        // Each plant keeps its place as new ones arrive.
        let firstIndex = plants.count - shown.count
        let placed = shown.enumerated().map { offset, plant in (plant, spots[(firstIndex + offset) % capacity]) }
        for (plant, spot) in placed.sorted(by: { $0.1.y < $1.1.y }) {
            let origin = P(spot.x * width, spot.y * height)
            let size = height * 0.3 * zoom * plant.stature * (0.5 + 0.62 * (spot.y - 0.6) / 0.35)
            art.ellipse(0x5F7855, origin, size * 0.26, size * 0.045)
            art.add(plant.drawing(growth: 1), at: origin, scale: size)
        }
        return art
    }

    private static let spots: [Drawing.Point] = [
        .init(0.5, 0.9), .init(0.24, 0.8), .init(0.76, 0.82), .init(0.1, 0.92), .init(0.9, 0.93), .init(0.38, 0.72),
        .init(0.63, 0.72), .init(0.31, 0.95), .init(0.69, 0.96), .init(0.12, 0.71), .init(0.88, 0.72), .init(0.51, 0.77),
    ]

    private static func hill(_ art: inout Drawing, _ color: UInt32, from: Double, to: Double, crest: Double,
                             _ width: Double, _ height: Double) {
        art.fill(color, [.move(.init(0, height)), .line(.init(0, from * height)),
                         .quad(.init(width, to * height), control: .init(width * (from < to ? 0.35 : 0.65), crest * height * 0.96)),
                         .line(.init(width, height)), .close])
    }
}
