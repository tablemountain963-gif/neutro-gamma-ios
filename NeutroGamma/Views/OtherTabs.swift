import Charts
import SwiftUI

enum DeskWords {
    static func phrase(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        switch raw {
        case "neg_squeeze": return "Negative-gamma squeeze"
        case "king_node": return "King node"
        case "range_fade": return "Range fade"
        case "neg_slide": return "Negative slide"
        case "drift_to_flip": return "Drift toward flip"
        case "pos_pin": return "Positive-gamma pin"
        case "neg_trend": return "Negative-gamma trend"
        case "neg_reversal": return "Negative-gamma reversal"
        case "neg_open": return "Negative-gamma open"
        case "neg_chop": return "Negative-gamma chop"
        case "pos_trend": return "Positive-gamma trend"
        case "day_top": return "Day-top zone"
        case "vol_expanding": return "Expanding"
        case "trend_up": return "Trend up"
        case "trend_volume", "trend volume": return "Trending volume"
        case "da": return "Delta-adjusted"
        case "raw": return "Raw"
        case "any": return "Any"
        case "d_net": return "Net change"
        case "ret": return "Return"
        case "rangevol": return "Range"
        case "cw_roll_down": return "Call wall rolls down"
        case "cw_roll_up": return "Call wall rolls up"
        case "dag_long_gamma_shift": return "Long gamma shift"
        case "dag_short_gamma_shift": return "Short gamma shift"
        case "live_watch": return "Live watcher"
        case "stop": return "Stopped"
        case "target": return "Target hit"
        default:
            return raw.replacingOccurrences(of: "_", with: " ").capitalized
        }
    }

    static func clean(_ text: String) -> String {
        text.replacingOccurrences(of: "…[truncated for fixture]", with: "…")
            .replacingOccurrences(of: "[truncated for fixture]", with: "")
            .replacingOccurrences(of: "...[truncated for fixture]", with: "…")
    }

    static func human(_ raw: String?) -> String {
        guard let raw, !raw.isEmpty else { return "" }
        var text = raw.replacingOccurrences(of: "||", with: " · ")
        text = text.replacingOccurrences(of: " | ", with: " · ")
        text = text.replacingOccurrences(of: "trend_up", with: "trend up")
        text = text.replacingOccurrences(of: "trend volume", with: "trending volume")
        return text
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
                if MarketCalendar.sessionOf(Date()) != .rth {
                    Text("Watcher is off · it runs 9:45 AM–3:30 PM ET.")
                        .font(Theme.sans(13)).foregroundStyle(Theme.amber)
                }
                BiasLogCard()
                if cards.isEmpty {
                    EmptyDesk(title: "No \(store.symbol) signals in this session", message: "The watcher runs 9:45 AM–3:30 PM ET. New setups appear here. Nothing here is an order.")
                } else {
                    ForEach(Array(cards.enumerated()), id: \.offset) { _, card in
                        signalCard(card)
                    }
                }
                watchFeed
                Text("Paper and log-only. Nothing is executed.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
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

    private func signalCard(_ card: [String: JSONValue]) -> some View {
        let align = card["alignment"]?.doubleValue ?? 0
        let need = card["align_need"]?.doubleValue ?? 0.62
        let side = (card["dir"]?.doubleValue ?? 0) < 0 ? "Short" : "Long"
        let gamma = ((store.cap?.netGex ?? 0) <= 0 || (card["type"]?.stringValue ?? "").contains("neg")) ? "NEGATIVE GAMMA" : "POSITIVE GAMMA"
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(card["symbol"]?.stringValue ?? "").font(Theme.sans(13, .bold)).foregroundStyle(Theme.goldPale)
                Text(DeskWords.phrase(card["type"]?.stringValue ?? card["setup"]?.stringValue)).font(Theme.sans(13, .semibold)).foregroundStyle(Theme.text1)
                Spacer()
                Text(card["capture_et"]?.stringValue ?? "").font(Theme.mono(11)).foregroundStyle(Theme.text3)
            }
            HStack(spacing: 6) {
                signalChip(side.uppercased(), tint: side == "Long" ? Theme.teal : Theme.coral)
                signalChip("PAPER · NOT POSTED", tint: Theme.goldPale)
                signalChip(gamma, tint: gamma.hasPrefix("NEG") ? Theme.coral : Theme.teal)
            }
            .accessibilityIdentifier("signal-chips")
            HStack {
                metric("Entry", Fmt.px(card["entry"]?.doubleValue), Theme.text1)
                metric("Target", Fmt.px(card["target"]?.doubleValue), Theme.teal)
                metric("Stop", Fmt.px(card["stop"]?.doubleValue), Theme.coral)
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(NG2.l3).frame(height: 6)
                    Capsule().fill(Theme.teal).frame(width: max(4, geo.size.width * min(align, 1)), height: 6)
                    Circle().fill(Theme.goldPale).frame(width: 8, height: 8).offset(x: geo.size.width * min(need, 1) - 4)
                }
            }
            .frame(height: 8)
            Text(String(format: "Alignment %.0f%% · needs %.0f%%", align * 100, need * 100) + (card["rr"]?.doubleValue.map { String(format: " · Reward : risk %.2fR", $0) } ?? ""))
                .font(Theme.sans(12)).foregroundStyle(Theme.text2)
            if let why = card["why"]?.stringValue, !why.isEmpty {
                Text(cleanedWhy(why)).font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card(16)
    }

    private var watchFeed: some View {
        let notes = signalCards.compactMap { card -> String? in
            let note = card["why"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !note.isEmpty else { return nil }
            let time = card["capture_et"]?.stringValue ?? ""
            return time.isEmpty ? note : "\(time) · \(note)"
        }
        let empty = "No watch notes for \(store.symbol) in this session."
        let body = notes.isEmpty ? empty : notes.prefix(4).joined(separator: "\n")
        return VStack(alignment: .leading, spacing: 6) {
            Text("WATCH FEED").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
            Text(body)
                .font(Theme.sans(13))
                .foregroundStyle(Theme.text2)
                .accessibilityLabel(body)
                .accessibilityIdentifier("watch-feed")
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .card(14)
    }

    private func signalChip(_ title: String, tint: Color) -> some View {
        Text(title)
            .font(Theme.sans(9, .bold))
            .foregroundStyle(tint)
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(tint.opacity(0.12), in: Capsule())
    }

    private func metric(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Theme.sans(10, .bold)).foregroundStyle(Theme.text3)
            Text(value).font(Theme.mono(14, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func cleanedWhy(_ raw: String) -> String {
        raw.split(separator: ";").map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { part in
                let lower = part.lowercased()
                return !lower.contains("rvol") && !lower.contains("_") && !lower.contains("score")
            }
            .map { $0.replacingOccurrences(of: "neg gamma", with: "negative gamma").replacingOccurrences(of: "zdte", with: "0DTE") }
            .joined(separator: ". ")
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
    @State private var dayFilter = "ALL"
    @State private var setupFilter = "ALL"
    @State private var resultFilter = "ALL"
    @State private var shareURL: URL?
    @State private var bookSide = "Open"

    var body: some View {
        let book = store.decodePayload(TradesOpenPayload.self, key: "trades_open")
        let history = store.decodePayload(TradesClosedPayload.self, key: "trades_closed")
        let open = (book?.open ?? []).filter { IndexBook.contains($0.symbol) }
        let closedAll = (history?.closed ?? []).filter { IndexBook.contains($0.symbol) }
        let days = ["ALL"] + Array(Array(Set(closedAll.compactMap(\.day))).sorted().reversed())
        let setups = ["ALL"] + Array(Set(closedAll.compactMap(\.setup))).sorted()
        let closed = closedAll.filter { row in
            (dayFilter == "ALL" || row.day == dayFilter)
                && (setupFilter == "ALL" || row.setup == setupFilter)
                && (resultFilter == "ALL" || (resultFilter == "win" ? (row.pnl1cMid ?? row.pnlMid ?? 0) > 0 : (row.pnl1cMid ?? row.pnlMid ?? 0) <= 0))
        }
        let showBook = !(open.isEmpty && closedAll.isEmpty)
        return ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Color.clear
                    .frame(width: 0, height: 0)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("screen-trades")
                    .accessibilityIdentifier("screen-trades")
                FeedStatusCard()
                if !showBook {
                    EmptyDesk(
                        title: "No SPY, QQQ or IWM trades yet",
                        message: "Trades from Neutro's published book show up here with live marks. Other tickers are filtered out."
                    )
                } else {
                    let marks = bookSide == "Open"
                        ? open.map { $0.upnlMid ?? 0 }
                        : closed.map { $0.pnl1cMid ?? $0.pnlMid ?? 0 }
                    HStack {
                        Text("Net \(Fmt.money(TradeBookHeader.net(marks)))")
                            .font(Theme.mono(12, .semibold)).foregroundStyle(Theme.text1)
                            .accessibilityIdentifier("trade-net")
                        Text("Wins \(TradeBookHeader.wins(marks))")
                            .font(Theme.mono(12)).foregroundStyle(Theme.text2)
                            .accessibilityIdentifier("trade-wins")
                        Text("Size 1 ct").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                    }
                    HStack {
                        filterMenu("Day", days, $dayFilter)
                        filterMenu("Setup", setups, $setupFilter)
                        filterMenu("Result", ["ALL", "win", "loss"], $resultFilter)
                        Spacer()
                        Button("Share CSV") {
                            shareURL = TradeCSV.write(closed)
                        }
                        .font(Theme.sans(12, .semibold)).foregroundStyle(Theme.goldPale)
                    }
                    HStack(spacing: 0) {
                        ForEach(["Open", "Closed"], id: \.self) { side in
                            Button(side) { bookSide = side }
                                .font(Theme.sans(14, .semibold))
                                .foregroundStyle(bookSide == side ? NG2.goldInk : Theme.text2)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 8)
                                .background { if bookSide == side { NG2.brushed } }
                        }
                    }
                    .background(NG2.l2, in: RoundedRectangle(cornerRadius: 10))
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("trade-segment")
                    if bookSide == "Open" {
                        if open.isEmpty { Text("No open index trades.").foregroundStyle(Theme.text2) }
                        ForEach(open) { row in
                            Button { openFocus = row } label: { openCard(row) }
                                .buttonStyle(.plain)
                                .accessibilityIdentifier("open-trade")
                                .accessibilityLabel("\(row.symbol) \(row.option ?? "") spot \(Fmt.px(row.spot)) stop \(Fmt.px(row.stop)) target \(Fmt.px(row.target)) peak \(peakText(row))")
                        }
                    } else {
                        ForEach(closed) { row in
                            Button { closedFocus = row } label: {
                                tradeRow(title: "\(row.symbol ?? "") \(row.option ?? "")", detail: "\(row.day ?? "") · \(DeskWords.phrase(row.reason))", value: Fmt.money(row.pnl1cMid ?? row.pnlMid), up: (row.pnl1cMid ?? row.pnlMid ?? 0) >= 0)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("\(row.symbol ?? "") \(row.option ?? "") \(row.day ?? "")")
                            .accessibilityIdentifier("closed-trade")
                        }
                    }
                }
                Text("Read-only. Marks come from Neutro's published book; nothing here places an order.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                ScreenTail(id: "screen-end-trades")
            }
            .padding(14)
        }
        .clearsDock()
        .refreshable { await store.forceRefresh() }
        .sheet(item: $openFocus) { row in tradeDetail(title: "\(row.symbol) \(row.option ?? "")", lines: openLines(row)) }
        .sheet(item: $closedFocus) { row in tradeDetail(title: "\(row.symbol ?? "") \(row.option ?? "")", lines: closedLines(row)) }
        .sheet(isPresented: Binding(get: { shareURL != nil }, set: { if !$0 { shareURL = nil } })) {
            if let shareURL { ShareSheet(url: shareURL) }
        }
    }

    private func openCard(_ row: OpenTradeRow) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(row.symbol).font(Theme.sans(13, .bold)).foregroundStyle(Theme.goldPale)
                Text(row.option ?? "").font(Theme.mono(13)).foregroundStyle(Theme.text1)
                if store.demoMode {
                    Text("DEMO")
                        .font(Theme.sans(9, .bold))
                        .foregroundStyle(Theme.goldPale)
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .overlay(Capsule().stroke(Theme.gold.opacity(0.7), lineWidth: 0.5))
                        .accessibilityIdentifier("trade-demo")
                }
                Spacer()
                Text(Fmt.money(row.upnlMid)).font(Theme.mono(15, .semibold)).foregroundStyle((row.upnlMid ?? 0) >= 0 ? Theme.teal : Theme.coral)
            }
            Text("Mark \(Fmt.px(row.markMid)) · Entry \(Fmt.px(row.entryMid)) · peak \(peakText(row))")
                .font(Theme.sans(12)).foregroundStyle(Theme.text2)
            tradeProgress(stop: row.stop, target: row.target, spot: row.spot)
            Text("Stop \(Fmt.px(row.stop)) · target \(Fmt.px(row.target)) · spot \(Fmt.px(row.spot))")
                .font(Theme.mono(12))
                .foregroundStyle(Theme.text2)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier("open-trade")
        .accessibilityLabel("\(row.symbol) \(row.option ?? "") spot \(Fmt.px(row.spot)) stop \(Fmt.px(row.stop)) target \(Fmt.px(row.target)) peak \(peakText(row))")
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .card(14)
    }

    private func tradeProgress(stop: Double?, target: Double?, spot: Double?) -> some View {
        let lo = min(stop ?? 0, target ?? 0)
        let hi = max(stop ?? 0, target ?? 1)
        let span = max(hi - lo, 0.01)
        let fraction = min(max(((spot ?? lo) - lo) / span, 0), 1)
        return GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(NG2.l3)
                Capsule().fill(Theme.teal).frame(width: max(4, geo.size.width * fraction))
            }
        }
        .frame(height: 6)
        .accessibilityIdentifier("trade-progress")
    }

    private func peakText(_ row: OpenTradeRow) -> String {
        if let peak = row.peakRet { return Fmt.sgn(peak * 100) + "%" }
        guard let entry = row.entryMid, entry != 0, let mark = row.markMid else { return "—" }
        let change = (mark - entry) / entry
        let signed = (row.dir ?? 1) < 0 ? -change : change
        return Fmt.sgn(signed * 100) + "%"
    }

    private func filterMenu(_ title: String, _ options: [String], _ selection: Binding<String>) -> some View {
        Menu {
            ForEach(options, id: \.self) { option in
                Button(option == "ALL" ? "All" : DeskWords.phrase(option)) { selection.wrappedValue = option }
            }
        } label: {
            Text(selection.wrappedValue == "ALL" ? title : DeskWords.phrase(selection.wrappedValue))
                .font(Theme.sans(12, .semibold))
                .foregroundStyle(Theme.goldPale)
        }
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
                Text(title)
                    .font(Theme.mono(14, .semibold))
                    .foregroundStyle(Theme.text1)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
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
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Button("More") { store.page = .moreList }
                        .font(Theme.sans(15, .semibold)).foregroundStyle(Theme.goldPale)
                    FeedStatusCard()
                    Button(module.title) {
                        guard ProcessInfo.processInfo.arguments.contains("-uitest") else { return }
                        proxy.scrollTo("screen-end-\(module.rawValue)", anchor: UnitPoint(x: 0.5, y: 0.4))
                    }
                    .buttonStyle(.plain)
                    .font(Theme.sans(28, .bold))
                    .foregroundStyle(Theme.text1)
                    .accessibilityIdentifier("screen-\(module.rawValue)")
                    moduleBody
                    if module == .shadows {
                        Text("Strategy changes stay on the desk. This app does not send orders.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                    }
                    ScreenTail(id: "screen-end-\(module.rawValue)")
                        .id("screen-end-\(module.rawValue)")
                }
                .padding(16)
            }
            .clearsDock()
            .refreshable { await store.forceRefresh() }
        }
    }

    private func quality(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(Theme.sans(11)).foregroundStyle(Theme.text3)
            Text(value).font(Theme.mono(14, .semibold)).foregroundStyle(Theme.text1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .card(12)
    }

    @ViewBuilder private var moduleBody: some View {
        switch module {
        case .shadows: DeskShadows()
        case .uoa: DeskUOA()
        case .pnl: pnl
        case .learning: DeskLearning()
        case .research: DeskResearch()
        case .belief: DeskBelief()
        case .review: DeskReview()
        case .book: DeskBook()
        case .context: DeskContext()
        }
    }

    private var pnl: some View {
        let closed = (store.decodePayload(TradesClosedPayload.self, key: "trades_closed")?.closed ?? []).filter {
            IndexBook.contains($0.symbol) && !($0.option ?? "").contains("/")
        }
        let ordered = closed.sorted { ($0.day ?? "") < ($1.day ?? "") }
        let one = { (row: ClosedTradeRow) in row.pnl1cMid ?? row.pnlMid ?? 0 }
        let points = ordered.enumerated().map { index, row in PnLPoint(index: index, cum: ordered.prefix(index + 1).reduce(0) { $0 + one($1) }) }
        let total = ordered.reduce(0) { $0 + one($1) }
        let wins = ordered.filter { one($0) > 0 }.count
        let losses = ordered.map(one).filter { $0 < 0 }
        let winDollars = ordered.map(one).filter { $0 > 0 }.reduce(0, +)
        let lossDollars = abs(losses.reduce(0, +))
        let factor = lossDollars > 0 ? winDollars / lossDollars : nil
        let per = ordered.isEmpty ? nil : total / Double(ordered.count)
        let drawdown: Double = {
            var peak = 0.0
            var worst = 0.0
            for point in points {
                peak = max(peak, point.cum)
                worst = min(worst, point.cum - peak)
            }
            return worst
        }()
        return VStack(alignment: .leading, spacing: 8) {
            if closed.isEmpty {
                Text("No graded SPY, QQQ or IWM trades yet").font(Theme.sans(16, .semibold)).foregroundStyle(Theme.text1)
                Text("Stats are computed in the app from closed index trades, one contract each. Modelled multi-leg briefs stay out.").font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            if !closed.isEmpty {
                Text(Fmt.money(total)).font(Theme.mono(32, .semibold)).foregroundStyle(total >= 0 ? Theme.teal : Theme.coral)
                Text("\(wins) of \(ordered.count) green · one contract").font(Theme.sans(13)).foregroundStyle(Theme.text2)
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    quality("Profit factor", factor.map { String(format: "%.2f", $0) } ?? "—")
                    quality("Per trade", Fmt.money(per))
                    quality("Max drawdown", Fmt.money(drawdown))
                    quality("Win rate", ordered.isEmpty ? "—" : String(format: "%.0f%%", Double(wins) / Double(ordered.count) * 100))
                }
                ForEach(IndexBook.symbols, id: \.self) { symbol in
                    let rows = ordered.filter { $0.symbol == symbol }
                    if !rows.isEmpty {
                        let net = rows.reduce(0) { $0 + one($1) }
                        HStack {
                            Text(symbol).font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                            Spacer()
                            Text("\(rows.count)").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                            Text(Fmt.money(net)).font(Theme.mono(13, .semibold)).foregroundStyle(net >= 0 ? Theme.teal : Theme.coral)
                        }
                    }
                }
            }
            Text("One contract per trade, held to its exit.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            if points.count > 1 {
                Chart(points) { point in
                    LineMark(x: .value("n", point.index), y: .value("pnl", point.cum))
                        .foregroundStyle(Theme.goldPale)
                    AreaMark(x: .value("n", point.index), y: .value("pnl", point.cum))
                        .foregroundStyle(Theme.gold.opacity(0.28))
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

