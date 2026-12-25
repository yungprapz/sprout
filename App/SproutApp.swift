import SwiftUI
import UserNotifications

@main
struct SproutApp: App {
    @State private var launch = Result { try Services.make() }.map(AppModel.init(services:))

    init() { UNUserNotificationCenter.current().delegate = NotificationTaps.shared }

    var body: some Scene {
        WindowGroup {
            switch launch {
            case .success(let model):
                RootView().environment(model)
            case .failure(let error):
                ContentUnavailableView("Sprout could not open", systemImage: "leaf",
                                       description: Text(error.localizedDescription))
            }
        }
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.scenePhase) private var scenePhase
    /// True at launch and after being in the background.
    @State private var isReturning = true

    var body: some View {
        @Bindable var model = model
        // A stack, not a safe area inset, which would cover navigation bars.
        VStack(spacing: 0) {
            if model.services.mode == .simulated { SimulationBanner() }
            content.frame(maxWidth: .infinity, maxHeight: .infinity)
        }
            .background(Palette.cream.ignoresSafeArea())
            .foregroundStyle(Palette.charcoal)
            .fontDesign(.rounded)
            .tint(Palette.forest)
            .alert("Sprout", isPresented: Binding(get: { model.message != nil }, set: { if !$0 { model.message = nil } })) {
                Button("OK") {}
            } message: {
                Text(model.message ?? "")
            }
            .onChange(of: scenePhase, initial: true) { _, phase in
                if phase == .background { isReturning = true }
                if phase == .active, isReturning {
                    isReturning = false
                    model.returnedToForeground()
                }
            }
            .onChange(of: ShortcutInbox.shared.tapCount, initial: true) { _, count in
                if count > 0 {
                    model.refresh()
                    model.requestStart()
                }
            }
    }

    @ViewBuilder private var content: some View {
        if model.state.activeSession != nil {
            ActiveSessionView()
        } else if let record = model.completedRecord {
            SessionCompleteView(record: record)
        } else if !model.state.hasCompletedOnboarding {
            OnboardingView()
        } else {
            HomeView()
        }
    }
}

struct SimulationBanner: View {
    var body: some View {
        Text("Simulated: no apps are blocked")
            .font(.footnote.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .background(Palette.butter)
            .foregroundStyle(Palette.charcoal)
            .accessibilityIdentifier("simulationBanner")
    }
}
