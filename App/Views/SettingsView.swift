import SproutCore
import SwiftUI

/// Reachable only from Home, so it is out of reach during a session. The state
/// itself also refuses changes while one is running.
struct SettingsView: View {
    @Environment(AppModel.self) private var model
    @AppStorage(RuntimeMode.toggleKey) private var simulateHardware = false
    @AppStorage(Simulation.presentUnknownTagKey) private var presentUnknownTag = false

    var body: some View {
        let preferences = model.state.preferences
        Form {
            Section("What to block") {
                Picker("Mode", selection: binding(\.mode)) {
                    ForEach(RestrictionMode.allCases, id: \.self) { Text($0.title).tag($0) }
                }
                Text(preferences.mode.explanation)
                SelectionButton(mode: preferences.mode).id(preferences.mode)
                Toggle("Block new app installs", isOn: binding(\.blockAppInstallation))
            }
            if preferences.mode == .essentialsOnly {
                Section("Always block") {
                    Text("If an app still opens when it should be blocked, add it here. Apps ticked in this list are blocked.")
                    SelectionButton.alwaysBlocked
                }
            }
            Section("Check that it works") { BlockingTestView() }
            Section("Commitment") {
                Picker("Level", selection: binding(\.commitment)) {
                    ForEach(CommitmentLevel.allCases.filter(\.isAvailable), id: \.self) { Text($0.title).tag($0) }
                }
                Text(preferences.commitment.startNote)
            }
            Section("Stickers") {
                ForEach(model.state.tags) { tag in
                    LabeledContent(tag.name, value: String(tag.id.suffix(4)))
                        .swipeActions { Button("Remove", role: .destructive) { model.unpair(tag) } }
                }
                Button("Pair a sticker") { Task { await model.pairTag() } }.disabled(model.isScanning)
            }
            Section("Tap without opening Sprout") {
                Text("In the Shortcuts app, create an automation for NFC, scan your sticker, choose Run Immediately, and add the action Start a focus session.")
            }
            #if DEBUG
            Section("Developer") {
                #if !targetEnvironment(simulator)
                Toggle("Simulate sticker and blocking", isOn: $simulateHardware)
                Text("Takes effect the next time Sprout opens.")
                #endif
                if model.services.mode == .simulated {
                    Toggle("Next scan is an unknown sticker", isOn: $presentUnknownTag)
                }
            }
            #endif
        }
        .scrollContentBackground(.hidden)
        .background(Palette.cream)
        .navigationTitle("Settings")
    }

    private func binding<Value>(_ path: WritableKeyPath<Preferences, Value>) -> Binding<Value> {
        Binding(get: { model.state.preferences[keyPath: path] },
                set: { value in model.updatePreferences { $0[keyPath: path] = value } })
    }
}
