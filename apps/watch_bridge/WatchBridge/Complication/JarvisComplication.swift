import SwiftUI
import WidgetKit

/// Complication-ready WidgetKit views. This file belongs in a separate
/// Widget Extension target (see README) — it reads the status snapshot
/// the watch app writes to the shared App Group defaults whenever an
/// iPhone `status` message or application context arrives. It never
/// talks to the iPhone or Acer itself.
struct JarvisStatusEntry: TimelineEntry {
    let date: Date
    let status: JarvisStatus
}

struct JarvisStatusProvider: TimelineProvider {
    func placeholder(in context: Context) -> JarvisStatusEntry {
        JarvisStatusEntry(date: Date(), status: JarvisStatus())
    }

    func getSnapshot(in context: Context,
                     completion: @escaping (JarvisStatusEntry) -> Void) {
        completion(JarvisStatusEntry(date: Date(), status: JarvisStatus.loadSnapshot()))
    }

    func getTimeline(in context: Context,
                     completion: @escaping (Timeline<JarvisStatusEntry>) -> Void) {
        let entry = JarvisStatusEntry(date: Date(), status: JarvisStatus.loadSnapshot())
        // Refresh opportunistically; the watch app also calls
        // WidgetCenter.shared.reloadAllTimelines() on status change
        // (wire that in JarvisWatchModel.applyStatus in Xcode if desired).
        let next = Calendar.current.date(byAdding: .minute, value: 15, to: Date()) ?? Date()
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct JarvisComplicationView: View {
    @Environment(\.widgetFamily) private var family
    let entry: JarvisStatusEntry

    var body: some View {
        switch family {
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Label(entry.status.headline, systemImage: "eyeglasses")
                    .font(.headline)
                Text(detailLine)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
        case .accessoryInline:
            Label(entry.status.headline, systemImage: "eyeglasses")
        default: // accessoryCircular / accessoryCorner
            ZStack {
                AccessoryWidgetBackground()
                VStack(spacing: 0) {
                    Image(systemName: "eyeglasses")
                    Circle()
                        .fill(dotColor)
                        .frame(width: 8, height: 8)
                }
            }
        }
    }

    private var detailLine: String {
        let halo = entry.status.haloConnected ? "Halo ok" : "Halo off"
        let acer = entry.status.gatewayReachable ? "Acer ok" : "Acer off"
        return "\(halo) · \(acer)"
    }

    private var dotColor: Color {
        if entry.status.haloConnected && entry.status.gatewayReachable { return .green }
        if entry.status.haloConnected || entry.status.gatewayReachable { return .yellow }
        return .red
    }
}

struct JarvisComplication: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "JarvisStatusComplication",
                            provider: JarvisStatusProvider()) { entry in
            JarvisComplicationView(entry: entry)
        }
        .configurationDisplayName("Jarvis Status")
        .description("Halo and Acer gateway status at a glance.")
        .supportedFamilies([.accessoryCircular, .accessoryRectangular,
                            .accessoryInline, .accessoryCorner])
    }
}
