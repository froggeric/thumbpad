import SwiftUI
import WidgetKit

private struct Watch4PadEntry: TimelineEntry {
    let date: Date
}

private struct Watch4PadProvider: TimelineProvider {
    func placeholder(in context: Context) -> Watch4PadEntry {
        Watch4PadEntry(date: .now)
    }

    func getSnapshot(in context: Context, completion: @escaping (Watch4PadEntry) -> Void) {
        completion(Watch4PadEntry(date: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<Watch4PadEntry>) -> Void) {
        completion(Timeline(entries: [Watch4PadEntry(date: .now)], policy: .never))
    }
}

private struct Watch4PadComplicationView: View {
    @Environment(\.widgetFamily) private var family

    let entry: Watch4PadEntry

    var body: some View {
        Group {
            switch family {
            case .accessoryCircular:
                ZStack {
                    AccessoryWidgetBackground()
                    remoteIcon
                        .font(.title3.weight(.semibold))
                }
            case .accessoryCorner:
                remoteIcon
                    .font(.title3.weight(.semibold))
                    .widgetLabel {
                        Text("Watch4Pad")
                    }
            case .accessoryRectangular:
                HStack(spacing: 7) {
                    remoteIcon
                        .font(.title3.weight(.semibold))
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Watch4Pad")
                            .font(.headline)
                        Text("Remote")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .accessoryInline:
                Label("Watch4Pad", systemImage: "chevron.up.chevron.down")
            default:
                remoteIcon
            }
        }
        .containerBackground(for: .widget) {
            Color.clear
        }
    }

    private var remoteIcon: some View {
        Image(systemName: "chevron.up.chevron.down")
            .widgetAccentable()
            .accessibilityLabel("Watch4Pad remote")
    }
}

@main
struct Watch4PadComplication: Widget {
    private let kind = "Watch4PadComplication"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: Watch4PadProvider()) { entry in
            Watch4PadComplicationView(entry: entry)
        }
        .configurationDisplayName("Watch4Pad")
        .description("Open the Watch4Pad remote.")
        .supportedFamilies([
            .accessoryCircular,
            .accessoryCorner,
            .accessoryRectangular,
            .accessoryInline
        ])
    }
}
