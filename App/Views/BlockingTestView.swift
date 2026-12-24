import SproutCore
import SwiftUI

/// Turns blocking on for a short check and says plainly whether it is on.
struct BlockingTestView: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            switch model.blockingTest {
            case .idle:
                button("Test blocking")
                Text("Blocking switches on, then you leave Sprout and open an app that is not on your list.").font(.callout)
            case .running(let report):
                Label("Blocking is on", systemImage: "leaf.fill").font(.heading).foregroundStyle(Palette.forest)
                Text("Go to your Home Screen now and open a game or a social app. Check everything you want before coming back, because returning to Sprout switches blocking off.")
                details(report)
            case .finished(let report):
                Label("Test over, blocking is off", systemImage: "checkmark").font(.heading).foregroundStyle(Palette.forest)
                Text("Did your apps show Resting for now? If one still opened, add it to Always block in Settings.")
                button("Test again")
                details(report)
            }
        }
    }

    private func button(_ title: String) -> some View {
        Button(title, systemImage: "leaf") { Task { await model.testBlocking() } }.buttonStyle(SecondaryButton())
    }

    private func details(_ report: String) -> some View {
        DisclosureGroup("Details") {
            Text("\(report)\niOS \(UIDevice.current.systemVersion)")
                .font(.footnote.monospaced())
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
