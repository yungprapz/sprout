import SproutCore
import SwiftUI

/// The person's own garden. It follows the season and time of day, moves
/// gently, and each plant can be tapped to recall the session that grew it.
struct LivingGarden: View {
    let sessions: [SessionRecord]
    @Binding var newPlantID: UUID?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var selected: UUID?

    var body: some View {
        let sky = Sky(), plants = sessions.map(\.plant)
        GeometryReader { proxy in
            let width = proxy.size.width, height = proxy.size.height
            let places = GardenScene.placements(plants: plants, width: width, height: height)
            ZStack(alignment: .topLeading) {
                Canvas { context, _ in
                    context.draw(GardenScene.landscape(placements: places, hour: sky.hour, season: sky.season,
                                                       width: width, height: height))
                }
                .contentShape(.rect)
                .onTapGesture { select(nil) }
                .accessibilityElement()
                .accessibilityLabel(plants.isEmpty ? "An empty garden, ready for its first plant" : "Your garden, with \(plants.count) plants")
                ForEach(places, id: \.index) { place in
                    plant(place, session: sessions[place.index])
                }
                ambience(sky, count: plants.count, width: width, height: height)
                if let place = places.first(where: { sessions[$0.index].id == selected }) {
                    // Just above the plant, but always inside the garden.
                    PlantNote(session: sessions[place.index])
                        .frame(width: min(270, width - 40))
                        .position(x: min(max(place.origin.x, 155), width - 155),
                                  y: max(height * 0.3, place.origin.y - place.size * 1.16 - 56))
                        .onTapGesture { select(nil) }
                        .transition(.scale(scale: 0.8, anchor: .bottom).combined(with: .opacity))
                }
            }
        }
        .background(sky.gradient)
        .clipped()
    }

    private func plant(_ place: GardenScene.Placement, session: SessionRecord) -> some View {
        // The same proportions PlantView uses to stand a plant on its frame.
        let frame = CGSize(width: max(44, place.size * 1.06), height: max(44, place.size * 1.16))
        return Button { select(selected == session.id ? nil : session.id) } label: {
            PlantView(plant: place.plant, growth: 1).modifier(Breeze(delay: Double(place.index % 5) * 0.5)).contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(width: frame.width, height: frame.height)
        .accessibilityLabel("\(place.plant.name.capitalized), \(session.memory), \(session.day)")
        .scaleEffect(selected == session.id && !reduceMotion ? 1.08 : 1, anchor: .bottom)
        .modifier(Settling(isNew: newPlantID == session.id) { newPlantID = nil })
        .position(x: place.origin.x, y: place.origin.y - frame.height / 2 + place.size * 0.03)
    }

    private func select(_ id: UUID?) {
        withAnimation(.spring(duration: 0.35, bounce: 0.3)) { selected = id }
    }

    private func ambience(_ sky: Sky, count: Int, width: Double, height: Double) -> some View {
        let isPaused = reduceMotion || Motion.isStill || ProcessInfo.processInfo.isLowPowerModeEnabled
        return TimelineView(.animation(minimumInterval: 1 / 24, paused: isPaused)) { timeline in
            Canvas { context, _ in
                let time = isPaused ? 3 : timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 86_400)
                context.draw(GardenScene.ambience(plantCount: count, season: sky.season, phase: sky.phase, time: time,
                                                  width: width, height: height))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// What a plant remembers.
private struct PlantNote: View {
    let session: SessionRecord

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(session.plant.name.capitalized).font(.heading).foregroundStyle(Palette.forest)
            Text(session.memory).font(.body.weight(.medium))
            Text(session.day).font(.subheadline)
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .foregroundStyle(Palette.charcoal)
        .background(Palette.cream, in: .rect(cornerRadius: 24))
        .shadow(color: Palette.forest.opacity(0.25), radius: 12, y: 4)
    }
}

extension SessionRecord {
    /// "30 minutes for family"
    var memory: String {
        let time = Format.words(focusedDuration)
        return intention.map { "\(time) for \($0.lowercased())" } ?? time
    }

    var day: String { endedAt.formatted(.dateTime.weekday(.wide).day().month(.wide)) }
}

/// Lowers a newly grown plant into its place.
private struct Settling: ViewModifier {
    let isNew: Bool
    let onLanded: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isWaiting: Bool
    @State private var hasLanded = false

    init(isNew: Bool, onLanded: @escaping () -> Void) {
        self.isNew = isNew
        self.onLanded = onLanded
        _isWaiting = State(initialValue: isNew)
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(isWaiting && !reduceMotion ? 1.7 : 1, anchor: .bottom)
            .offset(y: isWaiting && !reduceMotion ? -90 : 0)
            .opacity(isWaiting ? 0 : 1)
            .sensoryFeedback(.impact(weight: .medium), trigger: hasLanded)
            .task {
                guard isNew else { return }
                try? await Task.sleep(for: .seconds(0.3))
                withAnimation(.spring(duration: 0.9, bounce: 0.35)) { isWaiting = false }
                try? await Task.sleep(for: .seconds(0.5))
                hasLanded = true
                onLanded()
            }
    }
}
