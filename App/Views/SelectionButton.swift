import FamilyControls
import SproutCore
import SwiftUI

/// Opens Apple's app picker, or a list of made-up apps when simulated.
struct SelectionButton: View {
    let mode: RestrictionMode

    @Environment(AppModel.self) private var model
    @State private var isPresented = false
    @State private var selection = FamilyActivitySelection()
    @State private var loaded = FamilyActivitySelection()

    private var count: Int { model.state.preferences[selectionFor: mode]?.itemCount ?? 0 }

    /// Choosing a whole category allows every app in it, so the real number is
    /// shown to make a surprise visible.
    private var title: String {
        if count == 0 { return "Choose apps" }
        if mode == .essentialsOnly, count > SproutRules.maximumSelection {
            return "\(count) apps, limit is \(SproutRules.maximumSelection)"
        }
        return mode == .essentialsOnly ? "\(count) apps allowed" : "\(count) chosen"
    }

    var body: some View {
        let button = Button(title, systemImage: "square.grid.2x2") {
            if let data = model.state.preferences[selectionFor: mode]?.data,
               let saved = try? JSONDecoder().decode(FamilyActivitySelection.self, from: data) {
                selection = saved
            } else {
                // For an allowed list, choosing a category has to yield its
                // apps, because only individual apps can be exempted.
                selection = FamilyActivitySelection(includeEntireCategory: mode == .essentialsOnly)
            }
            loaded = selection
            isPresented = true
        }
        .buttonStyle(SecondaryButton())

        if model.services.mode == .simulated {
            button.sheet(isPresented: $isPresented) { SimulatedPicker(mode: mode) }
        } else {
            button
                .familyActivityPicker(isPresented: $isPresented, selection: $selection)
                .onChange(of: selection) { _, new in if new != loaded { save(new) } }
        }
    }

    private func save(_ new: FamilyActivitySelection) {
        guard let data = try? JSONEncoder().encode(new) else { return }
        let count = mode == .essentialsOnly
            ? new.applicationTokens.count
            : new.applicationTokens.count + new.categoryTokens.count + new.webDomainTokens.count
        model.updatePreferences { $0[selectionFor: mode] = AppSelection(data: data, itemCount: count) }
    }
}

private struct SimulatedPicker: View {
    let mode: RestrictionMode
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var chosen: Set<String> = []

    var body: some View {
        NavigationStack {
            List(Simulation.sampleApps, id: \.self) { app in
                Toggle(app, isOn: Binding(get: { chosen.contains(app) },
                                          set: { if $0 { chosen.insert(app) } else { chosen.remove(app) } }))
            }
            .navigationTitle("Sample apps")
            .toolbar {
                Button("Done") {
                    let data = (try? JSONEncoder().encode(chosen)) ?? Data()
                    model.updatePreferences { $0[selectionFor: mode] = AppSelection(data: data, itemCount: chosen.count) }
                    dismiss()
                }
            }
        }
        .onAppear {
            if let data = model.state.preferences[selectionFor: mode]?.data {
                chosen = (try? JSONDecoder().decode(Set<String>.self, from: data)) ?? []
            }
        }
    }
}
