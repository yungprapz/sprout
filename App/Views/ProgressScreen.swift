import SproutCore
import SwiftUI

struct ProgressScreen: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let stats = model.stats, garden = model.state.garden
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack(alignment: .firstTextBaseline, spacing: 28) {
                    figure(Format.short(stats.totalFocused), "focused in all")
                    figure(Format.days(stats.longestStreak), "longest streak")
                }
                .padding(.horizontal, 4)

                Text("Plants you have grown").font(.heading).foregroundStyle(Palette.forest)
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: 3), spacing: 12) {
                    ForEach(Plant.allCases, id: \.self) { plant in
                        let count = garden.filter { $0 == plant }.count
                        VStack(spacing: 6) {
                            PlantView(plant: plant, growth: count > 0 ? 1 : 0.12).frame(height: 84)
                            Text(plant.name.capitalized).font(.subheadline.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.7)
                            Text(count > 0 ? "\(count) grown" : plant.durationHint).font(.footnote)
                        }
                        .padding(.vertical, 14)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .background(count > 0 ? Palette.sage.opacity(0.6) : Palette.sage.opacity(0.18), in: .rect(cornerRadius: 24))
                        .accessibilityElement(children: .combine)
                    }
                }

                Text("Milestones").font(.heading).foregroundStyle(Palette.forest)
                VStack(alignment: .leading, spacing: 18) {
                    ForEach(Milestone.allCases, id: \.self) { MilestoneRow(milestone: $0, stats: stats) }
                }
                .card()

                Text("The details").font(.heading).foregroundStyle(Palette.forest)
                VStack(spacing: 14) {
                    row("Focused today", Format.words(stats.focusedToday))
                    row("Sessions completed", "\(stats.completedSessions)")
                    row("Days without leaving early", "\(stats.daysWithoutEarlyExit)")
                    row("Early exits", "\(stats.earlyExits)")
                    if let rate = stats.completionRate {
                        row("Completion rate", rate.formatted(.percent.precision(.fractionLength(0))))
                    }
                    if stats.emergencyExits > 0 { row("Emergency releases", "\(stats.emergencyExits)") }
                }
                .card()
                Text("Focus time counts sessions you finished. It does not measure how much you used your phone.").font(.footnote)
            }
            .padding(20)
        }
        .background(Palette.cream)
        .navigationTitle("Progress")
    }

    private func figure(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.display).foregroundStyle(Palette.forest)
            Text(label)
        }
        .accessibilityElement(children: .combine)
    }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(value).bold().foregroundStyle(Palette.forest) }
    }
}

extension Plant {
    var durationHint: String {
        switch self {
        case .clover: return "15 minutes"
        case .daisy: return "30 minutes"
        case .tulip: return "1 hour"
        case .lavender: return "2 hours"
        case .sunflower: return "3 hours"
        case .blossom: return "4 hours"
        }
    }
}
