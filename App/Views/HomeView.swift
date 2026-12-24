import SproutCore
import SwiftUI

struct HomeView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        let stats = model.stats
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(alignment: .leading, spacing: 8) {
                        Label(stats.currentStreak == 1 ? "1 day streak" : "\(stats.currentStreak) day streak",
                              systemImage: "leaf.fill")
                            .font(.title.bold())
                            .foregroundStyle(Palette.forest)
                        Text("Finish a session of 30 minutes or more to grow your streak.")
                    }
                    .card()

                    Button { Task { await model.tapSticker() } } label: {
                        Label("Tap your sticker", systemImage: "wave.3.right")
                    }
                    .buttonStyle(PrimaryButton())
                    .disabled(model.isScanning)

                    VStack(spacing: 14) {
                        row("Focused today", Format.words(stats.focusedToday))
                        row("Longest streak", "\(stats.longestStreak) days")
                        row("Days without leaving early", "\(stats.daysWithoutEarlyExit)")
                        row("Sessions completed", "\(stats.completedSessions)")
                        row("Total focus time", Format.words(stats.totalFocused))
                        if let rate = stats.completionRate {
                            row("Completion rate", rate.formatted(.percent.precision(.fractionLength(0))))
                        }
                        if stats.emergencyExits > 0 { row("Emergency releases", "\(stats.emergencyExits)") }
                    }
                    .card()

                    Text("Focus time counts sessions you finished. It does not measure how much you used your phone.")
                        .font(.footnote)
                }
                .padding(24)
            }
            .background(Palette.cream)
            .navigationTitle("Sprout")
            .toolbar {
                NavigationLink { SettingsView() } label: { Label("Settings", systemImage: "gearshape") }
            }
            .sheet(isPresented: Binding(get: { model.startPermit != nil }, set: { if !$0 { model.startPermit = nil } })) {
                DurationView()
            }
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        LabeledContent(title) { Text(value).bold().foregroundStyle(Palette.forest) }
    }
}

struct DurationView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 30
    @State private var isCustom = false
    @State private var isStarting = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                        ForEach(SproutRules.presetMinutes, id: \.self) { preset in
                            option(Format.words(TimeInterval(preset * 60)), selected: !isCustom && minutes == preset) {
                                isCustom = false
                                minutes = preset
                            }
                        }
                    }
                    option("Custom", selected: isCustom) { isCustom = true }
                    if isCustom {
                        Stepper(Format.words(TimeInterval(minutes * 60)), value: $minutes, in: 15...720, step: 15)
                            .font(.title3).card()
                    }
                    Label(model.state.preferences.mode.title, systemImage: "leaf").font(.headline)
                    Button("Start \(Format.words(TimeInterval(minutes * 60)))") {
                        isStarting = true
                        Task {
                            await model.start(minutes: minutes)
                            isStarting = false
                        }
                    }
                    .buttonStyle(PrimaryButton())
                    .disabled(isStarting)
                    .accessibilityIdentifier("startSession")
                    Text(model.state.preferences.commitment.startNote).font(.callout).multilineTextAlignment(.center)
                }
                .padding(24)
            }
            .background(Palette.cream)
            .navigationTitle("How long?")
            .toolbar { Button("Not now") { dismiss() } }
        }
    }

    private func option(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.title3.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 72)
                .background(selected ? Palette.forest : .white, in: .rect(cornerRadius: 20))
                .foregroundStyle(selected ? Palette.cream : Palette.forest)
        }
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

extension RestrictionMode {
    var title: String {
        switch self {
        case .essentialsOnly: return "Essentials Only"
        case .noEntertainment: return "No Entertainment"
        case .custom: return "Custom"
        }
    }

    var explanation: String {
        switch self {
        case .essentialsOnly: return "Blocks everything except the apps you choose."
        case .noEntertainment: return "Blocks the categories you choose, such as Games, Social and Entertainment. iOS does not let Sprout pick them for you."
        case .custom: return "Blocks only the apps and websites you choose."
        }
    }
}

extension CommitmentLevel {
    var title: String {
        switch self {
        case .standard: return "Standard"
        case .committed: return "Committed"
        case .accountability: return "Accountability"
        }
    }

    var startNote: String {
        switch self {
        case .standard: return "Leaving early takes a tap of your sticker."
        case .committed: return "Leaving early takes a tap of your sticker, a written reason and a 5 minute wait."
        case .accountability: return "Leaving early also lets your partner know."
        }
    }
}
