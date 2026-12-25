import SproutCore
import SwiftUI

struct SessionCompleteView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var growth = 0.6
    @State private var hasBloomed = false
    let record: SessionRecord

    private var plant: Plant { record.plant }

    var body: some View {
        let stats = model.stats
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    GardenView()
                    glow
                    PlantView(plant: plant, growth: growth)
                        .containerRelativeFrame(.vertical) { height, _ in height * 0.42 }
                        .padding(.bottom, 20)
                    VStack(spacing: 4) {
                        Text("You grew a \(plant.name)").font(.display).multilineTextAlignment(.center)
                        Text(summary).font(.title3.weight(.medium)).multilineTextAlignment(.center)
                    }
                    .foregroundStyle(Palette.forest)
                    .padding(20)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .opacity(hasBloomed ? 1 : 0)
                    .offset(y: hasBloomed || reduceMotion ? 0 : 14)
                }
                .containerRelativeFrame(.vertical) { height, _ in max(360, height * 0.72) }
                VStack(spacing: 16) {
                    ForEach(Milestone.newlyEarned(history: model.state.history), id: \.self) { milestone in
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Milestone reached").font(.heading).foregroundStyle(Palette.forest)
                            MilestoneRow(milestone: milestone, stats: stats)
                        }
                        .card()
                    }
                    WeekRow(days: DayMark.week(history: model.state.history, now: model.now.wall)).card()
                }
                .padding(20)
            }
            .background(Palette.cream)
        }
        .skyBackdrop()
        .overlay { if hasBloomed { PetalFall() } }
        .bottomBar {
            Button("Add to my garden") { model.acknowledgeCompletion() }.buttonStyle(PrimaryButton())
        }
        .sensoryFeedback(.impact(weight: .light), trigger: growth)
        .sensoryFeedback(.success, trigger: hasBloomed)
        .task {
            // A held breath, then the flower opens, then the words arrive.
            try? await Task.sleep(for: .seconds(0.6))
            withAnimation(.spring(duration: 1.8, bounce: 0.3)) { growth = 1 }
            try? await Task.sleep(for: .seconds(1.1))
            withAnimation(.easeOut(duration: 0.6)) { hasBloomed = true }
        }
    }

    /// Soft light behind the flower as it opens.
    private var glow: some View {
        RadialGradient(colors: [.white.opacity(0.85), .white.opacity(0)], center: .center, startRadius: 0, endRadius: 190)
            .frame(width: 380, height: 380)
            .scaleEffect(growth)
            .opacity(growth == 1 ? 1 : 0)
            .accessibilityHidden(true)
    }

    private var summary: String {
        let time = Format.words(record.focusedDuration)
        return record.intention.map { "\(time) for \($0.lowercased())" } ?? "\(time) that belonged to you"
    }
}
