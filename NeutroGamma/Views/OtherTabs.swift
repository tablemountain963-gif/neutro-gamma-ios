import Charts
import SwiftUI

extension JSONValue {
    var object: [String: JSONValue]? { if case .object(let o) = self { return o } else { return nil } }
    var bool: Bool? { if case .bool(let b) = self { return b } else { return nil } }

    func display(_ depth: Int = 0) -> String {
        switch self {
        case .null: return "—"
        case .bool(let value): return value ? "yes" : "no"
        case .number(let value):
            if abs(value) >= 1000 { return Fmt.compact(value) }
            if value.rounded() == value && abs(value) < 1e15 { return String(Int(value)) }
            return String(format: "%.2f", value)
        case .string(let value): return value
        case .array(let values): return "\(values.count) items"
        case .object(let fields): return depth > 0 ? "\(fields.count) fields" : fields.keys.sorted().joined(separator: ", ")
        }
    }
}

struct SignalsView: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let cards = signalCards
        return ScrollView {
            if cards.isEmpty {
                Text("Nothing published yet.").font(Theme.sans(16, .semibold)).foregroundStyle(Theme.text2)
                    .frame(maxWidth: .infinity).padding(.top, 80)
            } else {
                LazyVStack(spacing: 10) {
                    ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(card["symbol"]?.display() ?? "").font(Theme.mono(12, .bold)).foregroundStyle(Theme.sky)
                                Spacer()
                                Text(card["mode"]?.display() ?? card["type"]?.display() ?? "").font(Theme.sans(11, .bold)).foregroundStyle(Theme.text3)
                            }
                            Text(card["title"]?.display() ?? "Signal").font(Theme.sans(16, .semibold)).foregroundStyle(Theme.text1)
                            HStack {
                                Text(card["confidence"].map { "conf \($0.display())" } ?? "").font(Theme.mono(12)).foregroundStyle(Theme.text2)
                                if let plan = card["plan"]?.object?["dir"]?.display() {
                                    Text(plan).font(Theme.mono(12, .bold)).foregroundStyle(Theme.amber)
                                }
                            }
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(14)
                        .card(16)
                    }
                }
                .padding(14)
            }
        }
        .refreshable { await store.forceRefresh() }
    }

    private var signalCards: [[String: JSONValue]] {
        var cards: [[String: JSONValue]] = []
        if let list = store.payload("signals")?["signals"]?.arrayValue {
            cards.append(contentsOf: list.compactMap(\.object))
        }
        if let list = store.payload("playbook")?["live"]?.object?["signals"]?.arrayValue {
            cards.append(contentsOf: list.compactMap(\.object))
        }
        return cards
    }
}

struct TradesView: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let open = store.decodePayload(TradesOpenPayload.self, key: "trades_open")?.open ?? []
        let closed = store.decodePayload(TradesClosedPayload.self, key: "trades_closed")?.closed ?? []
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Open").font(Theme.sans(12, .bold)).foregroundStyle(Theme.text3)
                if open.isEmpty { Text("No open trades.").foregroundStyle(Theme.text2) }
                ForEach(open) { row in tradeRow(title: "\(row.symbol) \(row.option ?? "")", detail: row.setup ?? "", value: Fmt.money(row.upnlMid), up: (row.upnlMid ?? 0) >= 0) }
                Text("Closed").font(Theme.sans(12, .bold)).foregroundStyle(Theme.text3).padding(.top, 8)
                if closed.isEmpty { Text("No closed trades.").foregroundStyle(Theme.text2) }
                ForEach(closed) { row in
                    tradeRow(title: "\(row.symbol ?? "") \(row.option ?? "")", detail: "\(row.day ?? "") · \(row.reason ?? "")", value: Fmt.money(row.pnlMid), up: (row.pnlMid ?? 0) >= 0)
                }
                Text("Read only. Marks come from the published book, not a new order.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
            .padding(14)
        }
        .refreshable { await store.forceRefresh() }
    }

    private func tradeRow(title: String, detail: String, value: String, up: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.mono(14, .semibold)).foregroundStyle(Theme.text1)
                Text(detail).font(Theme.sans(12)).foregroundStyle(Theme.text3).lineLimit(2)
            }
            Spacer()
            Text(value).font(Theme.mono(13, .semibold)).foregroundStyle(up ? Theme.teal : Theme.coral)
        }
        .padding(12)
        .card(14)
    }
}

struct ModuleView: View {
    @Environment(TerminalStore.self) private var store
    var module: MoreModule

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(module.title).font(Theme.sans(28, .bold)).foregroundStyle(Theme.text1)
                if module == .pnl { pnl }
                if module == .learning, let markdown = learningMarkdown {
                    Text(markdownText(markdown)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
                }
                ForEach(module.keys, id: \.self) { key in
                    if let value = store.payload(key) {
                        JSONBlock(title: key, value: value)
                    } else {
                        Text("Nothing published yet for \(key).").font(Theme.sans(14)).foregroundStyle(Theme.text2)
                    }
                }
                if module == .shadows {
                    Text("Strategy changes stay on the desk. This app does not call the swap route.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                }
            }
            .padding(16)
        }
        .refreshable { await store.forceRefresh() }
    }

    private var learningMarkdown: String? {
        guard let docs = store.payload("docs") else { return nil }
        return findMarkdown(docs)
    }

    private func findMarkdown(_ value: JSONValue) -> String? {
        if case .string(let text) = value, text.contains("\n"), text.count > 40 { return text }
        if let object = value.object {
            if let md = object["md"]?.stringValue ?? object["markdown"]?.stringValue { return md }
            for key in ["brief", "learning", "findings", "observations"] {
                if let nested = object[key], let found = findMarkdown(nested) { return found }
            }
        }
        return nil
    }

    private func markdownText(_ raw: String) -> AttributedString {
        let stripped = raw.replacingOccurrences(of: #"!\[[^\]]*\]\([^)]*\)"#, with: "", options: .regularExpression)
        return (try? AttributedString(markdown: stripped)) ?? AttributedString(stripped)
    }

    private var pnl: some View {
        let closed = store.decodePayload(TradesClosedPayload.self, key: "trades_closed")?.closed ?? []
        let ordered = closed.sorted { ($0.day ?? "") < ($1.day ?? "") }
        let points = ordered.enumerated().map { index, row in PnLPoint(index: index, cum: ordered.prefix(index + 1).reduce(0) { $0 + ($1.pnlMid ?? 0) }) }
        let total = ordered.reduce(0) { $0 + ($1.pnlMid ?? 0) }
        return VStack(alignment: .leading, spacing: 8) {
            Text(Fmt.money(total)).font(Theme.mono(28, .semibold)).foregroundStyle(total >= 0 ? Theme.teal : Theme.coral)
            Text("Sum of published pnl_mid. One contract, no partials.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            if points.count > 1 {
                Chart(points) { point in
                    LineMark(x: .value("n", point.index), y: .value("pnl", point.cum))
                        .foregroundStyle(Theme.sky)
                }
                .chartXAxis(.hidden)
                .frame(height: 120)
            }
        }
        .padding(14)
        .card()
    }
}

private struct PnLPoint: Identifiable {
    var id: Int { index }
    var index: Int
    var cum: Double
}

struct JSONBlock: View {
    var title: String
    var value: JSONValue
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title.uppercased()).font(Theme.sans(11, .bold)).foregroundStyle(Theme.text3)
            JSONTree(value: value, depth: 0)
        }
        .padding(12)
        .card(14)
    }
}

struct JSONTree: View {
    var value: JSONValue
    var depth: Int
    var body: some View {
        switch value {
        case .array(let items):
            VStack(alignment: .leading, spacing: 6) {
                if items.isEmpty { Text("Empty").foregroundStyle(Theme.text3) }
                ForEach(Array(items.prefix(12).enumerated()), id: \.offset) { _, item in
                    JSONTree(value: item, depth: depth + 1)
                        .padding(8)
                        .background(Theme.card.opacity(0.6), in: RoundedRectangle(cornerRadius: 8))
                }
                if items.count > 12 { Text("\(items.count - 12) more").font(Theme.sans(12)).foregroundStyle(Theme.text3) }
            }
        case .object(let fields):
            if depth >= 3 {
                Text(value.display(depth)).font(Theme.sans(13)).foregroundStyle(Theme.text2)
            } else {
                let keys = fields.keys.sorted().prefix(16)
                ForEach(Array(keys), id: \.self) { key in
                    HStack(alignment: .top) {
                        Text(key).font(Theme.sans(12, .semibold)).foregroundStyle(Theme.text2).frame(width: 110, alignment: .leading)
                        if let child = fields[key] {
                            if case .object = child { JSONTree(value: child, depth: depth + 1) }
                            else if case .array = child { JSONTree(value: child, depth: depth + 1) }
                            else { Text(child.display()).font(Theme.mono(12)).foregroundStyle(Theme.text1).frame(maxWidth: .infinity, alignment: .leading) }
                        }
                    }
                }
            }
        default:
            Text(value.display()).font(Theme.mono(13)).foregroundStyle(Theme.text1)
        }
    }
}
