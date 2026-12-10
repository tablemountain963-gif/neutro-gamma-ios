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
                Text(note).font(Theme.sans(13)).foregroundStyle(Theme.text2)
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
            if let days = root?["by_day"]?.arrayValue, days.count > 1 {
                DeskCard(title: "DAILY MID") {
                    Chart {
                        ForEach(Array(days.suffix(24).enumerated()), id: \.offset) { item in
                            let net = item.element["mid"]?["net"]?.doubleValue ?? 0
                            BarMark(x: .value("Day", item.offset), y: .value("Net", net))
                                .foregroundStyle(net >= 0 ? Theme.teal : Theme.coral)
                        }
                    }
                    .chartXAxis(.hidden)
                    .frame(height: 120)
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
        VStack(alignment: .leading, spacing: 10) {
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
                ForEach((root?["early_warning"]?.arrayValue ?? []).prefix(6), id: \.selfID) { row in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(DeskWords.phrase(row["type"]?.stringValue)).font(Theme.sans(14, .semibold)).foregroundStyle(Theme.text1)
                        Text("15m lift \(row["lift15"]?.doubleValue.map { String(format: "%.2f×", $0) } ?? "—") · lead \(row["lead15_med"]?.doubleValue.map { String(format: "%.0fm", $0) } ?? "—")")
                            .font(Theme.mono(12)).foregroundStyle(Theme.text2)
                    }
                }
            }
            DeskCard(title: "FORWARD LINKS") {
                let links = (root?["leadlag_forward"]?.arrayValue ?? []).filter { IndexBook.contains($0["sym"]?.stringValue) }.prefix(6)
                if links.isEmpty { Text("No forward links in this file.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(Array(links), id: \.selfID) { row in
                    HStack {
                        Text("\(row["sym"]?.stringValue ?? "") \(row["feat"]?.stringValue ?? "")").font(Theme.sans(13)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(row["r"]?.doubleValue.map { String(format: "%+.3f", $0) } ?? "—").font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                    }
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
                                Text(name).font(Theme.sans(13, .semibold)).foregroundStyle(name == top ? Theme.text1 : Theme.text2)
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
                    Text(thesis["stance"]?.stringValue ?? "—").font(Theme.sans(18, .semibold)).foregroundStyle(Theme.text1)
                    Text("Target \(Fmt.px(thesis["target"]?.doubleValue)) · \(thesis["regime"]?.stringValue ?? "")")
                        .font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                    ForEach(thesis["kill"]?.arrayValue ?? [], id: \.selfID) { kill in
                        Text(kill["why"]?.stringValue ?? "").font(Theme.sans(13)).foregroundStyle(Theme.text2)
                    }
                }
            }
            if let landing {
                DeskCard(title: "LANDING") {
                    let median = landing["landing"]?["median"]?.doubleValue
                    Text("Median \(Fmt.px(median))").font(Theme.mono(16, .semibold)).foregroundStyle(Theme.goldPale)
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
                Text(why).font(Theme.sans(14)).foregroundStyle(Theme.text1)
            }
            if let happened = review?["happened"]?.object {
                DeskCard(title: "WHAT HAPPENED") {
                    ForEach(IndexBook.symbols, id: \.self) { symbol in
                        if let row = happened[symbol] {
                            HStack {
                                Text(symbol).font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                                Text(row["label"]?.stringValue ?? "").font(Theme.sans(13)).foregroundStyle(Theme.text2)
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
        }
    }
}

struct DeskBook: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let root = store.payload("strategy_book")
        VStack(alignment: .leading, spacing: 10) {
            if root == nil {
                EmptyDesk(title: "Strategy book", message: "The book is built after the close. It lists the rules for the next session.")
            }
            if let built = root?["built"]?.stringValue {
                Text("Built \(built)").font(Theme.mono(12)).foregroundStyle(Theme.text3)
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
                DeskCard(title: "\(symbol) · \(Desk.etfName(symbol))") {
                        if let session = zone?["session"]?.stringValue {
                            Text("Session \(session)").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                        }
                        if let ref = zone?["ref"]?.doubleValue {
                            Text("Reference \(Fmt.px(ref))").font(Theme.mono(16, .semibold)).foregroundStyle(Theme.text1)
                        }
                        ForEach((zone?["zones"]?.arrayValue ?? []).prefix(4), id: \.selfID) { band in
                            let etf = band["etf"]?.arrayValue?.compactMap(\.doubleValue) ?? []
                            Text("\(DeskWords.phrase(band["kind"]?.stringValue)) \(etf.map { Fmt.px($0) }.joined(separator: " – "))")
                                .font(Theme.mono(12)).foregroundStyle(Theme.text2)
                        }
                        if let iv = implied?["atm_iv"]?.doubleValue {
                            Text(String(format: "ATM IV %.1f%% · %@", iv * 100, implied?["expiry"]?.stringValue ?? "")).font(Theme.sans(13)).foregroundStyle(Theme.text2)
                        }
                        if let move = implied?["move_to_close"]?.doubleValue {
                            Text("To the close ±\(Fmt.px(move))").font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                        }
                        if closing != nil {
                            Text("Close  call \(Fmt.px(closing?["call_wall"]?.doubleValue, 0)) · put \(Fmt.px(closing?["put_wall"]?.doubleValue, 0)) · flip \(Fmt.px(closing?["flip"]?.doubleValue))")
                                .font(Theme.mono(12)).foregroundStyle(Theme.text2)
                        }
                        if let off = tape?["off_exch_pct"]?.doubleValue {
                            let z = tape?["z_off_exch_pct"]?.doubleValue
                            Text(String(format: "Off-exchange share %.0f%%", off * 100) + (z.map { String(format: " · %+.2f sd vs 20-day", $0) } ?? ""))
                                .font(Theme.sans(13)).foregroundStyle(Theme.text1)
                            Text("Average trade size \(Fmt.compact(tape?["avg_size"]?.doubleValue, 0)) · VWAP \(Fmt.px(tape?["vwap"]?.doubleValue))")
                                .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                        }
                        if zone == nil && implied == nil && closing == nil && tape == nil {
                            Text("No mapped levels yet for \(symbol).").font(Theme.sans(13)).foregroundStyle(Theme.text3)
                        }
                }
            }
        }
    }
}

struct DeskLearning: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let score = store.payload("playbook")?["scorecard"]?["live"]
        let journal = store.payload("journal")
        VStack(alignment: .leading, spacing: 10) {
            if let overall = score?["overall"]?.arrayValue?.first {
                Text(overall["hit_rate"]?.doubleValue.map { String(format: "%.0f%%", $0 * 100) } ?? "—")
                    .font(Theme.mono(32, .semibold)).foregroundStyle(Theme.goldPale)
                Text("\(Int(overall["wins"]?.doubleValue ?? 0)) of \(Int(overall["graded"]?.doubleValue ?? 0)) graded")
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
            }
            DeskCard(title: "BY SOURCE") {
                ForEach(journal?["score_by_source"]?.arrayValue ?? score?["by_type"]?.arrayValue ?? [], id: \.selfID) { row in
                    HStack {
                        Text(DeskWords.phrase(row["key"]?.stringValue)).font(Theme.sans(14)).foregroundStyle(Theme.text1)
                        Spacer()
                        Text(row["hit_rate"]?.doubleValue.map { String(format: "%.0f%%", $0 * 100) } ?? "—").font(Theme.mono(13)).foregroundStyle(Theme.goldPale)
                        Text(Fmt.money(row["avg_pnl"]?.doubleValue)).font(Theme.mono(12)).foregroundStyle(Desk.tone(row["avg_pnl"]?.doubleValue))
                    }
                }
            }
            DeskCard(title: "JOURNAL") {
                let ideas = (journal?["ideas"]?.arrayValue ?? []).filter { IndexBook.contains($0["symbol"]?.stringValue) }
                if ideas.isEmpty { Text("No index ideas in the journal.").font(Theme.sans(13)).foregroundStyle(Theme.text2) }
                ForEach(ideas.prefix(6), id: \.selfID) { idea in
                    VStack(alignment: .leading, spacing: 2) {
                        Text("\(idea["symbol"]?.stringValue ?? "") · \(idea["direction"]?.stringValue ?? "")")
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

struct DeskMetaStrip: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        HStack(spacing: 10) {
            Text(vixText).font(Theme.mono(11)).foregroundStyle(Theme.text2)
            Text(leaderText).font(Theme.sans(11, .semibold)).foregroundStyle(leaderColor)
            Spacer()
            Text(feedText).font(Theme.sans(11)).foregroundStyle(Theme.text3).lineLimit(1)
        }
        .padding(.horizontal, 16)
        .padding(.bottom, 4)
        .accessibilityIdentifier("leader-chip")
    }

    private var vixText: String {
        guard let vix = store.tick?.vix?.p else { return "VIX —" }
        return "VIX \(String(format: "%.2f", vix))"
    }

    private var leaderText: String {
        if let error = store.leader?.error, !error.isEmpty { return "Leader unreachable" }
        guard let name = store.leader?.leader, !name.isEmpty else { return "No leader" }
        if name.lowercased().contains("oracle") || name.lowercased().contains("vm") { return "Leader VM" }
        return "Leader \(name)"
    }

    private var leaderColor: Color {
        if store.leader?.leader == nil { return Theme.coral }
        let name = store.leader?.leader?.lowercased() ?? ""
        if name.contains("box") { return Theme.amber }
        return Theme.goldPale
    }

    private var feedText: String {
        store.telemetry?.feedLabel ?? ""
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
