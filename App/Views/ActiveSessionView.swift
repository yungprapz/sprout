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
                VStack(spacing: 28) {
                    Text("You are focusing").font(.largeTitle.bold()).foregroundStyle(Palette.forest)
                    ring(session)
                    Text("\(session.plan.mode.title) until \(session.expectedEnd(at: model.now).formatted(date: .omitted, time: .shortened))")
                        .font(.title3)
                    if let problem = model.enforcementProblem {
                        Label(problem, systemImage: "exclamationmark.triangle").card()
                    }
                    Button("Tap sticker") { Task { await model.tapSticker() } }
                        .buttonStyle(SecondaryButton())
                        .disabled(model.isScanning)
                    Button("I need to leave early") {
                        model.requestExit()
                        showsExit = true
                    }
                    .buttonStyle(SecondaryButton())
                    Button("Emergency release") { showsEmergency = true }
                        .frame(minHeight: 44)
                    if model.services.mode == .simulated { simulationControls }
                }
                .padding(24)
            }
        }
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

    private func ring(_ session: FocusSession) -> some View {
        let remaining = session.remaining(at: model.now)
        return ZStack {
            Circle().stroke(Palette.sage.opacity(0.3), lineWidth: 18)
            Circle()
                .trim(from: 0, to: session.elapsed(at: model.now) / session.duration)
                .stroke(Palette.forest, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(Format.countdown(remaining))
                .font(.system(size: 52, weight: .bold, design: .rounded))
                .monospacedDigit()
                .minimumScaleFactor(0.5)
                .lineLimit(1)
                .padding(36)
                .accessibilityIdentifier("countdown")
        }
        .frame(width: 260, height: 260)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(Format.words(remaining)) remaining")
    }

    private var simulationControls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Simulation controls").font(.headline)
            Button("Skip ahead 5 minutes") {
                SimulatedClock.advance(5 * 60)
                model.tick()
            }
            .buttonStyle(SecondaryButton())
            Button("Preview blocked app") { showsShieldPreview = true }.buttonStyle(SecondaryButton())
        }
        .card()
    }
}

struct EarlyExitView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var reason = ""

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    if let session = model.state.activeSession {
                        Text("You have \(Format.countdown(session.remaining(at: model.now))) left of \(Format.words(session.duration)).")
                            .font(.title2.bold())
                            .foregroundStyle(Palette.forest)
                        stage(session)
                    }
                    Button("Keep going") {
                        model.cancelExit()
                        dismiss()
                    }
                    .buttonStyle(SecondaryButton())
                }
                .padding(24)
            }
            .background(Palette.cream)
            .navigationTitle("Leaving early")
            .toolbar { Button("Close") { dismiss() } }
        }
        // The session may finish, or the request may lapse, while this is open.
        .onChange(of: model.state.activeSession?.exitRequest == nil) { _, gone in if gone { dismiss() } }
    }

    @ViewBuilder private func stage(_ session: FocusSession) -> some View {
        switch session.exitStage(at: model.now) {
        case .awaitingScan:
            Text("First, go to your sticker and tap it.").font(.title3)
            Button("Scan sticker") { Task { await model.tapSticker() } }
                .buttonStyle(PrimaryButton())
                .disabled(model.isScanning)
        case .awaitingReason:
            Text("What has come up?").font(.title3)
            TextField("A sentence is plenty", text: $reason, axis: .vertical)
                .lineLimit(3...6)
                .padding(16)
                .background(.white, in: .rect(cornerRadius: 16))
                .accessibilityIdentifier("reason")
            Button("Continue") { model.submitReason(reason) }
                .buttonStyle(PrimaryButton())
                .disabled(reason.trimmingCharacters(in: .whitespacesAndNewlines).count < SproutRules.minimumReasonLength)
        case .coolingOff(let remaining):
            Text("Take a moment. You can decide in \(Format.countdown(remaining)).").font(.title3)
            Text("You can close this screen and come back. Choose Keep going to stay in your session.")
        case .readyToConfirm:
            Text("Would you still like to stop? What you have grown so far stays yours.").font(.title3)
            Button("End session") { model.confirmExit() }.buttonStyle(PrimaryButton())
        case .expired, nil:
            EmptyView()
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
    }
}

struct SessionCompleteView: View {
    @Environment(AppModel.self) private var model
    let record: SessionRecord

    var body: some View {
        VStack(spacing: 24) {
            Image(systemName: "leaf.circle.fill").font(.system(size: 96)).foregroundStyle(Palette.sage)
                .accessibilityHidden(true)
            Text("Well done").font(.largeTitle.bold()).foregroundStyle(Palette.forest)
            Text("You focused for \(Format.words(record.focusedDuration)). Your apps are open again.")
                .font(.title3).multilineTextAlignment(.center)
            Button("Done") { model.acknowledgeCompletion() }.buttonStyle(PrimaryButton())
        }
        .padding(24)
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
