import ActivityKit
import SwiftUI
import WidgetKit

struct ProbeEntry: TimelineEntry {
    let date: Date
}

struct ProbeProvider: TimelineProvider {
    func placeholder(in context: Context) -> ProbeEntry { ProbeEntry(date: .now) }

    func getSnapshot(in context: Context, completion: @escaping (ProbeEntry) -> Void) {
        completion(ProbeEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<ProbeEntry>) -> Void) {
        completion(Timeline(entries: [ProbeEntry(date: .now)], policy: .never))
    }
}

struct ProbeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "probe", provider: ProbeProvider()) { _ in
            Text("Probe drawn").containerBackground(.background, for: .widget)
        }
        .configurationDisplayName("Probe Widget")
        .supportedFamilies([.systemSmall])
    }
}

struct ProbeLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ProbeAttributes.self) { context in
            Text("Probe step \(context.state.step)")
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.center) { Text("Probe step \(context.state.step)") }
            } compactLeading: {
                Text("Probe")
            } compactTrailing: {
                Text("\(context.state.step)")
            } minimal: {
                Text("P")
            }
        }
    }
}

@main
struct ProbeBundle: WidgetBundle {
    var body: some Widget {
        ProbeWidget()
        ProbeLiveActivity()
    }
}
