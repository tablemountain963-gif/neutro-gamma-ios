import Charts
import SwiftUI
import UIKit

// More-tab boards. Each one reads the same store keys the dashboard polls and stays on SPY, QQQ, and IWM.

struct DeskShadows: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("shadows")
        VStack(alignment: .leading, spacing: 10) {
            if let note = root?["note"]?.stringValue {
                Text(note).font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            if let today = Desk.book(root?["live_baseline"]?["today"]) {
                Text(Fmt.money(today.net)).font(Theme.mono(32, .semibold)).foregroundStyle(today.net >= 0 ? Theme.teal : Theme.coral)
                Text("\(Int(today.wins)) of \(Int(today.n)) green · \(Desk.pct(today.rate)) · paper, not an order")
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            DeskCard(title: "EXIT SHADOWS") {
                ForEach(root?["exits"]?.arrayValue ?? [], id: \.selfID) { row in
                    shadowRow(row, book: row["all"]?["shadow"])
                }
            }
            DeskCard(title: "ENTRY SHADOWS") {
                ForEach(root?["entries"]?.arrayValue ?? [], id: \.selfID) { row in
                    shadowRow(row, book: row["all"])
                }
            }
            if let active = root?["exit_profiles"]?["active_profile"]?.stringValue {
                Text("Live exit profile \(active). Changing it stays on the desk.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
    }

    private func shadowRow(_ row: JSONValue, book: JSONValue?) -> some View {
        let stats = Desk.book(book)
        return VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(row["name"]?.stringValue ?? row["id"]?.stringValue ?? "Shadow").font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                Spacer()
                Text(row["status"]?.stringValue ?? "").font(Theme.sans(11, .bold)).foregroundStyle(Theme.goldPale)
            }
            if let desc = row["desc"]?.stringValue {
                Text(desc).font(Theme.sans(12)).foregroundStyle(Theme.text3).lineLimit(3)
            }
            if let delta = row["all"]?["delta"]?.doubleValue {
                Text("\(Fmt.money(delta)) versus the live rule").font(Theme.mono(13, .semibold)).foregroundStyle(Desk.tone(delta))
            }
            if let stats {
                Text("\(Fmt.money(stats.net)) · \(Desk.pct(stats.rate)) · \(Int(stats.n)) trades")
                    .font(Theme.mono(12)).foregroundStyle(stats.net >= 0 ? Theme.teal : Theme.coral)
                if let win = book?["avg_win"]?.doubleValue, let loss = book?["avg_loss"]?.doubleValue {
                    Text("Avg win \(Fmt.money(win)) · loss \(Fmt.money(loss))").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                }
            }
            if let review = row["review_label"]?.stringValue {
                Text("Review \(review)").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
        .padding(.vertical, 4)
    }
}

struct DeskUOA: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("uoa")
        let status = root?["status"]
        VStack(alignment: .leading, spacing: 10) {
            if let note = root?["note"]?.stringValue {
                Text(note.replacingOccurrences(of: " / /", with: " ").replacingOccurrences(of: "/ /", with: ""))
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            HStack(spacing: 8) {
                Desk.chip(status?["enabled"]?.bool == true ? "Scanner on" : "Scanner off", tint: status?["enabled"]?.bool == true ? Theme.teal : Theme.amber)
                if let armed = status?["armed_n"]?.doubleValue {
                    Desk.chip("\(Int(armed)) armed")
                }
                if let confirmed = status?["confirmed_n"]?.doubleValue {
                    Desk.chip("\(Int(confirmed)) confirmed")
                }
            }
            HStack(spacing: 10) {
                runTile("At mid", root?["as_run"]?["mid"], gold: false)
                runTile("Buy ask, sell bid", root?["as_run"]?["cons"], gold: true)
            }
            DeskCard(title: "PROFILES") {
                ForEach(root?["profiles"]?.arrayValue ?? [], id: \.selfID) { row in
                    HStack {
                        Text(row["profile"]?.stringValue ?? "—").font(Theme.mono(14, .semibold)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(Fmt.money(row["mid"]?["net"]?.doubleValue)).font(Theme.mono(13)).foregroundStyle(Desk.tone(row["mid"]?["net"]?.doubleValue))
                        Text(Fmt.money(row["cons"]?["net"]?.doubleValue)).font(Theme.mono(13)).foregroundStyle(Desk.tone(row["cons"]?["net"]?.doubleValue))
                    }
                }
            }
            DeskCard(title: "BY SYMBOL") {
                let rows = (root?["by_symbol"]?.arrayValue ?? []).filter { IndexBook.contains($0["symbol"]?.stringValue) }
                if rows.isEmpty { Text("No index prints in this file.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(rows, id: \.selfID) { row in
                    HStack {
                        Text(row["symbol"]?.stringValue ?? "").font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text("\(Int(row["n"]?.doubleValue ?? 0))").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                        Text(Fmt.money(row["mid"]?["net"]?.doubleValue)).font(Theme.mono(13, .semibold)).foregroundStyle(Desk.tone(row["mid"]?["net"]?.doubleValue))
                    }
                }
            }
            if let days = root?["by_day"]?.arrayValue, !days.isEmpty {
                DeskCard(title: "DAILY MID") {
                    Chart {
                        ForEach(Array(days.suffix(24).enumerated()), id: \.offset) { item in
                            let net = item.element["mid"]?["net"]?.doubleValue ?? 0
                            let label = item.element["day"]?.stringValue ?? "\(item.offset + 1)"
                            BarMark(x: .value("Day", label), y: .value("Net", net))
                                .foregroundStyle(net >= 0 ? Theme.teal : Theme.coral)
                        }
                    }
                    .chartXAxis {
                        AxisMarks { value in
                            AxisValueLabel {
                                if let day = value.as(String.self) {
                                    Text(String(day.suffix(5))).font(Theme.mono(9))
                                }
                            }
                        }
                    }
                    .frame(height: 140)
                    .accessibilityLabel("Daily mid, \(days.count) sessions")
                }
            }
        }
    }

    private func runTile(_ title: String, _ book: JSONValue?, gold: Bool) -> some View {
        let stats = Desk.book(book)
        return VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.goldPale)
            Text(Fmt.money(stats?.net)).font(Theme.mono(18, .semibold)).foregroundStyle(Desk.tone(stats?.net))
            Text(stats.map { "\(Desk.pct($0.rate)) · \(Int($0.n))" } ?? "—").font(Theme.sans(12)).foregroundStyle(Theme.text3)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .card(14)
        .overlay {
            if gold { RoundedRectangle(cornerRadius: 14).stroke(Theme.gold.opacity(0.7), lineWidth: 1) }
        }
    }
}

struct DeskResearch: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("research")
        let model = root?["model"]
        let days = root?["days"]?.arrayValue?.compactMap(\.stringValue) ?? []
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("\(Int(root?["n_days"]?.doubleValue ?? 0)) sessions").font(Theme.sans(12, .semibold)).foregroundStyle(Theme.text2)
                if let first = days.first, let last = days.last {
                    Text("\(first) → \(last)").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                }
                if let version = root?["version"]?.stringValue {
                    Text(version).font(Theme.sans(12, .bold)).foregroundStyle(Theme.goldPale)
                }
            }
            if root?["early_warning"]?.arrayValue?.first?["fdr10"]?.bool == false {
                Text("Not significant").font(Theme.sans(11, .bold)).foregroundStyle(Theme.amber)
            }
            HStack(alignment: .firstTextBaseline) {
                Text(model?["oos_auc"]?.doubleValue.map { String(format: "AUC %.3f", $0) } ?? "AUC —")
                    .font(Theme.mono(28, .semibold)).foregroundStyle(Theme.goldPale)
                Spacer()
                Text(root?["n_days"]?.doubleValue.map { "\(Int($0)) sessions" } ?? "").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
            if let target = model?["target"]?.stringValue {
                Text(target).font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            if let folds = model?["folds"]?.arrayValue, !folds.isEmpty {
                DeskCard(title: "FOLDS") {
                    Chart {
                        ForEach(Array(folds.enumerated()), id: \.offset) { item in
                            BarMark(x: .value("Month", item.element["test_month"]?.stringValue ?? "\(item.offset)"), y: .value("AUC", item.element["auc"]?.doubleValue ?? 0))
                                .foregroundStyle(Theme.gold)
                        }
                        RuleMark(y: .value("Chance", 0.5)).foregroundStyle(Theme.text3).lineStyle(StrokeStyle(dash: [3, 3]))
                    }
                    .frame(height: 140)
                }
            }
            DeskCard(title: "EARLY WARNING") {
                let warnings = uniqueRows(root?["early_warning"]?.arrayValue ?? []) { row in
                    "\(row["type"]?.stringValue ?? "")|\(row["measure"]?.stringValue ?? "")"
                }
                ForEach(Array(warnings.prefix(6).enumerated()), id: \.offset) { _, row in
                    let title = "\(DeskWords.phrase(row["type"]?.stringValue)) · \(DeskWords.phrase(row["measure"]?.stringValue))"
                    VStack(alignment: .leading, spacing: 2) {
                        Text(title).font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                        Text("15m lift \(row["lift15"]?.doubleValue.map { String(format: "%.2f×", $0) } ?? "—") · lead \(row["lead15_med"]?.doubleValue.map { String(format: "%.0fm", $0) } ?? "—")")
                            .font(Theme.mono(12)).foregroundStyle(Theme.text2)
                    }
                    .deskRow(title)
                }
            }
            DeskCard(title: "FORWARD LINKS") {
                let links = uniqueRows((root?["leadlag_forward"]?.arrayValue ?? []).filter { IndexBook.contains($0["sym"]?.stringValue) }) { row in
                    "\(row["sym"]?.stringValue ?? "")|\(row["feat"]?.stringValue ?? "")|\(row["y"]?.stringValue ?? "")|\(row["h"]?.doubleValue ?? 0)"
                }
                if links.isEmpty { Text("No forward links in this file.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(Array(links.prefix(6).enumerated()), id: \.offset) { _, row in
                    let horizon = Int(row["h"]?.doubleValue ?? 0)
                    let title = "\(row["sym"]?.stringValue ?? "") \(DeskWords.phrase(row["feat"]?.stringValue)) · \(DeskWords.phrase(row["y"]?.stringValue)) · \(horizon == 1 ? "1 bar" : "\(horizon) bars")"
                    HStack {
                        Text(title).font(Theme.sans(13)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(row["r"]?.doubleValue.map { String(format: "%+.3f", $0) } ?? "—").font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                    }
                    .deskRow(title)
                }
            }
            DeskCard(title: "LIVE SCORES") {
                let rows = (root?["live_today"]?["rows"]?.arrayValue ?? []).filter { IndexBook.contains($0["sym"]?.stringValue) }
                if rows.isEmpty { Text("Live scores start at the 9:30 AM ET open.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(rows.suffix(8), id: \.selfID) { row in
                    HStack {
                        Text(row["sym"]?.stringValue ?? "").font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                        Text(row["et"]?.stringValue ?? "").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                        Spacer()
                        Text(row["p_move30"]?.doubleValue.map { String(format: "%.0f%%", $0 * 100) } ?? "—").font(Theme.mono(13, .semibold)).foregroundStyle(Theme.goldPale)
                    }
                }
            }
        }
    }
}

struct DeskBelief: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let sym = store.symbol
        let belief = store.payload("belief")?["syms"]?[sym]
        let landing = store.payload("landing_zones")?["syms"]?[sym]
        let defense = store.payload("defense")?["syms"]?[sym]
        VStack(alignment: .leading, spacing: 10) {
            if belief == nil && landing == nil {
                EmptyDesk(title: "Belief", message: "Landing zones and defense publish with the live session, Monday to Friday from 8:30 AM to 4:15 PM ET.")
            }
            if let regime = belief?["regime"]?.object {
                DeskCard(title: "REGIME ODDS") {
                    let top = belief?["regime_top"]?.stringValue
                    let rows = regime.map { ($0.key, $0.value.doubleValue ?? 0) }.sorted { $0.1 > $1.1 }
                    ForEach(rows, id: \.0) { name, value in
                        VStack(alignment: .leading, spacing: 3) {
                            HStack {
                                Text(DeskWords.phrase(name)).font(Theme.sans(13, .semibold)).foregroundStyle(name == top ? Theme.text1 : Theme.text2)
                                Spacer()
                                Text(String(format: "%.0f%%", value * 100)).font(Theme.mono(12)).foregroundStyle(Theme.text2)
                            }
                            GeometryReader { geo in
                                Capsule().fill(NG2.l3).frame(height: 6)
                                Capsule().fill(name == top ? Theme.gold : Theme.text2.opacity(0.45))
                                    .frame(width: max(4, geo.size.width * value), height: 6)
                            }
                            .frame(height: 6)
                        }
                    }
                }
            }
            if let thesis = belief?["thesis"] {
                DeskCard(title: "THESIS") {
                    HStack {
                        Text(DeskWords.phrase(belief?["regime_top"]?.stringValue)).font(Theme.sans(18, .semibold)).foregroundStyle(Theme.text1)
                        Text(belief?["regime_top_confirmed"]?.doubleValue != nil ? "Confirmed" : "Not confirmed yet")
                            .font(Theme.sans(11, .bold)).foregroundStyle(Theme.goldPale)
                    }
                    Text(thesis["stance"]?.stringValue ?? "—").font(Theme.sans(18, .semibold)).foregroundStyle(Theme.text1)
                    Text("Target \(Fmt.px(thesis["target"]?.doubleValue)) · \(DeskWords.phrase(thesis["regime"]?.stringValue))")
                        .font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                    let kills = uniqueRows(thesis["kill"]?.arrayValue ?? []) { $0["why"]?.stringValue ?? "" }
                    ForEach(Array(kills.enumerated()), id: \.offset) { _, kill in
                        let level = kill["level"]?.doubleValue
                        let line = DeskWords.human(kill["why"]?.stringValue) + (level.map { " · \(Fmt.px($0))" } ?? "")
                        Text(line).font(Theme.sans(13)).foregroundStyle(Theme.text2).deskRow(line)
                    }
                }
            }
            if let landing {
                DeskCard(title: "LANDING") {
                    let median = landing["landing"]?["median"]?.doubleValue
                    Text("Median \(Fmt.px(median))").font(Theme.mono(16, .semibold)).foregroundStyle(Theme.goldPale)
                    LandingRail(spot: landing["spot"]?.doubleValue, median: median, band30: landing["range_30m"]?.arrayValue, band60: landing["range_60m"]?.arrayValue)
                    Text("Gold is the likely close. The inner band is 30 minutes. The outer band is 60 minutes.")
                        .font(Theme.sans(11)).foregroundStyle(Theme.text3)
                    if let band = landing["range_60m"]?.arrayValue, band.count >= 2 {
                        Text("60 min \(Fmt.px(band[0].doubleValue)) – \(Fmt.px(band[1].doubleValue))")
                            .font(Theme.mono(13)).foregroundStyle(Theme.text2)
                    }
                    if let band = landing["range_30m"]?.arrayValue, band.count >= 2 {
                        Text("30 min \(Fmt.px(band[0].doubleValue)) – \(Fmt.px(band[1].doubleValue))")
                            .font(Theme.mono(13)).foregroundStyle(Theme.text3)
                    }
                }
            }
            if let services = store.payload("t226_status") {
                DeskCard(title: "SERVICES") {
                    Text("Quote feed \(services["tradier"]?["mode"]?.stringValue ?? services["tradier"]?["level"]?.stringValue ?? "—")")
                        .font(Theme.sans(13)).foregroundStyle(Theme.text1)
                    Text("Reasoner \(services["llm"]?["provider"]?.stringValue ?? "—") · \(Fmt.money(services["llm"]?["spent_usd"]?.doubleValue))")
                        .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                    Text("Flow budget \(Int(services["flow_budget"]?["calls_last_min"]?.doubleValue ?? 0)) of \(Int(services["flow_budget"]?["max_per_min"]?.doubleValue ?? 0)) / min")
                        .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                }
            }
            if let steps = defense?["ladder"]?.arrayValue ?? defense?["ladder"]?["steps"]?.arrayValue, !steps.isEmpty {
                DeskCard(title: "DEFENSE") {
                    ForEach(steps.prefix(6), id: \.selfID) { step in
                        Text(step.stringValue ?? step["text"]?.stringValue ?? step.display())
                            .font(Theme.sans(13)).foregroundStyle(Theme.text1)
                    }
                }
            }
        }
    }
}

struct DeskReview: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("hypotheses")
        let review = root?["review"]
        let plan = root?["gameplan"]
        VStack(alignment: .leading, spacing: 10) {
            if review == nil && plan == nil {
                EmptyDesk(title: "Nightly review", message: "The self-review and the next session's game plan are written after the close.")
            }
            if let why = review?["why"]?.stringValue {
                Text(DeskWords.human(why)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
            }
            if let happened = review?["happened"]?.object {
                DeskCard(title: "WHAT HAPPENED") {
                    ForEach(IndexBook.symbols, id: \.self) { symbol in
                        if let row = happened[symbol] {
                            HStack {
                                Text(symbol).font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                                Text(DeskWords.phrase(row["label"]?.stringValue)).font(Theme.sans(13)).foregroundStyle(Theme.text2)
                                Spacer()
                                Text(row["move"]?.doubleValue.map { Fmt.sgn($0) } ?? row["close"]?.doubleValue.map { Fmt.px($0) } ?? "—")
                                    .font(Theme.mono(13)).foregroundStyle(Theme.text1)
                            }
                        }
                    }
                }
            }
            if let graded = review?["hypotheses"] {
                let pass = graded["pass"]?.doubleValue ?? 0
                let fail = graded["fail"]?.doubleValue ?? 0
                let total = max(pass + fail, 1)
                DeskCard(title: "HYPOTHESES") {
                    Text("\(Int(pass)) passed · \(Int(fail)) failed").font(Theme.sans(14)).foregroundStyle(Theme.text1)
                    GeometryReader { geo in
                        HStack(spacing: 2) {
                            Rectangle().fill(Theme.teal).frame(width: geo.size.width * pass / total)
                            Rectangle().fill(Theme.coral).frame(width: geo.size.width * fail / total)
                        }
                    }
                    .frame(height: 8)
                    .clipShape(Capsule())
                }
            }
            if let templates = plan?["templates"]?.object {
                DeskCard(title: "GAME PLAN") {
                    if let note = plan?["note"]?.stringValue {
                        Text(note).font(Theme.sans(13)).foregroundStyle(Theme.text2)
                    }
                    ForEach(IndexBook.symbols, id: \.self) { symbol in
                        if let value = templates[symbol]?.stringValue {
                            Text("\(symbol) · \(DeskWords.phrase(value))").font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                        }
                    }
                }
            }
            if let landing = root?["review_hist"]?["landing"]?["all"] {
                DeskCard(title: "REVIEW HISTORY") {
                    Text("Landing band coverage \(landing["coverage_p10_p90"]?.doubleValue.map { String(format: "%.1f%%", $0 * 100) } ?? "—")")
                        .font(Theme.sans(14)).foregroundStyle(Theme.text1)
                    Text("Direction hit rate \(landing["dir_hit"]?.doubleValue.map { String(format: "%.1f%%", $0 * 100) } ?? "—")")
                        .font(Theme.sans(14)).foregroundStyle(Theme.text1)
                    Text("Brier \(landing["brier"]?.doubleValue.map { String(format: "%.3f", $0) } ?? "—")")
                        .font(Theme.sans(14)).foregroundStyle(Theme.text1)
                    Text("Review cost \(Fmt.money(root?["review_hist"]?["llm"]?["usd_booked"]?.doubleValue))")
                        .font(Theme.sans(14)).foregroundStyle(Theme.text2)
                }
            }
        }
    }
}

private struct LandingRail: View {
    var spot: Double?
    var median: Double?
    var band30: [JSONValue]?
    var band60: [JSONValue]?

    var body: some View {
        GeometryReader { geo in
            let values = [spot, median].compactMap { $0 } + (band30 ?? []).compactMap(\.doubleValue) + (band60 ?? []).compactMap(\.doubleValue)
            let lo = (values.min() ?? 0) - 1
            let hi = (values.max() ?? 1) + 1
            let span = max(hi - lo, 1)
            let x: (Double) -> CGFloat = { geo.size.width * CGFloat(($0 - lo) / span) }
            ZStack(alignment: .leading) {
                if let band60, band60.count >= 2, let a = band60[0].doubleValue, let b = band60[1].doubleValue {
                    Capsule().fill(Theme.text2.opacity(0.18)).frame(width: abs(x(b) - x(a)), height: 14).offset(x: min(x(a), x(b)))
                }
                if let band30, band30.count >= 2, let a = band30[0].doubleValue, let b = band30[1].doubleValue {
                    Capsule().fill(Theme.text2.opacity(0.35)).frame(width: abs(x(b) - x(a)), height: 8).offset(x: min(x(a), x(b)))
                }
                if let median {
                    Capsule().fill(Theme.gold.opacity(0.45)).frame(width: 18, height: 18).offset(x: x(median) - 9)
                }
            }
        }
        .frame(height: 22)
    }
}

struct DeskBook: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("strategy_book")
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(root?["apply_live"]?.bool == true ? "Live" : "Shadow").font(Theme.sans(12, .bold)).foregroundStyle(Theme.goldPale)
                Text("Forward \(root?["forward_sessions"]?.arrayValue?.count ?? 0)").font(Theme.sans(12)).foregroundStyle(Theme.text2)
                Text("Ready \(root?["ready_for_review"]?.arrayValue?.count ?? 0)").font(Theme.sans(12)).foregroundStyle(Theme.text2)
                Text(root?["seal"] != nil ? "Sealed" : "Open").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
            if root == nil {
                EmptyDesk(title: "Strategy book", message: "The book is built after the close. It lists the rules for the next session.")
            }
            if let built = root?["built"]?.stringValue {
                let regimes = root?["regimes"]?.object?.count ?? 0
                let variants = Int(root?["rules"]?["max_variants_per_regime"]?.doubleValue ?? 0)
                Text("Built \(Fmt.when(built)) · \(regimes) regimes · \(variants) variants each")
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            if let regimes = root?["regimes"]?.object {
                DeskCard(title: "REGIMES") {
                    ForEach(regimes.keys.sorted(), id: \.self) { key in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(DeskWords.phrase(key)).font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                            if let desc = regimes[key]?["desc"]?.stringValue {
                                Text(desc).font(Theme.sans(13)).foregroundStyle(Theme.text2).lineLimit(3)
                            }
                        }
                    }
                }
            }
            DeskCard(title: "QUESTIONS") {
                let rows = root?["questions"]?.arrayValue ?? []
                if rows.isEmpty { Text("No open questions tonight.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(rows.prefix(8), id: \.selfID) { row in
                    Text(row["question"]?.stringValue ?? row.display()).font(Theme.sans(14)).foregroundStyle(Theme.text1)
                }
            }
            DeskCard(title: "AUDIT") {
                ForEach((root?["audit"]?.arrayValue ?? []).prefix(6), id: \.selfID) { row in
                    HStack {
                        Text(DeskWords.phrase(row["regime"]?.stringValue)).font(Theme.sans(13)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(row["action"]?.stringValue ?? "").font(Theme.sans(12, .semibold)).foregroundStyle(Theme.goldPale)
                    }
                }
            }
            if let opra = root?["execution"]?["opra"] {
                DeskCard(title: "OPRA") {
                    Text(opra["entitlement"]?.stringValue ?? "—").font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                    Text(opra["use_for_fills"]?.bool == true ? "Used for fills" : "Not used for fills")
                        .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                    if let error = opra["last_error"]?.stringValue, !error.isEmpty {
                        Text(error).font(Theme.sans(12)).foregroundStyle(Theme.amber)
                    }
                }
            }
        }
    }
}

struct DeskContext: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("ctx")
        VStack(alignment: .leading, spacing: 10) {
            ForEach(IndexBook.symbols, id: \.self) { symbol in
                let zone = root?["zones"]?[symbol]
                let implied = root?["implied"]?[symbol]
                let closing = root?["closing"]?[symbol]
                let tape = root?["activity"]?[symbol]
                Text("\(symbol) · \(Desk.etfName(symbol))")
                    .font(Theme.sans(13, .semibold)).foregroundStyle(Theme.goldPale)
                if zone != nil {
                    mappedZoneCard(symbol: symbol, zone: zone, closing: closing)
                }
                if implied != nil {
                    impliedMoveCard(implied: implied, closing: closing)
                }
                if tape != nil {
                    tapeCard(tape)
                }
                if zone == nil && implied == nil && closing == nil && tape == nil {
                    Text("No mapped levels yet for \(symbol).").font(Theme.sans(13)).foregroundStyle(Theme.text3)
                }
            }
            Text("End of context")
                .font(Theme.sans(12))
                .foregroundStyle(Theme.text3)
                .accessibilityIdentifier("screen-end-context")
                .id("screen-end-context")
        }
    }

    private func mappedZoneCard(symbol: String, zone: JSONValue?, closing: JSONValue?) -> some View {
        let bands = zone?["zones"]?.arrayValue ?? []
        let kinds = uniqueRows(bands) { $0["kind"]?.stringValue ?? "" }
        let top = bands.first
        let centre = top?["etf"]?.arrayValue?.compactMap(\.doubleValue) ?? []
        return DeskCard(title: "MAPPED ZONE") {
            if let session = zone?["session"]?.stringValue {
                Text("\(symbol) · \(session)").font(Theme.mono(12)).foregroundStyle(Theme.text3)
            }
            if let ref = zone?["ref"]?.doubleValue {
                Text(Fmt.px(ref)).font(Theme.mono(22, .semibold)).foregroundStyle(Theme.text1)
            }
            ForEach(Array(kinds.prefix(3).enumerated()), id: \.offset) { _, band in
                let kind = band["kind"]?.stringValue ?? ""
                let same = bands.filter { $0["kind"]?.stringValue == kind }
                let etf = band["etf"]?.arrayValue?.compactMap(\.doubleValue) ?? []
                VStack(alignment: .leading, spacing: 2) {
                    Text(DeskWords.phrase(kind)).font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                    Text(etf.map { Fmt.px($0) }.joined(separator: " – ")).font(Theme.mono(12)).foregroundStyle(Theme.text2)
                    Text("Rank \(Int(band["rank"]?.doubleValue ?? 1)) · \(same.count) bands")
                        .font(Theme.sans(11)).foregroundStyle(Theme.text3)
                }
            }
            if let notional = top?["notional"]?.doubleValue {
                Text("Notional \(Fmt.money(notional))").font(Theme.sans(13, .semibold)).foregroundStyle(Theme.text1)
            }
            if centre.count >= 2 {
                Text("Centre \(Fmt.px(centre[centre.count / 2]))").font(Theme.mono(12)).foregroundStyle(Theme.goldPale)
            }
            if closing != nil {
                Text("Close call \(Fmt.px(closing?["call_wall"]?.doubleValue, 0)) · put \(Fmt.px(closing?["put_wall"]?.doubleValue, 0))")
                    .font(Theme.mono(12)).foregroundStyle(Theme.text2)
            }
        }
        .accessibilityIdentifier("context-zone")
    }

    private func impliedMoveCard(implied: JSONValue?, closing: JSONValue?) -> some View {
        DeskCard(title: "IMPLIED MOVE") {
            if let iv = implied?["atm_iv"]?.doubleValue {
                Text(String(format: "%.1f%% ATM IV", iv * 100)).font(Theme.mono(22, .semibold)).foregroundStyle(Theme.text1)
            }
            HStack(spacing: 8) {
                if let expiry = implied?["expiry"]?.stringValue {
                    Text(expiry).font(Theme.mono(12)).foregroundStyle(Theme.text2)
                }
                if let same = implied?["is_0dte"]?.bool {
                    Text(same ? "Same day" : "Next day").font(Theme.sans(12, .semibold)).foregroundStyle(Theme.goldPale)
                }
            }
            if let move = implied?["move_to_close"]?.doubleValue {
                Text("To the close ±\(Fmt.px(move))").font(Theme.mono(13)).foregroundStyle(Theme.text1)
            } else if let session = implied?["move_session"]?.doubleValue {
                Text("Session move ±\(Fmt.px(session))").font(Theme.mono(13)).foregroundStyle(Theme.text1)
            }
            if closing != nil {
                Text("Flip \(Fmt.px(closing?["flip"]?.doubleValue))").font(Theme.mono(12)).foregroundStyle(Theme.text3)
            }
        }
        .accessibilityIdentifier("context-implied")
    }

    private func tapeCard(_ tape: JSONValue?) -> some View {
        DeskCard(title: "TAPE") {
            if let off = tape?["off_exch_pct"]?.doubleValue {
                Text(String(format: "Off-exchange %.1f%%", off * 100)).font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                if let z = tape?["z_off_exch_pct"]?.doubleValue {
                    Text(String(format: "%+.2f sd vs 20-day", z)).font(Theme.mono(12)).foregroundStyle(Theme.text3)
                }
            }
            Text("Average trade size \(Fmt.compact(tape?["avg_size"]?.doubleValue, 0))").font(Theme.sans(13)).foregroundStyle(Theme.text2)
            Text("VWAP \(Fmt.px(tape?["vwap"]?.doubleValue))").font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
        }
    }
}

struct DeskLearning: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let score = store.payload("playbook")?["scorecard"]?["live"]
        let journal = store.payload("journal")
        let journalOverall = store.payload("journal")?["overall"]?.arrayValue?.first
        let hit = journalOverall?["hit_rate"]?.doubleValue ?? score?["overall"]?.arrayValue?.first?["hit_rate"]?.doubleValue
        return VStack(alignment: .leading, spacing: 10) {
            if let hit {
                HStack(spacing: 12) {
                    ZStack {
                        Circle().stroke(NG2.l3, lineWidth: 8)
                        Circle().trim(from: 0, to: hit).stroke(Theme.gold, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                        Text(String(format: "%.0f%%", hit * 100)).font(Theme.mono(14, .bold)).foregroundStyle(Theme.goldPale)
                    }
                    .frame(width: 72, height: 72)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Idea hit rate").font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                        Text("\(Int(journalOverall?["wins"]?.doubleValue ?? 0)) wins of \(Int(journalOverall?["graded"]?.doubleValue ?? 0)) graded")
                            .font(Theme.sans(12)).foregroundStyle(Theme.text2)
                    }
                }
            }
            if let rows = store.payload("journal")?["replay_score_by_type"]?.arrayValue, !rows.isEmpty {
                DeskCard(title: "RIGHT DIRECTION AFTER 30 MIN") {
                    ForEach(rows.prefix(4), id: \.selfID) { row in
                        HStack {
                            Text(DeskWords.phrase(row["key"]?.stringValue)).font(Theme.sans(13)).foregroundStyle(Theme.text1)
                            Spacer()
                            Text(row["dir_ok_30m"]?.doubleValue.map { String(format: "%.0f%%", $0 * 100) } ?? "—")
                                .font(Theme.mono(13, .semibold)).foregroundStyle(Theme.goldPale)
                        }
                    }
                }
            }
            if let overall = score?["overall"]?.arrayValue?.first {
                Text("Live scorecard").font(Theme.sans(12, .bold)).tracking(0.6).foregroundStyle(Theme.text3)
                Text(overall["hit_rate"]?.doubleValue.map { String(format: "%.0f%%", $0 * 100) } ?? "—")
                    .font(Theme.mono(32, .semibold)).foregroundStyle(Theme.goldPale)
                    .accessibilityLabel("Live scorecard \(overall["hit_rate"]?.doubleValue.map { String(format: "%.0f percent", $0 * 100) } ?? "")")
                Text("\(Int(overall["wins"]?.doubleValue ?? 0)) of \(Int(overall["graded"]?.doubleValue ?? 0)) graded ideas")
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            DeskCard(title: "BY SOURCE") {
                ForEach(journal?["score_by_source"]?.arrayValue ?? score?["by_type"]?.arrayValue ?? [], id: \.selfID) { row in
                    HStack {
                        Text(DeskWords.phrase(row["key"]?.stringValue)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(row["hit_rate"]?.doubleValue.map { String(format: "%.0f%%", $0 * 100) } ?? "—").font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                        if let pnl = DeskMoney.shown(row["avg_pnl"]?.doubleValue) {
                            Text(pnl).font(Theme.mono(12)).foregroundStyle(Desk.tone(row["avg_pnl"]?.doubleValue))
                        }
                    }
                }
            }
            DeskCard(title: "P&L") {
                let rows = journal?["score_by_source"]?.arrayValue ?? score?["by_type"]?.arrayValue ?? []
                if rows.isEmpty {
                    Text("No source P&L in this journal.").font(Theme.sans(13)).foregroundStyle(Theme.text2)
                }
                ForEach(rows, id: \.selfID) { row in
                    HStack {
                        Text(DeskWords.phrase(row["key"]?.stringValue)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(DeskMoney.shown(row["avg_pnl"]?.doubleValue) ?? "—")
                            .font(Theme.mono(13, .semibold))
                            .foregroundStyle(Desk.tone(row["avg_pnl"]?.doubleValue))
                    }
                    .accessibilityIdentifier("learning-pnl")
                }
            }
            DeskCard(title: "JOURNAL") {
                let ideas = (journal?["ideas"]?.arrayValue ?? []).filter { IndexBook.contains($0["symbol"]?.stringValue) }
                if ideas.isEmpty { Text("No index ideas in the journal.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(ideas.prefix(6), id: \.selfID) { idea in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(idea["symbol"]?.stringValue ?? "") · \(DeskWords.human(idea["direction"]?.stringValue))")
                            .font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                        if let thesis = idea["thesis"]?.stringValue {
                            Text(DeskWords.clean(thesis)).font(Theme.sans(13)).foregroundStyle(Theme.text2).lineLimit(3)
                        }
                    }
                }
            }
            if let markdown = learningMarkdown {
                DeskCard(title: "BRIEF") {
                    Text(markdownText(markdown)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
                }
            }
        }
    }

    private var learningMarkdown: String? {
        guard let docs = store.payload("docs") else { return nil }
        return docs["brief"]?["md"]?.stringValue ?? docs["learning"]?.stringValue
    }

    private func markdownText(_ raw: String) -> String {
        var text = DeskWords.clean(raw)
        if let range = text.range(of: #"`[^`]*\.md`"#, options: .regularExpression) { text.removeSubrange(range) }
        text = text.replacingOccurrences(of: #"\d{4}-\d{2}-\d{2}\.md"#, with: "", options: .regularExpression)
        text = text.replacingOccurrences(of: "ET)Levels", with: "ET).\n\nLevels")
        text = text.replacingOccurrences(of: "**", with: "")
        text = text.replacingOccurrences(of: "`", with: "")
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var url: URL
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: [url], applicationActivities: nil)
    }
    func updateUIViewController(_ controller: UIActivityViewController, context: Context) {}
}

enum TradeCSV {
    static func write(_ rows: [ClosedTradeRow]) -> URL? {
        var lines = ["day,symbol,option,setup,entry,exit,pnl_1c,reason"]
        for row in rows {
            let cells = [row.day, row.symbol, row.option, row.setup, num(row.entryMid), num(row.estExitMid), num(row.pnl1cMid ?? row.pnlMid), row.reason]
            lines.append(cells.map { "\"\(($0 ?? "").replacingOccurrences(of: "\"", with: "'"))\"" }.joined(separator: ","))
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("neutro-index-trades.csv")
        do {
            try lines.joined(separator: "\n").data(using: .utf8)?.write(to: url)
            return url
        } catch {
            return nil
        }
    }

    private static func num(_ value: Double?) -> String {
        guard let value else { return "" }
        return String(format: "%.4f", value)
    }
}

func uniqueRows(_ rows: [JSONValue], key: (JSONValue) -> String) -> [JSONValue] {
    var seen = Set<String>()
    return rows.filter { seen.insert(key($0)).inserted }
}

extension View {
    func deskRow(_ label: String) -> some View {
        accessibilityElement(children: .ignore)
            .accessibilityIdentifier("desk-row")
            .accessibilityLabel(label)
    }
}

enum DeskMoney {
    /// Dollar text for a P&L row. Zero-dollar readings stay off the screen.
    static func shown(_ value: Double?) -> String? {
        guard let value else { return nil }
        let text = Fmt.money(value)
        if text == "+$0" || text == "-$0" || text == "−$0" || abs(value) < 0.5 { return nil }
        return text
    }
}

enum Desk {
    static func book(_ value: JSONValue?) -> (n: Double, wins: Double, net: Double, rate: Double)? {
        guard let object = value?.object, let n = object["n"]?.doubleValue else { return nil }
        return (n, object["wins"]?.doubleValue ?? 0, object["net"]?.doubleValue ?? 0, object["win_rate"]?.doubleValue ?? 0)
    }

    static func pct(_ value: Double) -> String { String(format: "%.0f%%", value * 100) }

    static func tone(_ value: Double?) -> Color {
        guard let value else { return Theme.text2 }
        return value >= 0 ? Theme.teal : Theme.coral
    }

    static func etfName(_ symbol: String) -> String {
        switch symbol {
        case "SPY": return "SPDR S&P 500 ETF"
        case "QQQ": return "Invesco QQQ Trust"
        case "IWM": return "iShares Russell 2000 ETF"
        default: return "ETF"
        }
    }

    static func chip(_ text: String, tint: Color = Theme.text2) -> some View {
        Text(text).font(Theme.sans(11, .bold)).foregroundStyle(tint)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(tint.opacity(0.12), in: Capsule())
    }
}

struct DeskCard<Content: View>: View {
    var title: String
    @ViewBuilder var content: () -> Content
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(Theme.sans(11, .bold)).tracking(1.2).foregroundStyle(Theme.goldPale)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card(16)
    }
}

private extension JSONValue {
    var selfID: String {
        if let text = stringValue { return text }
        let keys = ["id", "name", "profile", "key", "symbol", "sym", "question", "et"]
        for key in keys {
            if let text = self[key]?.stringValue { return text }
            if let number = self[key]?.doubleValue { return "\(key)-\(number)" }
        }
        return display()
    }
}
