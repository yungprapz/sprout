import SproutCore
import SwiftUI

struct OnboardingView: View {
    private enum Step: Int, CaseIterable { case welcome, permission, pair, essentials, test }

    @Environment(AppModel.self) private var model
    @State private var step = Step.welcome
    @State private var tagTested = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                ProgressView(value: Double(step.rawValue + 1), total: Double(Step.allCases.count))
                    .accessibilityLabel("Setup progress")
                stepContent
            }
            .padding(24)
        }
    }

    @ViewBuilder private var stepContent: some View {
        switch step {
        case .welcome:
            heading("Welcome to Sprout", "Tap your sticker, choose a length of time, and Sprout sets distracting apps aside until it is over.")
            Button("Get started") { step = .permission }.buttonStyle(PrimaryButton())
        case .permission:
            heading("Allow Screen Time access", "iOS uses Screen Time to block apps. Sprout never sees which apps you choose or how you use them.")
            Button("Continue") {
                Task { if await model.allowScreenTime() { step = .pair } }
            }
            .buttonStyle(PrimaryButton())
        case .pair:
            heading("Pair your sticker", "Hold the sticker against the top of your iPhone.")
            if model.state.tags.isEmpty {
                Button("Scan sticker") { Task { await model.pairTag() } }
                    .buttonStyle(PrimaryButton())
                    .disabled(model.isScanning)
            } else {
                Label("Sticker paired", systemImage: "checkmark.circle.fill").font(.title3)
                Button("Continue") { step = .essentials }.buttonStyle(PrimaryButton())
            }
        case .essentials:
            heading("Choose your essentials", "These apps always stay open. Start with Phone and Messages, then add maps, banking, health and sign-in code apps. Include Sprout if you see it.")
            SelectionButton(mode: .essentialsOnly)
            Button("Continue") { step = .test }
                .buttonStyle(PrimaryButton())
                .disabled((model.state.preferences.essentials?.itemCount ?? 0) == 0)
        case .test:
            heading("Try it out", "Check that your sticker and blocking both work.")
            Button(tagTested ? "Sticker works" : "Test sticker", systemImage: tagTested ? "checkmark" : "wave.3.right") {
                Task { tagTested = await model.testTag() }
            }
            .buttonStyle(SecondaryButton())
            .disabled(model.isScanning)
            VStack(alignment: .leading, spacing: 12) {
                Button("Test blocking", systemImage: "leaf") { Task { await model.testBlocking() } }
                    .buttonStyle(SecondaryButton())
                Text("Then leave Sprout and open an app that is not on your list. Blocking stops when you come back here.")
                    .font(.callout)
            }
            Button("Finish setup") { model.finishOnboarding() }
                .buttonStyle(PrimaryButton())
                .disabled(!tagTested)
        }
    }

    private func heading(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: "leaf.fill").font(.system(size: 44)).foregroundStyle(Palette.sage).accessibilityHidden(true)
            Text(title).font(.largeTitle.bold()).foregroundStyle(Palette.forest).accessibilityAddTraits(.isHeader)
            Text(text).font(.title3)
        }
    }
}
