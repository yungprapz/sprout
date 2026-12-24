import SproutCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let stats = model.stats
        NavigationStack {
            ScrollView {
                VStack(spacing: 0) {
                    GardenView(plants: model.state.garden)
                        .containerRelativeFrame(.vertical) { height, _ in max(330, height * 0.6) }
                        .overlay(alignment: .top) { header(stats) }
                    VStack(spacing: 16) {
                        week(stats)
                        if let next = Milestone.next(stats) { MilestoneRow(milestone: next, stats: stats).card() }
                    }
                    .padding(20)
                }
                .background(Palette.cream)
            }
            .skyBackdrop()
            .bottomBar {
                Button { Task { await model.tapSticker() } } label: {
                    Label("Tap your sticker", systemImage: "wave.3.right")
                }
                .buttonStyle(PrimaryButton())
                .disabled(model.isScanning)
            }
            .toolbar(.hidden, for: .navigationBar)
            .sheet(isPresented: Binding(get: { model.startPermit != nil }, set: { if !$0 { model.startPermit = nil } })) {
                DurationView()
            }
        }
    }

    private func header(_ stats: FocusStats) -> some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text(Sky.greeting).font(.display).foregroundStyle(Palette.forest)
                Text(encouragement(stats)).font(.body.weight(.medium)).foregroundStyle(Palette.forest)
            }
            Spacer(minLength: 12)
            NavigationLink { ProgressScreen() } label: { icon("chart.bar.fill") }.accessibilityLabel("Progress")
            NavigationLink { SettingsView() } label: { icon("gearshape.fill") }.accessibilityLabel("Settings")
        }
        .padding(20)
    }

    private func icon(_ name: String) -> some View {
        Image(systemName: name)
            .foregroundStyle(Palette.forest)
            .frame(width: 46, height: 46)
            .background(.white.opacity(0.75), in: .circle)
    }

    /// Says when today is done, so there is no pull to keep going.
    private func encouragement(_ stats: FocusStats) -> String {
        let today = DayMark.week(history: model.state.history, now: model.now.wall).last
        if today?.qualifies == true { return "Today is taken care of. Enjoy it." }
        if stats.completedSessions == 0 { return "Your first plant is one session away." }
        if stats.currentStreak > 0 { return "30 minutes today keeps your streak growing." }
        return "30 minutes today starts a fresh streak."
    }

    private func week(_ stats: FocusStats) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(stats.currentStreak > 0 ? "\(stats.currentStreak) day streak" : "Your week").font(.heading).foregroundStyle(Palette.forest)
            WeekRow(days: DayMark.week(history: model.state.history, now: model.now.wall))
        }
        .card()
    }
}

struct WeekRow: View {
    let days: [DayMark]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(days) { day in
                VStack(spacing: 8) {
                    ZStack {
                        Circle().fill(day.qualifies ? Palette.forest : Palette.sage.opacity(0.25))
                        if day.isToday, !day.qualifies {
                            Circle().strokeBorder(Palette.terracotta, style: StrokeStyle(lineWidth: 2.5, dash: [4, 4]))
                        }
                        if day.qualifies { Image(systemName: "leaf.fill").foregroundStyle(Palette.butter) }
                    }
                    .frame(width: 36, height: 36)
                    Text(day.isToday ? "Today" : day.id.formatted(.dateTime.weekday(.abbreviated)))
                        .font(.caption.weight(day.isToday ? .bold : .medium))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                }
                .frame(maxWidth: .infinity)
                .accessibilityElement()
                .accessibilityLabel("\(day.id.formatted(.dateTime.weekday(.wide))), \(day.qualifies ? "done" : "not done")")
            }
        }
    }
}

struct MilestoneRow: View {
    let milestone: Milestone
    let stats: FocusStats

    var body: some View {
        let earned = milestone.isEarned(stats), goal = milestone.goal
        HStack(spacing: 16) {
            ZStack {
                Circle().stroke(Palette.sage.opacity(0.3), lineWidth: 6)
                Circle().trim(from: 0, to: milestone.fraction(stats))
                    .stroke(Palette.terracotta, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: earned ? "checkmark" : "leaf.fill")
                    .fontWeight(.bold)
                    .foregroundStyle(earned ? Palette.terracotta : Palette.sage)
            }
            .frame(width: 52, height: 52)
            VStack(alignment: .leading, spacing: 2) {
                Text(milestone.title).font(.headline).foregroundStyle(Palette.forest)
                Text(earned ? "Earned with \(Format.count(goal.count, goal.unit))"
                     : "\(milestone.current(stats)) of \(Format.count(goal.count, goal.unit))")
                    .font(.subheadline)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}
