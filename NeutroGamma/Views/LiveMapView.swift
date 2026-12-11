import Charts
import SwiftUI

struct LiveMapView: View {
    @Environment(TerminalStore.self) private var store
    @State private var scrub: Date?

    var body: some View {
        ScrollViewReader { proxy in
        ScrollView {
            VStack(spacing: 10) {
                Color.clear
                    .frame(width: 0, height: 0)
                    .id("screen-live")
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("screen-live")
                    .accessibilityIdentifier("screen-live")
                FeedStatusCard()
                sessionBanner
                if store.displaySpot == nil && store.cap == nil {
                    EmptyFeed(kind: "Live Map")
                } else {
                hero(proxy)
                levels
                SessionPriceChart()
                GexByStrikeChart()
                VolumeReadCard()
                NodeHeatmap()
                NetGexTimeline()
                positions
                Text(GEXUnits.caption).font(Theme.sans(11)).foregroundStyle(Theme.text3)
                ScreenTail(id: "screen-end-live").id("screen-end-live")
                }
            }
            .padding(14)
        }
        .accessibilityIdentifier("live-scroll")
        .clearsDock()
        .contentMargins(.bottom, DockMetrics.height, for: .scrollContent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: DockMetrics.height)
                .accessibilityHidden(true)
        }
        .refreshable { await store.forceRefresh() }
        .onChange(of: store.symbol) { _, _ in
            proxy.scrollTo("screen-live", anchor: .top)
        }
        }
    }

    private func scrollLiveToEnd(_ proxy: ScrollViewProxy) {
        guard ProcessInfo.processInfo.arguments.contains("-uitest") else { return }
        proxy.scrollTo("screen-end-live", anchor: UnitPoint(x: 0.5, y: 0.35))
    }

    private var sessionBanner: some View {
        let overnight = store.tick?.overnight?.on == true || store.cap?.overnight == true
        let session = MarketCalendar.sessionOf(Date())
        let text: String? = {
            if overnight {
                let notes = (store.tick?.overnight?.notes ?? []).prefix(3).compactMap(\.text).joined(separator: " ")
                let base = store.tick?.overnight?.label ?? "Overnight · levels are for the next 0DTE. Options are closed; spot is from the 24/5 feed."
                return notes.isEmpty ? base : "\(base) \(notes)"
            }
            if session == .ah { return "After hours · 4:15–8:00 PM ET. Levels are from the close; the next 0DTE map starts at 9:30 AM ET." }
            if session == .closed { return "Market closed. Showing the last session." }
            if session == .pre { return "Pre-market. The regular session starts at 9:30 AM ET." }
            return nil
        }()
        return Group {
            if let text {
                Text(text).font(Theme.sans(13)).foregroundStyle(NG2.flipAmber)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
                    .background(Theme.amber.opacity(0.10), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                    .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.amber.opacity(0.38), lineWidth: 0.5))
            }
        }
    }

    private func hero(_ proxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 1) {
                    HStack(spacing: 6) {
                        Text(store.symbol).font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                        if store.demoMode {
                            Text("Demo")
                                .font(Theme.sans(10, .bold))
                                .foregroundStyle(Theme.goldPale)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .overlay(Capsule().stroke(Theme.gold.opacity(0.7), style: StrokeStyle(lineWidth: 1, dash: [3, 2])))
                        }
                    }
                    Text(etfName).font(Theme.sans(12)).foregroundStyle(Theme.text3)
                        .onTapGesture { scrollLiveToEnd(proxy) }
                }
                Spacer()
                Text(store.captureLabel).font(Theme.mono(11)).foregroundStyle(Theme.text3).multilineTextAlignment(.trailing)
            }
            Text(store.demoMode ? "Demo data" : "Live feed")
                .font(Theme.sans(11, .semibold))
                .foregroundStyle(Theme.text2)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(NG2.l2, in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(store.demoMode ? "Demo data" : "Live feed")
                .accessibilityIdentifier("hero-feed-pill")
            Text(Fmt.px(store.displaySpot))
                .font(Theme.mono(56, .semibold))
                .tracking(-1.68)
                .foregroundStyle(Theme.text1)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
                .padding(.vertical, -4)
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(store.dayChange.headline)
                    .font(Theme.mono(15, .semibold))
                    .foregroundStyle(changeColor)
                Text(priorCloseLine)
                    .font(Theme.sans(12))
                    .foregroundStyle(Theme.text3)
                    .lineLimit(2)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(dayChangeLabel)
            if let high = store.sessionHigh, let low = store.sessionLow {
                HStack {
                    Text("Session low \(Fmt.px(low))").font(Theme.mono(12)).foregroundStyle(Theme.text2)
                    Spacer()
                    Text("Session high \(Fmt.px(high))").font(Theme.mono(12)).foregroundStyle(Theme.text2)
                }
            }
            regime
            spark
        }
        .padding(8)
        .card(premium: true)
    }

    private var etfName: String {
        switch store.symbol {
        case "SPY": return "SPDR S&P 500 ETF"
        case "QQQ": return "Invesco QQQ Trust"
        case "IWM": return "iShares Russell 2000 ETF"
        default: return store.symbol
        }
    }

    private var changeColor: Color {
        guard let points = store.dayChange.points else { return Theme.text2 }
        if !store.dayChange.isTrusted { return Theme.amber.opacity(0.85) }
        return points >= 0 ? Theme.teal : Theme.coral
    }

    private var priorCloseLine: String {
        if let prior = store.dashboardPrior {
            return "vs close · \(Fmt.px(prior))"
        }
        return store.dayChange.note
    }

    private var dayChangeLabel: String {
        let number = store.dayChange.headline
        if store.dayChange.isTrusted { return "Day change \(number)" }
        return "Day change \(number), prior close unverified"
    }

    private var regime: some View {
        let net = store.cap?.netGex
        let negative = (net ?? 0) <= 0
        let tone = negative ? Theme.crimson : Theme.teal
        let sentence = negative
            ? "Dealers are short gamma: they sell into drops and buy into rips, so moves stretch."
            : "Dealers are long gamma: they lean against moves, so price tends to pin."
        return HStack(alignment: .top, spacing: 10) {
            RoundedRectangle(cornerRadius: 2).fill(tone).frame(width: 3)
            VStack(alignment: .leading, spacing: 2) {
                Text(GammaMeasureLabel.heroLine(negative: negative, money: Fmt.money(net)))
                    .font(Theme.sans(16, .semibold)).foregroundStyle(tone)
                Text(sentence).font(Theme.sans(13)).foregroundStyle(Theme.text2)
                Text(GammaMeasureLabel.dagLine(Fmt.money(store.cap?.netDa)))
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(tone.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var spark: some View {
        let points = sparkPoints
        return VStack(alignment: .leading, spacing: 4) {
            if points.count > 1 {
                let low = points.map(\.close).min() ?? 0
                let high = points.map(\.close).max() ?? 1
                let pad = max((high - low) * 0.12, 0.15)
                Chart {
                    ForEach(points, id: \.t) { point in
                        AreaMark(x: .value("Time", point.date), yStart: .value("Base", low - pad), yEnd: .value("Price", point.close))
                            .interpolationMethod(.linear)
                            .foregroundStyle(.linearGradient(colors: [(sessionUp ? Theme.teal : Theme.coral).opacity(0.22), .clear], startPoint: .top, endPoint: .bottom))
                        LineMark(x: .value("Time", point.date), y: .value("Price", point.close))
                            .interpolationMethod(.linear)
                            .foregroundStyle(sessionUp ? Theme.teal : Theme.coral)
                            .lineStyle(StrokeStyle(lineWidth: 1.6))
                    }
                }
                .chartYScale(domain: (low - pad)...(high + pad))
                .chartScrubX($scrub)
                .chartXAxis(.hidden)
                .chartYAxis(.hidden)
                .frame(height: 36)
                .accessibilityLabel("Sparkline from \(Fmt.px(low)) to \(Fmt.px(high))")
                HStack {
                    Text(Fmt.etTime(points.first?.t)).font(Theme.mono(10)).foregroundStyle(Theme.text3)
                    Spacer()
                    if let scrub, let point = points.min(by: { abs($0.date.timeIntervalSince(scrub)) < abs($1.date.timeIntervalSince(scrub)) }) {
                        Text("\(Fmt.px(point.close)) · \(Fmt.etTime(point.t))").font(Theme.mono(11)).foregroundStyle(Theme.text1)
                    } else {
                        Text("vs session open").font(Theme.sans(11)).foregroundStyle(Theme.text3)
                    }
                    Spacer()
                    Text(Fmt.etTime(points.last?.t)).font(Theme.mono(10)).foregroundStyle(Theme.text3)
                }
            } else {
                Text(sparkEmpty).font(Theme.sans(12)).foregroundStyle(Theme.text3).fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var sessionUp: Bool {
        guard let first = sparkPoints.first?.close, let last = sparkPoints.last?.close else { return true }
        return last >= first
    }

    private var sparkEmpty: String {
        let bars = store.bars?.bars ?? []
        if bars.count < 2 {
            return "No 1-minute bars with this capture. The sparkline returns at the next regular session."
        }
        return "These bars are from another session, so the sparkline stays hidden."
    }

    private var sparkPoints: [SparkPoint] {
        let bars = store.bars?.bars ?? []
        guard bars.count > 1, let spot = store.displaySpot, let last = bars.last?.c, abs(last - spot) / spot < 0.01 else { return [] }
        let step = max(1, bars.count / 180)
        return stride(from: 0, to: bars.count, by: step).map { bars[$0] }.map { SparkPoint(t: $0.t, close: $0.c) }
    }

    private var bento: some View {
        let net = store.cap?.netGex
        let dag = store.cap?.netDa
        return LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
            tile("NET GEX", Fmt.money(net), (net ?? 0) >= 0 ? Theme.teal : Theme.crimson, "0DTE sum", nil)
            tile("NET DAG", Fmt.money(dag), (dag ?? 0) >= 0 ? Theme.teal : Theme.crimson, "delta-adjusted", nil)
            tile("FLIP", store.quotedFlip.primaryText, Theme.text1, store.quotedFlip.sourceTag ?? "", store.quotedFlip.primary == nil ? nil : "flip")
            tile("KING", store.ladder?.king.map { Fmt.px($0, 0) } ?? "—", Theme.amber, kingSubtitle, store.ladder?.king.map { "k\($0)" })
        }
    }

    private var kingSubtitle: String {
        guard let king = store.ladder?.king, let spot = store.displaySpot else { return "±4% of spot" }
        let gex = store.ladder?.rows.first { $0.strike == king }?.gex
        return "\(Fmt.cg(gex)) · \(Fmt.sgn(king - spot)) pts"
    }

    private func tile(_ title: String, _ value: String, _ color: Color, _ subtitle: String, _ scroll: String?) -> some View {
        Button {
            if let scroll { store.focus(scroll) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                Text(title).sectionCaption()
                Text(value).font(Theme.mono(22, .semibold)).foregroundStyle(color).lineLimit(1).minimumScaleFactor(0.6)
                Text(subtitle).font(Theme.sans(12)).foregroundStyle(Theme.text2).lineLimit(2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .card(16)
            .overlay(alignment: .leading) {
                RoundedRectangle(cornerRadius: 1).fill(color).frame(width: 3).padding(.vertical, 14)
            }
        }
        .buttonStyle(.plain)
    }

    private var levels: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("KEY LEVELS").sectionCaption()
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                levelTile("CALL WALL", store.ladder?.callWall, gex: gex(at: store.ladder?.callWall), tint: Theme.sky, scroll: store.ladder?.callWall.map { "k\($0)" })
                levelTile(kingPutTitle, store.ladder?.king ?? store.ladder?.putWall, gex: gex(at: store.ladder?.king ?? store.ladder?.putWall), tint: Theme.crimson, scroll: (store.ladder?.king ?? store.ladder?.putWall).map { "k\($0)" })
                levelTile("GAMMA FLIP", store.quotedFlip.primary, gex: nil, tint: Theme.goldPale, scroll: "flip", extra: store.quotedFlip.primary == nil ? FlipTileCopy.missing(cumulative: store.quotedFlip.cumulative) : store.quotedFlip.sourceTag, id: "level-flip")
                levelTile("EXPECTED MOVE", nil, gex: nil, tint: Theme.gold, scroll: nil, extra: store.emStraddle == nil ? "Hidden until a fresh straddle" : nil, valueText: store.emStraddle.map { ExpectedMove.chip($0, example: store.emIsExample) } ?? "—", id: "level-em")
            }
            if store.quotedFlip.cumulative != nil {
                Text("\(QuotedFlip.cumulativeLabel) \(store.quotedFlip.cumulativeText)")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
    }

    private var kingPutTitle: String {
        if let king = store.ladder?.king, let put = store.ladder?.putWall, abs(king - put) < 0.01 { return "KING · PUT WALL" }
        return store.ladder?.king != nil ? "KING" : "PUT WALL"
    }

    private func gex(at strike: Double?) -> Double? {
        guard let strike else { return nil }
        return store.ladder?.rows.first { abs($0.strike - strike) < 0.01 }?.gex
    }

    private func levelTile(_ title: String, _ level: Double?, gex: Double?, tint: Color, scroll: String?, extra: String? = nil, valueText: String? = nil, id: String? = nil) -> some View {
        Button { if let scroll { store.focus(scroll) } } label: {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.sans(10, .bold)).tracking(0.6).foregroundStyle(tint)
                Text(valueText ?? (level.map { Fmt.px($0, 0) } ?? "—"))
                    .font(Theme.mono(20, .semibold)).foregroundStyle(Theme.text1).lineLimit(1).minimumScaleFactor(0.6)
                if let level, let spot = store.displaySpot {
                    let distance = "\(Fmt.sgn(level - spot)) from spot"
                    let line = gex.map { "\(Fmt.money($0)) · \(distance)" } ?? (extra.map { "\($0) · \(distance)" } ?? distance)
                    Text(line).font(Theme.sans(11)).foregroundStyle(Theme.text3).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(id ?? "level-\(title)")
                } else if let extra {
                    Text(extra).font(Theme.sans(11)).foregroundStyle(Theme.text3).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier(id ?? "level-\(title)")
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(8)
            .background {
                ZStack {
                    LinearGradient(colors: [Color(hex: 0x101116), Color(hex: 0x0B0C10)], startPoint: .top, endPoint: .bottom)
                    LinearGradient(colors: [tint.opacity(0.07), .clear], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.7))
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.hair, lineWidth: 0.5))
            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(tint.opacity(0.35), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .contain)
    }

    private func levelRow(_ name: String, _ value: String, _ level: Double?, _ scroll: String?) -> some View {
        Button { if let scroll { store.focus(scroll) } } label: {
            HStack {
                Text(name).font(Theme.sans(13)).foregroundStyle(Theme.text2).frame(width: 130, alignment: .leading)
                Text(value).font(Theme.mono(14, .semibold)).foregroundStyle(Theme.text1)
                Spacer()
                if let level, let spot = store.displaySpot {
                    Text("\(Fmt.sgn(level - spot)) pts").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                }
            }
            .padding(.vertical, 8)
        }
        .buttonStyle(.plain)
    }

    private var positions: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("OPEN POSITIONS").sectionCaption()
                Spacer()
                Text("PAPER").font(Theme.sans(10, .bold)).foregroundStyle(Theme.amber)
                Text(store.positions.totalLabel).font(Theme.mono(13, .semibold)).foregroundStyle(Theme.text1)
            }
            if let label = store.tick?.overnight?.label {
                Text(label).font(Theme.sans(12)).foregroundStyle(Theme.amber)
            }
            if store.positions.rows.filter({ IndexBook.contains($0.symbol) }).isEmpty {
                Text("No open SPY, QQQ or IWM positions").font(Theme.sans(14)).foregroundStyle(Theme.text2)
            } else {
                ForEach(store.positions.rows.filter { IndexBook.contains($0.symbol) }) { row in
                    HStack {
                        VStack(alignment: .leading) {
                            Text("\(row.symbol) \(row.option ?? "")").font(Theme.mono(13, .semibold)).foregroundStyle(Theme.text1)
                            Text("\(row.setup ?? "") · \(Fmt.px(row.entry)) → \(Fmt.px(row.mark)) · peak \(row.peakRetPct.map { Fmt.sgn($0 * 100) + "%" } ?? "—")")
                                .font(Theme.sans(11)).foregroundStyle(Theme.text3).lineLimit(2)
                        }
                        Spacer()
                        Text(Fmt.money(row.pnl)).font(Theme.mono(13, .semibold)).foregroundStyle((row.pnl ?? 0) >= 0 ? Theme.teal : Theme.coral)
                    }
                }
            }
        }
        .padding(16)
        .card()
    }
}

private extension SparkPoint {
    var date: Date { Date(timeIntervalSince1970: Double(t) / 1000) }
}
