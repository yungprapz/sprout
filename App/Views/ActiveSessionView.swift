import SproutCore
import SwiftUI

struct ActiveSessionView: View {
    @Environment(AppModel.self) private var model
    @State private var showsExit = false
    @State private var showsEmergency = false
    @State private var showsShieldPreview = false

    var body: some View {
        ScrollView {
            if let session = model.state.activeSession {
                VStack(spacing: 0) {
                    scene(session)
                    VStack(spacing: 8) {
                        if let problem = model.enforcementProblem {
                            Label(problem, systemImage: "exclamationmark.triangle").card()
                        }
                        Text("You can put your phone down now.").font(.title3.weight(.semibold)).foregroundStyle(Palette.forest)
                            .padding(.vertical, 8)
                        if session.commitment.requiresReason {
                            HStack {
                                Button("Leave early") {
                                    model.requestExit()
                                    showsExit = true
                                }
                                Spacer()
                                Button("Emergency release") { showsEmergency = true }
                            }
                            .buttonStyle(QuietButton())
                        } else {
                            Button { Task { await model.unlockWithSticker() } } label: {
                                Label("Unlock with sticker", systemImage: "wave.3.right")
                            }
                            .buttonStyle(SecondaryButton())
                            .disabled(model.isScanning)
                            Button("Emergency release") { showsEmergency = true }.buttonStyle(QuietButton())
                        }
                        if model.services.mode == .simulated { simulationControls }
                    }
                    .padding(20)
                }
                .background(Palette.cream)
            }
        }
        .skyBackdrop()
        .task {
            while !Task.isCancelled {
                model.tick()
                try? await Task.sleep(for: .seconds(1))
            }
        }
        .sheet(isPresented: $showsExit) { EarlyExitView() }
        .sheet(isPresented: $showsEmergency) { EmergencyView() }
        .sheet(isPresented: $showsShieldPreview) { BlockedPreview() }
    }

    private func scene(_ session: FocusSession) -> some View {
        let remaining = session.remaining(at: model.now)
        return ZStack(alignment: .bottom) {
            GardenView()
            PlantView(plant: session.plant, growth: session.growth(at: model.now))
                .animation(.easeInOut(duration: 1), value: session.growth(at: model.now))
                .modifier(Breeze())
                .containerRelativeFrame(.vertical) { height, _ in height * 0.44 }
                .padding(.bottom, 24)
            VStack(spacing: 2) {
                Text(session.title)
                    .font(.title3.weight(.semibold))
                    .accessibilityIdentifier("sessionTitle")
                Text(Format.countdown(remaining))
                    .font(.system(size: 68, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                    .accessibilityLabel("\(Format.words(remaining)) remaining")
                    .accessibilityIdentifier("countdown")
                Text("In bloom at \(session.expectedEnd(at: model.now).formatted(date: .omitted, time: .shortened))")
                    .font(.body.weight(.medium))
            }
            .foregroundStyle(Palette.forest)
            .padding(20)
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .containerRelativeFrame(.vertical) { height, _ in max(420, height * 0.78) }
    }

    private var simulationControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Simulation controls").font(.headline)
            Text("Lock Screen countdown \(SessionCountdown.status)").font(.footnote).accessibilityIdentifier("countdownStatus")
            Button("Skip ahead 5 minutes") {
                SimulatedClock.advance(5 * 60)
                model.refresh()
            }
            Button("Tap sticker") { Task { await model.tapSticker() } }.disabled(model.isScanning)
            Button("Preview blocked app") { showsShieldPreview = true }
        }
        .buttonStyle(SecondaryButton())
        .card()
    }
}

extension FocusSession {
    var title: String { intention.map { "Time for \($0.lowercased())" } ?? "Your \(plant.name) is growing" }

    var plant: Plant { Plant(duration: duration) }

    /// Starts as a visible seedling and holds back full bloom for the end.
    func growth(at now: Moment) -> Double { 0.12 + 0.8 * elapsed(at: now) / duration }
}

struct EarlyExitView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""
    @FocusState private var isWriting: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Button("Close") { dismiss() }.buttonStyle(QuietButton()).padding(.leading, -12)
                if let session = model.state.activeSession {
                    HStack(alignment: .bottom, spacing: 16) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(session.intention.map { "You set this time aside for \($0.lowercased())." }
                                 ?? "Your \(session.plant.name) is still growing.")
                                .font(.heading)
                            Text("\(Format.countdown(session.remaining(at: model.now))) to go").font(.title3.weight(.medium))
                        }
                        .foregroundStyle(Palette.forest)
                        Spacer(minLength: 0)
                        PlantView(plant: session.plant, growth: session.growth(at: model.now)).frame(width: 110, height: 120)
                    }
                    stage(session)
                }
            }
            .padding(24)
        }
        .background(Palette.cream)
        .bottomBar {
            // Out of the way of the keyboard, where it would cover Continue.
            if !isWriting {
                Button("Keep growing") {
                    model.cancelExit()
                    dismiss()
                }
                .buttonStyle(PrimaryButton())
            }
        }
        .foregroundStyle(Palette.charcoal)
        .fontDesign(.rounded)
        // The session may finish, or the request may lapse, while this is open.
        .onChange(of: model.state.activeSession?.exitRequest == nil) { _, gone in if gone { dismiss() } }
    }

    @ViewBuilder private func stage(_ session: FocusSession) -> some View {
        switch session.exitStage(at: model.now) {
        case .awaitingScan:
            Text("If you need to stop, walk over to your sticker and tap it.").font(.title3)
            Button("Scan sticker") { Task { await model.tapSticker() } }
                .buttonStyle(SecondaryButton())
                .disabled(model.isScanning)
        case .awaitingReason:
            Text("What has come up?").font(.title3)
            TextField("A sentence is plenty", text: $reason, axis: .vertical)
                .lineLimit(3...6)
                .focused($isWriting)
                .padding(16)
                .background(.white, in: .rect(cornerRadius: 20))
                .accessibilityIdentifier("reason")
            Button("Continue") {
                isWriting = false
                model.submitReason(reason)
            }
                .buttonStyle(SecondaryButton())
                .disabled(reason.trimmingCharacters(in: .whitespacesAndNewlines).count < SproutRules.minimumReasonLength)
        case .coolingOff(let remaining):
            BreathingCircle(text: Format.countdown(remaining)).frame(maxWidth: .infinity)
            Text("Breathe with the circle. When it reaches zero, the choice is yours. You can close this screen and come back.")
                .font(.title3)
        case .readyToConfirm:
            Text("The choice is yours. Everything already in your garden stays there either way.").font(.title3)
            Button("End session") { model.confirmExit() }.buttonStyle(SecondaryButton())
        case .expired, nil:
            EmptyView()
        }
    }
}

/// Swells and settles at a slow breathing pace.
private struct BreathingCircle: View {
    let text: String
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isFull = false

    var body: some View {
        ZStack {
            Circle().fill(Palette.sage.opacity(0.3)).scaleEffect(isFull ? 1 : 0.72)
            Circle().fill(Palette.sage.opacity(0.55)).scaleEffect(isFull ? 0.8 : 0.62)
            Text(text).font(.display).monospacedDigit().foregroundStyle(Palette.forest)
        }
        .frame(width: 190, height: 190)
        .onAppear {
            guard !reduceMotion, !Motion.isStill else { return }
            withAnimation(.easeInOut(duration: 4.5).repeatForever(autoreverses: true)) { isFull = true }
        }
    }
}

struct EmergencyView: View {
    private static let word = "RELEASE"

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var typed = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    Text("Use this if something urgent comes up, your sticker is lost, or Sprout is not working. Everything unblocks right away.")
                        .font(.title3)
                    Text("Your history will show an emergency release. It does not count as leaving early.")
                    TextField("Type \(Self.word)", text: $typed)
                        .textInputAutocapitalization(.characters)
                        .autocorrectionDisabled()
                        .padding(16)
                        .background(.white, in: .rect(cornerRadius: 16))
                        .accessibilityIdentifier("emergencyWord")
                    Button("Unblock everything") {
                        model.emergencyRelease()
                        dismiss()
                    }
                    .buttonStyle(PrimaryButton())
                    .disabled(typed.trimmingCharacters(in: .whitespaces).uppercased() != Self.word)
                }
                .padding(24)
            }
            .background(Palette.cream)
            .navigationTitle("Emergency release")
            .toolbar { Button("Close") { dismiss() } }
        }
        .foregroundStyle(Palette.charcoal)
        .fontDesign(.rounded)
    }
}

/// Imitates the system block screen. The real one is in ShieldExtension.
private struct BlockedPreview: View {
    @Environment(\.dismiss) private var dismiss
    var body: some View {
        VStack(spacing: 20) {
            Image(systemName: "leaf.fill").font(.system(size: 56))
            Text("Resting for now").font(.title.bold())
            Text("You set this time aside. This will be here when your session ends.").multilineTextAlignment(.center)
            Button("Back to my day") { dismiss() }.buttonStyle(PrimaryButton())
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(Palette.forest)
        .background(Palette.cream)
    }
}
