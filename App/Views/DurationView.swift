import SproutCore
import SwiftUI

struct DurationView: View {
    private static let intentions = ["Family", "Rest", "Reading", "Work", "Outdoors", "Sleep"]

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var minutes = 30
    @State private var isCustom = false
    @State private var isStarting = false
    @State private var intention: String?

    private var duration: TimeInterval { TimeInterval(minutes * 60) }
    private var plant: Plant { Plant(duration: duration) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                ZStack(alignment: .topLeading) {
                    GardenView()
                    PlantView(plant: plant, growth: 1)
                        .id(plant)
                        .transition(.scale(scale: 0.6, anchor: .bottom).combined(with: .opacity))
                        .frame(height: 170)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                        .padding(.leading, 170)
                        .padding(.bottom, 10)
                    VStack(alignment: .leading, spacing: 4) {
                        Button("Not now") { dismiss() }.buttonStyle(QuietButton()).padding(.leading, -12)
                        Text("Grow a \(plant.name)").font(.display).foregroundStyle(Palette.forest)
                            .frame(maxWidth: 210, alignment: .leading)
                        Text(Format.words(duration)).font(.title3.weight(.medium)).foregroundStyle(Palette.forest)
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 10)
                }
                .frame(height: 230)
                .animation(.spring(duration: 0.45), value: plant)

                VStack(alignment: .leading, spacing: 18) {
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(SproutRules.presetMinutes, id: \.self) { preset in
                            chip(Format.short(TimeInterval(preset * 60)), spoken: Format.words(TimeInterval(preset * 60)),
                                 selected: !isCustom && minutes == preset) {
                                isCustom = false
                                minutes = preset
                            }
                        }
                    }
                    if isCustom {
                        Stepper(Format.words(duration), value: $minutes, in: 15...720, step: 15).font(.title3).card()
                    } else {
                        Button("Choose another length") { isCustom = true }.buttonStyle(QuietButton()).padding(.leading, -12)
                    }
                    Text("What is this time for?").font(.heading).foregroundStyle(Palette.forest)
                    LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 3), spacing: 10) {
                        ForEach(Self.intentions, id: \.self) { name in
                            chip(name, spoken: name, selected: intention == name) { intention = intention == name ? nil : name }
                        }
                    }
                    Text("\(model.state.preferences.mode.title). \(model.state.preferences.commitment.startNote)").font(.callout)
                }
                .padding(.horizontal, 20)
                .padding(.bottom, 20)
            }
        }
        .background(Palette.cream)
        .bottomBar {
            Button("Plant it") {
                isStarting = true
                Task {
                    await model.start(minutes: minutes, intention: intention)
                    isStarting = false
                }
            }
            .buttonStyle(PrimaryButton())
            .disabled(isStarting)
            .accessibilityIdentifier("startSession")
            Text("In bloom at \(model.now.wall.addingTimeInterval(duration).formatted(date: .omitted, time: .shortened))")
                .font(.callout.weight(.medium))
        }
        .sensoryFeedback(.selection, trigger: minutes)
        .foregroundStyle(Palette.charcoal)
        .fontDesign(.rounded)
    }

    private func chip(_ title: String, spoken: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.body.weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(selected ? Palette.forest : .white, in: .rect(cornerRadius: 18))
                .foregroundStyle(selected ? Palette.cream : Palette.forest)
        }
        .accessibilityLabel(spoken)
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
        case .standard: return "Unlocking early takes a tap of your sticker."
        case .committed: return "Unlocking early takes a tap of your sticker, a written reason and a 5 minute wait."
        case .accountability: return "Leaving early also lets your partner know."
        }
    }
}
