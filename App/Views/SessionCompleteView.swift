import SproutCore
import SwiftUI

struct SessionCompleteView: View {
    @Environment(AppModel.self) private var model
    @State private var growth = 0.6
    let record: SessionRecord

    private var plant: Plant { Plant(duration: record.plannedDuration) }

    var body: some View {
        let stats = model.stats
        ScrollView {
            VStack(spacing: 0) {
                ZStack(alignment: .bottom) {
                    GardenView()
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
        .overlay { PetalFall() }
        .bottomBar {
            Button("Add to my garden") { model.acknowledgeCompletion() }.buttonStyle(PrimaryButton())
        }
        .sensoryFeedback(.success, trigger: growth)
        .onAppear { withAnimation(.spring(duration: 1.6, bounce: 0.25).delay(0.3)) { growth = 1 } }
    }

    private var summary: String {
        let time = Format.words(record.focusedDuration)
        return record.intention.map { "\(time) for \($0.lowercased())" } ?? "\(time) that belonged to you"
    }
}
