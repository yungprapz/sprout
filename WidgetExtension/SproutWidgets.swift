import ActivityKit
import SproutCore
import SwiftUI
import WidgetKit

@main
struct SproutWidgets: WidgetBundle {
    var body: some Widget { SessionActivityWidget() }
}

struct SessionActivityWidget: Widget {
    typealias Context = ActivityViewContext<SessionActivityAttributes>

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SessionActivityAttributes.self) { context in
            LockScreenCountdown(context: context)
                .activityBackgroundTint(LockScreenCountdown.background)
                .activitySystemActionForegroundColor(Palette.forest)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { plant(context).frame(width: 52, height: 56) }
                DynamicIslandExpandedRegion(.trailing) {
                    if !context.isStale {
                        Countdown(state: context.state, font: .system(.title, design: .rounded, weight: .heavy)).frame(width: 110)
                    }
                }
                DynamicIslandExpandedRegion(.bottom) {
                    if context.isStale {
                        Text("Your \(context.attributes.plant.name) is in bloom").font(.system(.headline, design: .rounded))
                    } else {
                        Growing(state: context.state).tint(Palette.sage)
                    }
                }
            } compactLeading: {
                plant(context).frame(width: 24, height: 24)
            } compactTrailing: {
                if context.isStale {
                    Image(systemName: "checkmark").foregroundStyle(Palette.butter)
                } else {
                    Countdown(state: context.state, font: .system(.caption, design: .rounded, weight: .bold)).frame(width: 52)
                }
            } minimal: {
                plant(context).frame(width: 22, height: 22)
            }
            .keylineTint(Palette.sage)
        }
    }

    /// Small and on black, so always the grown plant, which is recognisable.
    private func plant(_ context: Context) -> some View {
        PlantView(plant: context.attributes.plant, growth: 1)
    }
}

private struct LockScreenCountdown: View {
    /// Dark enough for white petals and light enough for dark text.
    static let background = Color(hex: 0xC6D3BC)

    let context: SessionActivityWidget.Context

    var body: some View {
        let session = context.attributes
        Group {
            if context.isStale {
                HStack(spacing: 16) {
                    PlantView(plant: session.plant, growth: 1).frame(width: 84, height: 92)
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Your \(session.plant.name) is in bloom").font(.system(.title3, design: .rounded, weight: .heavy))
                        Text(session.summary).font(.system(.body, design: .rounded, weight: .medium))
                    }
                    Spacer(minLength: 0)
                }
            } else {
                VStack(spacing: 6) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(session.title).font(.system(.headline, design: .rounded)).lineLimit(1)
                        Spacer(minLength: 8)
                        Countdown(state: context.state, font: .system(.title, design: .rounded, weight: .heavy)).frame(width: 130)
                    }
                    HStack(alignment: .bottom, spacing: 10) {
                        PlantView(plant: session.plant, growth: max(0.4, context.state.growth)).frame(width: 46, height: 52)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("In bloom at \(context.state.end.formatted(date: .omitted, time: .shortened))")
                                .font(.system(.subheadline, design: .rounded, weight: .medium))
                            Growing(state: context.state).tint(Palette.forest)
                        }
                        .padding(.bottom, 6)
                        PlantView(plant: session.plant, growth: 1).frame(width: 46, height: 52)
                    }
                }
            }
        }
        .foregroundStyle(Palette.forest)
        .padding(16)
        .background(Self.background)
    }
}

/// Counts down by itself, without waking Sprout.
private struct Countdown: View {
    let state: SessionActivityAttributes.ContentState
    let font: Font

    var body: some View {
        Text(timerInterval: state.start...state.end, countsDown: true)
            .font(font.monospacedDigit())
            .multilineTextAlignment(.trailing)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

private struct Growing: View {
    let state: SessionActivityAttributes.ContentState

    var body: some View {
        ProgressView(timerInterval: state.start...state.end, countsDown: false) { EmptyView() } currentValueLabel: { EmptyView() }
            .accessibilityHidden(true)
    }
}
