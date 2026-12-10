import Charts
import SwiftUI

enum DeskWords {
    static func phrase(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        switch raw {
        case "neg_squeeze": return "Negative squeeze"
        case "king_node": return "King node"
        case "range_fade": return "Range fade"
        case "neg_slide": return "Negative slide"
        default:
            return raw.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "…[truncated for fixture]", with: "…")
            .replacingOccurrences(of: "[truncated for fixture]", with: "")
            .replacingOccurrences(of: "...[truncated for fixture]", with: "…")
    }

    static func signalTitle(_ card: [String: JSONValue]) -> String {
        if let title = card["title"]?.stringValue, !title.isEmpty { return clean(title) }
        let symbol = card["symbol"]?.stringValue ?? ""
        let setup = phrase(card["type"]?.stringValue ?? card["setup"]?.stringValue ?? card["mode"]?.stringValue)
        let side = card["option"]?["right"]?.stringValue.map { $0.capitalized }
            ?? (card["dir"]?.doubleValue.map { $0 < 0 ? "Put" : "Call" })
        return [symbol, setup, side].compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ")
    }
}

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
            LazyVStack(spacing: 10) {
                BiasLogCard()
                if cards.isEmpty {
                    EmptyDesk(title: "No \(store.symbol) signals in this session", message: "The watcher runs 9:45 AM–3:30 PM ET. New setups appear here. Nothing here is an order.")
                } else {
                    ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text(card["symbol"]?.display() ?? "").font(Theme.mono(12, .bold)).foregroundStyle(Theme.sky)
                                Spacer()
                                Text(DeskWords.phrase(card["mode"]?.stringValue ?? card["type"]?.stringValue)).font(Theme.sans(11, .bold)).foregroundStyle(Theme.text3)
                            }
                            Text(DeskWords.signalTitle(card)).font(Theme.sans(16, .semibold)).foregroundStyle(Theme.text1)
                            if let why = card["why"]?.stringValue, !why.isEmpty {
                                Text(DeskWords.clean(why)).font(Theme.sans(13)).foregroundStyle(Theme.text2)
                            }
                            HStack {
                                Text(levelLine(card)).font(Theme.mono(12)).foregroundStyle(Theme.text2)
                            }
                            HStack {
                                if let align = card["alignment"]?.doubleValue {
                                    Text(String(format: "align %.0f%%", align * 100)).font(Theme.mono(12)).foregroundStyle(Theme.text2)
                                }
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
            }
            .padding(14)
        }
        .clearsDock()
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
        return cards.filter { card in
            let symbol = card["symbol"]?.stringValue
            return IndexBook.contains(symbol) && symbol?.uppercased() == store.symbol
        }
    }

    private func levelLine(_ card: [String: JSONValue]) -> String {
        let entry = card["entry"]?.doubleValue
        let stop = card["stop"]?.doubleValue
        let target = card["target"]?.doubleValue
        return "Entry \(Fmt.px(entry)) · Stop \(Fmt.px(stop)) · Target \(Fmt.px(target))"
    }
}

struct TradesView: View {
    @Environment(TerminalStore.self) private var store
    @State private var openFocus: OpenTradeRow?
    @State private var closedFocus: ClosedTradeRow?

    var body: some View {
        let book = store.decodePayload(TradesOpenPayload.self, key: "trades_open")
        let history = store.decodePayload(TradesClosedPayload.self, key: "trades_closed")
        let open = (book?.open ?? []).filter { IndexBook.contains($0.symbol) && !($0.option ?? "").contains("/") }
        let closed = (history?.closed ?? []).filter { IndexBook.contains($0.symbol) && !($0.option ?? "").contains("/") }
        let showBook = !store.demoMode && !(open.isEmpty && closed.isEmpty)
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                FeedStatusCard()
                if !showBook {
                    EmptyDesk(
                        title: "No SPY, QQQ or IWM trades yet",
                        message: "Trades from Neutro's published book show up here with live marks. Other tickers are filtered out."
                    )
                } else {
                    Text("Open").font(Theme.sans(12, .bold)).foregroundStyle(Theme.text3)
                    if open.isEmpty { Text("No open index trades.").foregroundStyle(Theme.text2) }
                    ForEach(open) { row in
                        Button { openFocus = row } label: {
                            tradeRow(title: "\(row.symbol) \(row.option ?? "")", detail: DeskWords.phrase(row.setup), value: Fmt.money(row.upnlMid), up: (row.upnlMid ?? 0) >= 0)
                        }.buttonStyle(.plain)
                    }
                    Text("Closed").font(Theme.sans(12, .bold)).foregroundStyle(Theme.text3).padding(.top, 8)
                    ForEach(closed) { row in
                        Button { closedFocus = row } label: {
                            tradeRow(title: "\(row.symbol ?? "") \(row.option ?? "")", detail: "\(row.day ?? "") · \(DeskWords.phrase(row.reason))", value: Fmt.money(row.pnl1cMid ?? row.pnlMid), up: (row.pnl1cMid ?? row.pnlMid ?? 0) >= 0)
                        }.buttonStyle(.plain)
                    }
                }
                Text("Read-only. Marks come from Neutro's published book; nothing here places an order.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
            .padding(14)
            .accessibilityIdentifier("screen-trades")
        }
        .clearsDock()
        .refreshable { await store.forceRefresh() }
        .sheet(item: $openFocus) { row in tradeDetail(title: "\(row.symbol) \(row.option ?? "")", lines: openLines(row)) }
        .sheet(item: $closedFocus) { row in tradeDetail(title: "\(row.symbol ?? "") \(row.option ?? "")", lines: closedLines(row)) }
    }

    private func openLines(_ row: OpenTradeRow) -> [(String, String)] {
        [
            ("Entry", Fmt.px(row.entryMid)),
            ("Mark", Fmt.px(row.markMid)),
            ("Peak return", row.peakRet.map { Fmt.sgn($0 * 100) + "%" } ?? "—"),
            ("Stop", Fmt.px(row.stop)),
            ("Target", Fmt.px(row.target)),
            ("To stop", Fmt.sgn(row.toStop)),
            ("To target", Fmt.sgn(row.toTarget)),
            ("P&L", Fmt.money(row.upnlMid)),
        ]
    }

    private func closedLines(_ row: ClosedTradeRow) -> [(String, String)] {
        [
            ("Opened", row.opened ?? "—"),
            ("Closed", row.closed ?? "—"),
            ("Entry", Fmt.px(row.entryMid)),
            ("Exit", Fmt.px(row.estExitMid)),
            ("Exit reason", DeskWords.phrase(row.reason).isEmpty ? "—" : DeskWords.phrase(row.reason)),
            ("Basis", row.exitBasis ?? "—"),
            ("1-contract P&L", Fmt.money(row.pnl1cMid ?? row.pnlMid)),
            ("Return", row.retMid.map { Fmt.sgn($0 * 100) + "%" } ?? "—"),
        ]
    }

    private func tradeDetail(title: String, lines: [(String, String)]) -> some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(lines, id: \.0) { line in
                        HStack {
                            Text(line.0).font(Theme.sans(13)).foregroundStyle(Theme.text3)
                            Spacer()
                            Text(line.1).font(Theme.mono(14, .semibold)).foregroundStyle(Theme.text1).multilineTextAlignment(.trailing)
                        }
                    }
                    Text("Paper marks from Neutro. Nothing here places an order. Peak, MFE and MAE show when the book publishes them.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.text3).padding(.top, 8)
                }
                .padding(16)
            }
            .background(Theme.canvas)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
        }
        .presentationDetents([.medium, .large])
    }

    private func humanSetup(_ raw: String?) -> String {
        switch raw {
        case "neg_slide": return "Negative slide"
        case "king_node": return "King node"
        case "premarket_brief": return "Premarket brief"
        case "stop": return "Stopped"
        case "target": return "Target"
        case nil, "": return ""
        default:
            return raw!.replacingOccurrences(of: "_", with: " ").capitalized
        }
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
                Button("More") { store.page = .moreList }
                    .font(Theme.sans(15, .semibold)).foregroundStyle(Theme.goldPale)
                Text("Read-only")
                    .font(Theme.sans(12, .semibold))
                    .foregroundStyle(Theme.goldPale)
                    .accessibilityIdentifier("screen-\(module.rawValue)")
                FeedStatusCard()
                Text(module.title).font(Theme.sans(28, .bold)).foregroundStyle(Theme.text1)
                moduleBody
                if module == .shadows {
                    Text("Strategy changes stay on the desk. This app does not send orders.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                }
            }
            .padding(16)
        }
        .clearsDock()
        .refreshable { await store.forceRefresh() }
    }

    @ViewBuilder private var moduleBody: some View {
        switch module {
        case .shadows: shadowsCard
        case .uoa: uoaCard
        case .pnl: pnl
        case .learning: learningCard
        case .research: researchCard
        case .belief: beliefCard
        case .review: reviewCard
        case .book: bookCard
        case .context: contextCard
        }
    }

    private var shadowsCard: some View {
        let root = store.payload("shadows")
        let today = root?["live_baseline"]?["today"]
        let note = root?["note"]?.stringValue
        return VStack(alignment: .leading, spacing: 8) {
            if let note { Text(note).font(Theme.sans(14)).foregroundStyle(Theme.text2) }
            if let net = today?["net"]?.doubleValue {
                Text(Fmt.money(net)).font(Theme.mono(28, .semibold)).foregroundStyle(net >= 0 ? Theme.teal : Theme.coral)
                Text("Paper net today. Nothing here is an order.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            } else {
                Text("No paper book published yet.").font(Theme.sans(14)).foregroundStyle(Theme.text2)
            }
            if let wins = today?["wins"]?.doubleValue, let n = today?["n"]?.doubleValue, n > 0 {
                Text("\(Int(wins)) of \(Int(n)) green").font(Theme.mono(13)).foregroundStyle(Theme.text1)
            }
        }
        .padding(14).card()
    }

    private var contextCard: some View {
        let zones = store.payload("ctx")?["zones"]
        return VStack(alignment: .leading, spacing: 10) {
            if zones == nil {
                Text("No mapped levels yet.").font(Theme.sans(14)).foregroundStyle(Theme.text2)
            }
            ForEach(IndexBook.symbols, id: \.self) { symbol in
                if let zone = zones?[symbol] {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(symbol).font(Theme.sans(16, .bold)).foregroundStyle(Theme.text1)
                        Text(zone["contract"]?.stringValue ?? "Futures map")
                            .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                        if let session = zone["session"]?.stringValue {
                            Text("Session \(session)").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                        }
                        if let ref = zone["ref"]?.doubleValue {
                            Text("Reference \(Fmt.px(ref))").font(Theme.mono(13)).foregroundStyle(Theme.text1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12).card(14)
                }
            }
        }
    }

    private var uoaCard: some View {
        let enabled = store.payload("uoa")?["status"]?["enabled"]?.bool == true
        return EmptyDesk(
            title: "Unusual options",
            message: enabled
                ? "Prints for SPY, QQQ and IWM show up here while the regular session is open."
                : "This watch is off. When it is armed, SPY, QQQ and IWM prints from the regular session show up here. Nothing is listed right now."
        )
    }

    private var researchCard: some View {
        let days = store.payload("research")?["n_days"]?.doubleValue
        return EmptyDesk(
            title: "Research library",
            message: days.map { "\($0.formatted(.number.precision(.fractionLength(0)))) sessions are on file. Live scores for the day start at the 9:30 AM ET open." }
                ?? "The research library publishes after the close. Live scores start at the next 9:30 AM ET open."
        )
    }

    private var beliefCard: some View {
        EmptyDesk(
            title: "Belief",
            message: "Landing zones and defense publish with the live session, Monday to Friday from 8:30 AM to 4:15 PM ET. After the close and on weekends this card stays quiet."
        )
    }

    private var reviewCard: some View {
        EmptyDesk(
            title: "Nightly review",
            message: "The self-review and the next session's game plan are written after the close. They show up here the following morning."
        )
    }

    private var bookCard: some View {
        EmptyDesk(
            title: "Strategy book",
            message: "The book is built after the close. It lists the rules for the next session. Nothing is published for tonight yet."
        )
    }

    private var learningCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let markdown = learningMarkdown {
                Text(markdownText(markdown)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
            } else {
                Text("No learning note is published.").font(Theme.sans(14)).foregroundStyle(Theme.text2)
            }
        }
    }

    private func noteCard(_ root: JSONValue?, title: String, empty: String) -> some View {
        let note = root?["note"]?.stringValue
        let disabled = root?["disabled"]?.bool == true || root?["available"]?.bool == false
        return VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.sans(13, .bold)).foregroundStyle(Theme.text3)
            if disabled {
                Text("This desk feed is switched off.").font(Theme.sans(14)).foregroundStyle(Theme.text2)
            } else if let note {
                Text(note).font(Theme.sans(14)).foregroundStyle(Theme.text1)
            } else if root == nil {
                Text(empty).font(Theme.sans(14)).foregroundStyle(Theme.text2)
            } else {
                Text(empty).font(Theme.sans(14)).foregroundStyle(Theme.text2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14).card()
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
        let cleaned = DeskWords.clean(stripped)
        return (try? AttributedString(markdown: cleaned)) ?? AttributedString(cleaned)
    }

    private var pnl: some View {
        let closed = (store.decodePayload(TradesClosedPayload.self, key: "trades_closed")?.closed ?? []).filter {
            IndexBook.contains($0.symbol) && !($0.option ?? "").contains("/") && !store.demoMode
        }
        let ordered = closed.sorted { ($0.day ?? "") < ($1.day ?? "") }
        let points = ordered.enumerated().map { index, row in PnLPoint(index: index, cum: ordered.prefix(index + 1).reduce(0) { $0 + ($1.pnlMid ?? 0) }) }
        let total = ordered.reduce(0) { $0 + ($1.pnlMid ?? 0) }
        return VStack(alignment: .leading, spacing: 8) {
            if closed.isEmpty {
                Text("No graded SPY, QQQ or IWM trades yet").font(Theme.sans(16, .semibold)).foregroundStyle(Theme.text1)
                Text("Stats are computed in the app from closed index trades, one contract each. Modelled multi-leg briefs stay out.").font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            if !closed.isEmpty {
                Text(Fmt.money(total)).font(Theme.mono(28, .semibold)).foregroundStyle(total >= 0 ? Theme.teal : Theme.coral)
            }
            Text("One contract per trade, held to its exit.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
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

struct EmptyDesk: View {
    var title: String
    var message: String
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
            Text(message).font(Theme.sans(14)).foregroundStyle(Theme.text2).fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .card()
    }
}

private struct PnLPoint: Identifiable {
    var id: Int { index }
    var index: Int
    var cum: Double
}

