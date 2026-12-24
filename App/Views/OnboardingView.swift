import SproutCore
import SwiftUI

/// Setup grows a plant, so progress is visible from the first tap.
struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, permission, pair, essentials, test }

    @Environment(AppModel.self) private var model
    @State private var step = Step.welcome
    @State private var tagTested = false

    private var growth: Double { [0.2, 0.4, 0.6, 0.78, tagTested ? 1 : 0.9][step.rawValue] }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                ZStack(alignment: .bottom) {
                    GardenView(plants: step == .welcome ? [.daisy, .sunflower, .lavender, .clover, .tulip, .tulip, .blossom] : [])
                    if step != .welcome {
                        PlantView(plant: .sunflower, growth: growth)
                            .modifier(Breeze())
                            .containerRelativeFrame(.vertical) { height, _ in min(260, height * 0.34) }
                            .padding(.bottom, 18)
                    }
                }
                .containerRelativeFrame(.vertical) { height, _ in min(340, height * 0.44) }
                .animation(.spring(duration: 1.1), value: growth)
                VStack(alignment: .leading, spacing: 18) { copy }
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .background(Palette.cream)
        }
        .skyBackdrop()
        .bottomBar { action }
    }

    @ViewBuilder private var copy: some View {
        switch step {
        case .welcome:
            heading("Put your phone down. Grow something.",
                    "Tap your sticker and your apps rest while a plant grows. Every one you finish stays in your garden.")
        case .permission:
            heading("Let Sprout quiet your apps", "iOS uses Screen Time to do this. Sprout never sees which apps you choose or how you use them.")
        case .pair:
            heading(model.state.tags.isEmpty ? "Pair your sticker" : "Sticker paired",
                    model.state.tags.isEmpty ? "Hold it against the top of your iPhone." : "Keep it somewhere you like to be without your phone, such as the kitchen or by your bed.")
        case .essentials:
            heading("What should always work?", "Start with Phone and Messages. Then add maps, banking, health and sign-in code apps. Include Sprout if you see it.")
            SelectionButton(mode: .essentialsOnly)
        case .test:
            heading("One quick check", "Make sure your sticker and blocking both work.")
            Button(tagTested ? "Sticker works" : "Test sticker", systemImage: tagTested ? "checkmark" : "wave.3.right") {
                Task { tagTested = await model.testTag() }
            }
            .buttonStyle(SecondaryButton())
            .disabled(model.isScanning)
            Button("Test blocking", systemImage: "leaf") { Task { await model.testBlocking() } }
                .buttonStyle(SecondaryButton())
            Text("After Test blocking, leave Sprout and open an app that is not on your list. Blocking stops when you come back.")
                .font(.callout)
        }
    }

    @ViewBuilder private var action: some View {
        switch step {
        case .welcome:
            Button("Get started") { step = .permission }.buttonStyle(PrimaryButton())
        case .permission:
            Button("Continue") { Task { if await model.allowScreenTime() { step = .pair } } }.buttonStyle(PrimaryButton())
        case .pair:
            if model.state.tags.isEmpty {
                Button("Scan sticker") { Task { await model.pairTag() } }
                    .buttonStyle(PrimaryButton())
                    .disabled(model.isScanning)
            } else {
                Button("Continue") { step = .essentials }.buttonStyle(PrimaryButton())
            }
        case .essentials:
            Button("Continue") { step = .test }
                .buttonStyle(PrimaryButton())
                .disabled((model.state.preferences.essentials?.itemCount ?? 0) == 0)
        case .test:
            Button("Finish setup") { model.finishOnboarding() }
                .buttonStyle(PrimaryButton())
                .disabled(!tagTested)
        }
    }

    @ViewBuilder private func heading(_ title: String, _ text: String) -> some View {
        Text(title).font(.display).foregroundStyle(Palette.forest).accessibilityAddTraits(.isHeader)
        Text(text).font(.title3)
    }
}
