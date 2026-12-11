import SwiftUI
import WidgetKit

struct NeutroEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct NeutroProvider: TimelineProvider {
    func placeholder(in context: Context) -> NeutroEntry {
        NeutroEntry(date: Date(), snapshot: .empty)
    }

    func getSnapshot(in context: Context, completion: @escaping (NeutroEntry) -> Void) {
        completion(NeutroEntry(date: Date(), snapshot: WidgetSnapshot.load()))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<NeutroEntry>) -> Void) {
        let entry = NeutroEntry(date: Date(), snapshot: WidgetSnapshot.load())
        let next = Date().addingTimeInterval(15 * 60)
        completion(Timeline(entries: [entry], policy: .after(next)))
    }
}

struct NeutroWidgetView: View {
    @Environment(\.widgetFamily) private var family
    var snapshot: WidgetSnapshot

    var body: some View {
        switch family {
        case .accessoryInline:
            Text("\(snapshot.symbol) \(snapshot.spotText) \(snapshot.regime) Flip \(snapshot.flipText)")
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("\(snapshot.symbol) \(snapshot.spotText)").font(.headline)
                Text("\(snapshot.regime) · Flip \(snapshot.flipText)")
                Text("King \(snapshot.kingText)").foregroundStyle(.secondary)
            }
        default:
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(snapshot.symbol).font(.caption.weight(.bold))
                    Spacer()
                    Text(snapshot.regime).font(.caption.weight(.bold)).foregroundStyle(snapshot.regime == "POS" ? Color(red: 0.18, green: 0.83, blue: 0.75) : Color(red: 0.96, green: 0.25, blue: 0.37))
                }
                Text(snapshot.spotText).font(.system(size: 28, weight: .semibold, design: .monospaced))
                Text("Flip \(snapshot.flipText)").font(.system(.body, design: .monospaced))
                Text("King \(snapshot.kingText)").font(.system(.body, design: .monospaced)).foregroundStyle(Color(red: 0.96, green: 0.62, blue: 0.04))
                Text(snapshot.sessionLabel).font(.caption2).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
    }
}

struct NeutroWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "NeutroGamma", provider: NeutroProvider()) { entry in
            NeutroWidgetView(snapshot: entry.snapshot)
                .containerBackground(Color.black, for: .widget)
        }
        .configurationDisplayName("Neutro Gamma")
        .description("Spot, gamma regime, flip, and king node.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

@main
struct NeutroWidgetBundle: WidgetBundle {
    var body: some Widget { NeutroWidget() }
}
