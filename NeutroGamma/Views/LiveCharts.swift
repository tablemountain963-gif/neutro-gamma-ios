import Charts
import SwiftUI

// Live Map charts that match the dashboard panels: price, gamma-by-strike, volume, node heat, and the session GEX path.
// Every number comes from the same payloads the web app polls.

struct SessionPriceChart: View {
    @Environment(TerminalStore.self) private var store
    @State private var minutes = 1
    @State private var scrub: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("PRICE").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
                Spacer()
                picker
            }
            Text(candles.count > 1 ? priceLabel : "Price scale unavailable")
                .font(Theme.mono(11))
                .foregroundStyle(Theme.text2)
                .accessibilityIdentifier("chart-price-caption")
            Text(subtitle).font(Theme.sans(12)).foregroundStyle(Theme.text2)
            if candles.count > 1 {
                Chart {
                    ForEach(candles) { bar in
                        RuleMark(
                            x: .value("Time", bar.date),
                            yStart: .value("Low", bar.l),
                            yEnd: .value("High", bar.h)
                        )
                        .foregroundStyle(bar.c >= bar.o ? Theme.teal : Theme.coral)
                        .lineStyle(StrokeStyle(lineWidth: 1))
                        RectangleMark(
                            x: .value("Time", bar.date),
                            yStart: .value("Body low", min(bar.o, bar.c)),
                            yEnd: .value("Body high", max(bar.o, bar.c))
                        )
                        .foregroundStyle(bar.c >= bar.o ? Theme.teal : Theme.coral)
                    }
                    ForEach(vwapMarks) { point in
                        LineMark(x: .value("Time", point.date), y: .value("VWAP", point.value))
                            .foregroundStyle(Theme.text2)
                            .lineStyle(StrokeStyle(lineWidth: 1.4))
                    }
                    ForEach(levelLines) { line in
                        RuleMark(y: .value(line.name, line.price))
                            .foregroundStyle(line.color.opacity(0.85))
                            .lineStyle(StrokeStyle(lineWidth: 1, dash: line.dashed ? [3, 3] : []))
                            .annotation(position: .overlay, alignment: .trailing) {
                                Text(line.name).font(Theme.sans(9, .bold)).foregroundStyle(line.color)
                            }
                    }
                }
                .chartScrubX($scrub)
                .chartXAxis(.hidden)
                .chartYScale(domain: priceDomain)
                .chartYAxis {
                    AxisMarks(position: .trailing, values: .automatic(desiredCount: 4)) { _ in
                        AxisGridLine().foregroundStyle(Theme.hair)
                        AxisValueLabel().font(Theme.mono(9)).foregroundStyle(Theme.text3)
                    }
                }
                .frame(height: 220)
                HStack {
                    Text(Fmt.etTime(candles.first?.t)).font(Theme.mono(10)).foregroundStyle(Theme.text3)
                    Spacer()
                    Text(readout).font(Theme.mono(11)).foregroundStyle(Theme.text1).lineLimit(1)
                    Spacer()
                    Text(Fmt.etTime(candles.last?.t)).font(Theme.mono(10)).foregroundStyle(Theme.text3)
                }
                volume
            } else {
                Text("No session bars published yet. Last price still updates; bars publish on the 5-minute cycle.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
        .padding(14)
        .card(16)
        .onChange(of: scrub) { _, _ in FeedbackEngine.shared.scrub() }
    }

    private var picker: some View {
        HStack(spacing: 4) {
            ForEach([1, 5, 15], id: \.self) { step in
                Button("\(step)m") { minutes = step; FeedbackEngine.shared.selection() }
                    .font(Theme.sans(11, .bold))
                    .foregroundStyle(minutes == step ? NG2.goldInk : Theme.text2)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .goldChip(minutes == step)
            }
        }
    }

    private var subtitle: String {
        let count = store.bars?.bars.count ?? 0
        let session = store.bars?.session ?? "session"
        return count > 0 ? "\(session) · \(count) bars · \(minutes)m" : "Waiting for bars"
    }

    private var readout: String {
        guard let scrub, let bar = candles.min(by: { abs($0.date.timeIntervalSince(scrub)) < abs($1.date.timeIntervalSince(scrub)) }) else {
            return "VWAP \(Fmt.px(store.bars?.vol?.vwap))"
        }
        return "\(Fmt.px(bar.c)) · \(Fmt.etTime(bar.t)) · vol \(Fmt.compact(bar.v, 0))"
    }

    private var volume: some View {
        Chart(candles) { bar in
            BarMark(x: .value("Time", bar.date), y: .value("Volume", bar.v))
                .foregroundStyle((bar.c >= bar.o ? Theme.teal : Theme.coral).opacity(0.55))
        }
        .chartXAxis(.hidden)
        .chartYAxis(.hidden)
        .frame(height: 48)
        .accessibilityLabel("Volume")
    }

    private var priceDomain: ClosedRange<Double> {
        let lows = candles.map(\.l)
        let highs = candles.map(\.h)
        let low = lows.min() ?? 0
        let high = highs.max() ?? 1
        let pad = max((high - low) * 0.08, 0.2)
        return (low - pad)...(high + pad)
    }

    private var priceLabel: String {
        let low = candles.map(\.l).min() ?? 0
        let high = candles.map(\.h).max() ?? 0
        return "Price scaled from \(Fmt.px(low)) to \(Fmt.px(high))"
    }

    private var candles: [Candle] {
        Candle.aggregate(store.bars?.bars ?? [], minutes: minutes, live: store.displaySpot)
    }

    private var vwapMarks: [VWAPPoint] {
        let span = Int64(minutes) * 60_000
        var seen = Set<Int64>()
        return (store.bars?.vwap ?? []).compactMap { point in
            guard let value = point.value else { return nil }
            let bucket = minutes <= 1 ? point.t : (point.t / span) * span
            guard seen.insert(bucket).inserted else { return nil }
            return VWAPPoint(t: bucket, value: value)
        }
    }

    private var levelLines: [PriceLevel] {
        guard let low = candles.map(\.l).min(), let high = candles.map(\.h).max(), high > low else { return [] }
        let pad = (high - low) * 0.35
        func keep(_ price: Double?) -> Double? {
            guard let price, price >= low - pad, price <= high + pad else { return nil }
            return price
        }
        var lines: [PriceLevel] = []
        if let price = keep(store.ladder?.callWall) { lines.append(PriceLevel(name: "Call", price: price, color: Theme.teal, dashed: false)) }
        if let price = keep(store.ladder?.putWall) { lines.append(PriceLevel(name: "Put", price: price, color: Theme.coral, dashed: false)) }
        if let price = keep(store.quotedFlip.primary) { lines.append(PriceLevel(name: "Flip", price: price, color: Theme.gold, dashed: true)) }
        if let price = keep(store.ladder?.king) { lines.append(PriceLevel(name: "King", price: price, color: Theme.amber, dashed: false)) }
        if let price = keep(store.bars?.vol?.vwap) { lines.append(PriceLevel(name: "VWAP", price: price, color: Theme.text2, dashed: true)) }
        return lines
    }
}

struct GexByStrikeChart: View {
    @Environment(TerminalStore.self) private var store
    @State private var range = 2
    @State private var useDA = false
    @State private var strike: Double?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(useDA ? "DAG BY STRIKE" : "GEX BY STRIKE").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
                Spacer()
                Button(useDA ? "DAG" : "GEX") { useDA.toggle(); FeedbackEngine.shared.selection() }
                    .font(Theme.sans(11, .bold)).foregroundStyle(Theme.goldPale)
            }
            HStack(spacing: 4) {
                ForEach([1, 2, 3, 4], id: \.self) { pct in
                    Button("±\(pct)%") { range = pct; FeedbackEngine.shared.selection() }
                        .font(Theme.sans(11, .bold))
                        .foregroundStyle(range == pct ? NG2.goldInk : Theme.text2)
                        .padding(.horizontal, 8).padding(.vertical, 4)
                        .goldChip(range == pct)
                }
            }
            if plotted.isEmpty {
                Text("No strikes in this window yet.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
            } else {
                Chart(plotted) { row in
                    BarMark(x: .value("Gamma", row.shown), y: .value("Strike", row.k))
                        .foregroundStyle(row.raw >= 0 ? Theme.teal.opacity(0.9) : Theme.coral.opacity(0.9))
                        .annotation(position: .overlay, alignment: row.raw >= 0 ? .trailing : .leading) {
                            if row.outlier {
                                Text(Fmt.money(row.raw)).font(Theme.mono(9, .bold)).foregroundStyle(Theme.text1)
                            }
                        }
                }
                .chartScrubY($strike)
                .chartYAxis {
                    AxisMarks(position: .leading, values: strikeTicks) { value in
                        AxisValueLabel {
                            if let k = value.as(Double.self) { Text(Fmt.px(k, 0)).font(Theme.mono(10)) }
                        }
                        .foregroundStyle(Theme.text2)
                    }
                }
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Theme.hair)
                        AxisValueLabel {
                            if let number = value.as(Double.self) { Text(Fmt.money(number)).font(Theme.mono(9)) }
                        }
                        .foregroundStyle(Theme.text3)
                    }
                }
                .frame(height: max(220, CGFloat(plotted.count) * 16))
                .accessibilityIdentifier("chart-gex")
                Text(profileReadout).font(Theme.mono(11)).foregroundStyle(Theme.text2)
            }
        }
        .padding(14)
        .card(16)
        .onChange(of: strike) { _, _ in FeedbackEngine.shared.scrub() }
    }

    private var rows: [ChartRow] {
        let chart = !(store.cap?.chart.isEmpty ?? true) ? (store.cap?.chart ?? []) : (store.symbolState?.chart ?? [])
        guard let spot = store.displaySpot ?? store.cap?.spot else { return Array(chart.prefix(24)) }
        let lo = spot * (1 - Double(range) / 100)
        let hi = spot * (1 + Double(range) / 100)
        return chart.filter { $0.k >= lo && $0.k <= hi }.sorted { $0.k < $1.k }
    }

    private struct PlotBar: Identifiable {
        let k: Double
        let raw: Double
        let shown: Double
        let outlier: Bool
        var id: Double { k }
    }

    private var plotted: [PlotBar] {
        let raws = rows.map { useDA ? $0.daValue : $0.gexValue }
        let magnitudes = raws.map(abs).sorted()
        let anchor = magnitudes.isEmpty ? 1 : magnitudes[magnitudes.count / 2]
        let cap = max(anchor * 6, 1)
        return zip(rows, raws).map { row, raw in
            PlotBar(k: row.k, raw: raw, shown: min(max(raw, -cap), cap), outlier: abs(raw) > cap * 1.02)
        }
    }

    private var strikeTicks: [Double] {
        let step = max(1, plotted.count / 6)
        return stride(from: 0, to: plotted.count, by: step).map { plotted[$0].k }
    }

    private var profileReadout: String {
        guard let strike, let row = rows.min(by: { abs($0.k - strike) < abs($1.k - strike) }) else {
            return "Green is positive gamma. Red is negative. Drag a strike."
        }
        let from = store.displaySpot.map { Fmt.sgn(row.k - $0) + " pts" } ?? ""
        return "\(Fmt.px(row.k, 0)) \(from) · GEX \(Fmt.compact(row.gexValue)) · DAG \(Fmt.compact(row.daValue))"
    }
}

struct VolumeReadCard: View {
    @Environment(TerminalStore.self) private var store
    @State private var scrub: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("VOLUME").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
            if let vol = store.bars?.vol {
                HStack(spacing: 6) {
                    chip(vol.dayType.map { "\($0) day" } ?? "session")
                    if let rvol = vol.rvolCum { chip(String(format: "RVOL %.2f×", rvol), tint: rvol >= 2 ? Theme.teal : rvol < 1 ? Theme.amber : Theme.text2) }
                    if let five = vol.rvol5 { chip(String(format: "5m %.2f×", five)) }
                }
                Text(vwapLine(vol)).font(Theme.sans(12)).foregroundStyle(Theme.text2)
                if let poc = vol.poc { Text("POC \(Fmt.px(poc))").font(Theme.mono(12)).foregroundStyle(Theme.text2) }
                if let nodes = vol.hvn, !nodes.isEmpty {
                    Text("High-volume nodes \(nodes.map { Fmt.px($0) }.joined(separator: " · "))")
                        .font(Theme.sans(12)).foregroundStyle(Theme.text2)
                }
                if rvolPoints.count > 1 {
                    Chart(rvolPoints) { point in
                        LineMark(x: .value("Time", point.date), y: .value("RVOL", point.value))
                            .foregroundStyle(Theme.text2)
                        RuleMark(y: .value("2×", 2)).foregroundStyle(Theme.teal.opacity(0.45))
                        RuleMark(y: .value("1×", 1)).foregroundStyle(Theme.amber.opacity(0.45))
                    }
                    .chartScrubX($scrub)
                    .chartXAxis(.hidden)
                    .chartYAxis(.hidden)
                    .frame(height: 64)
                    Text(rvolReadout).font(Theme.sans(11)).foregroundStyle(Theme.text3)
                } else {
                    Text(cumLine(vol)).font(Theme.sans(12)).foregroundStyle(Theme.text3)
                }
            } else {
                Text("Volume read appears once this session's bars are published.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
        .padding(14)
        .card(16)
        .accessibilityIdentifier("volume-read")
        .onChange(of: scrub) { _, _ in FeedbackEngine.shared.scrub() }
    }

    private var rvolPoints: [VWAPPoint] {
        (store.bars?.rvol ?? []).compactMap { item in
            guard let value = item.value else { return nil }
            return VWAPPoint(t: item.t, value: value)
        }
    }

    private var rvolReadout: String {
        guard let scrub, let point = rvolPoints.min(by: { abs($0.date.timeIntervalSince(scrub)) < abs($1.date.timeIntervalSince(scrub)) }) else {
            let base = store.bars?.baselineN.map { "\($0)-session baseline" } ?? "same minute of prior sessions"
            return "Relative volume vs \(base). Above 2× is a trend day. Below 1× is chop."
        }
        return String(format: "%.2f× · %@", point.value, Fmt.etTime(point.t))
    }

    private func vwapLine(_ vol: VolRead) -> String {
        guard let vwap = vol.vwap else { return "VWAP —" }
        guard let spot = store.displaySpot else { return "VWAP \(Fmt.px(vwap))" }
        let side = spot >= vwap ? "above" : "below"
        return "\(side) VWAP \(Fmt.px(vwap)) · \(Fmt.sgn(spot - vwap)) pts"
    }

    private func cumLine(_ vol: VolRead) -> String {
        let shares = vol.cumV.map { "Cumulative volume \(Fmt.compact($0, 0))" } ?? "Relative volume publishes with the session baseline."
        let bars = vol.nBars.map { "\($0) bars" } ?? ""
        return [shares, bars].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func chip(_ text: String, tint: Color = Theme.text2) -> some View {
        Text(text).font(Theme.sans(11, .bold)).foregroundStyle(tint)
            .padding(.horizontal, 8).padding(.vertical, 4)
            .background(tint.opacity(0.12), in: Capsule())
    }
}

struct NodeHeatmap: View {
    @Environment(TerminalStore.self) private var store
    @State private var column: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NODE STRENGTH").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
            if let frame = frame, frame.times.count > 1, frame.strikes.count > 1 {
                HeatCanvas(frame: frame, column: column)
                    .frame(height: 220)
                    .accessibilityIdentifier("chart-heat")
                    .overlay {
                        GeometryReader { geo in
                            Color.clear.contentShape(Rectangle())
                                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                                    let plot = max(1, geo.size.width - 52)
                                    let ratio = min(1, max(0, (value.location.x - 44) / plot))
                                    let next = min(frame.times.count - 1, max(0, Int(ratio * CGFloat(frame.times.count))))
                                    if next != column {
                                        column = next
                                        FeedbackEngine.shared.scrub()
                                    }
                                })
                        }
                    }
                Text(heatReadout(frame)).font(Theme.mono(11)).foregroundStyle(Theme.text2)
                Text("Green is positive gamma, red is negative. Brighter is a stronger node. The gold line is spot.")
                    .font(Theme.sans(11)).foregroundStyle(Theme.text3)
            } else {
                Text("The heatmap fills in from the first captures of the session.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
        .padding(14)
        .card(16)
    }

    private var frame: HeatFrame? {
        if let heat = store.symbolState?.heat, heat.times.count > 1 {
            return HeatFrame(strikes: heat.strikes, times: heat.times, spots: heat.spot, values: heat.gex).windowed(around: store.displaySpot)
        }
        if let hist = store.hist, hist.cols.count > 1 {
            return HeatFrame(strikes: hist.strikes, times: hist.cols.map(\.t), spots: hist.cols.map(\.spot), values: hist.cols.map(\.g)).windowed(around: store.displaySpot)
        }
        if let heat = store.gmap?.heat, heat.times.count > 1 {
            return HeatFrame(strikes: heat.strikes, times: heat.times, spots: heat.spot, values: heat.gex).windowed(around: store.displaySpot)
        }
        return nil
    }

    private func heatReadout(_ frame: HeatFrame) -> String {
        guard let column, frame.times.indices.contains(column) else { return "Drag across the session." }
        let spot = frame.spots.indices.contains(column) ? frame.spots[column] : nil
        return "\(Fmt.etTime(frame.times[column])) · spot \(Fmt.px(spot))"
    }
}

struct NetGexTimeline: View {
    @Environment(TerminalStore.self) private var store
    @State private var windowMinutes = 0
    @State private var scrub: Date?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("NET GEX").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
                Spacer()
                HStack(spacing: 4) {
                    ForEach([(0, "All"), (120, "2h"), (60, "1h"), (30, "30m")], id: \.0) { item in
                        Button(item.1) { windowMinutes = item.0; FeedbackEngine.shared.selection() }
                            .font(Theme.sans(11, .bold))
                            .foregroundStyle(windowMinutes == item.0 ? NG2.goldInk : Theme.text2)
                            .padding(.horizontal, 7).padding(.vertical, 4)
                            .goldChip(windowMinutes == item.0)
                    }
                }
            }
            if points.count > 1 {
                let low = points.map(\.net).min() ?? 0
                let high = points.map(\.net).max() ?? 0
                let pad = max((high - low) * 0.2, abs(high) * 0.05, 1)
                Chart(points) { point in
                    AreaMark(x: .value("Time", point.date), yStart: .value("Base", low - pad), yEnd: .value("Net", point.net))
                        .foregroundStyle(Theme.coral.opacity(0.28))
                    LineMark(x: .value("Time", point.date), y: .value("Net", point.net))
                        .foregroundStyle(Theme.coral)
                }
                .chartYScale(domain: (low - pad)...(high + pad))
                .chartScrubX($scrub)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 3)) { value in
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(Fmt.etTime(Int64(date.timeIntervalSince1970 * 1000))).font(Theme.mono(9))
                            }
                        }
                        .foregroundStyle(Theme.text3)
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 3)) { value in
                        AxisGridLine().foregroundStyle(Theme.hair)
                        AxisValueLabel {
                            if let number = value.as(Double.self) { Text(Fmt.compact(number)).font(Theme.mono(9)) }
                        }
                        .foregroundStyle(Theme.text3)
                    }
                }
                .frame(height: 160)
                Text(timelineReadout)
                    .font(Theme.mono(11)).foregroundStyle(Theme.text2).lineLimit(2)
                    .accessibilityIdentifier("chart-timeline")
            } else {
                Text("The intraday GEX path appears after the first two captures of the session.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
        }
        .padding(14)
        .card(16)
        .onChange(of: scrub) { _, _ in FeedbackEngine.shared.scrub() }
    }

    private var points: [NetPoint] {
        let all = (store.symbolState?.timeline ?? []).compactMap { point -> NetPoint? in
            guard let net = point.net else { return nil }
            return NetPoint(t: point.t, net: net, spot: point.spot, flip: point.flip, call: point.cw, put: point.pw)
        }
        guard windowMinutes > 0, let last = all.last else { return all }
        let cutoff = last.t - Int64(windowMinutes) * 60_000
        let sliced = all.filter { $0.t >= cutoff }
        return sliced.count > 1 ? sliced : all
    }

    private var timelineReadout: String {
        guard let scrub, let point = points.min(by: { abs($0.date.timeIntervalSince(scrub)) < abs($1.date.timeIntervalSince(scrub)) }) else {
            return "Area is 0DTE net GEX. Drag for spot, flip, and walls at that capture."
        }
        return "\(Fmt.etTime(point.t)) · net \(Fmt.compact(point.net)) · spot \(Fmt.px(point.spot)) · flip \(Fmt.px(point.flip)) · C \(Fmt.px(point.call, 0)) · P \(Fmt.px(point.put, 0))"
    }
}

struct GammaKpiStrip: View {
    @Environment(TerminalStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    tile("REGIME", regimeValue, regimeNote)
                    tile("KING DRIFT", driftValue, driftNote)
                    tile("ATM IV", ivValue, atmNote, id: "atm-iv-source")
                    tile("EM 1σ", emValue, straddleNote)
                    tile("ATR 5m", Fmt.px(store.gmap?.atr5), "Regular-hours 5-minute bars")
                }
                .padding(.horizontal, 12)
            }
            Text(atmNote)
                .font(Theme.sans(12))
                .foregroundStyle(Theme.text2)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
                .accessibilityIdentifier("atm-iv-source")
        }
        .accessibilityIdentifier("gamma-kpis")
    }

    private var regimeValue: String {
        guard let regime = store.gmap?.flipRegime, let atr = regime.atr else { return "—" }
        return String(format: "%+.1f ATR", atr)
    }

    private var regimeNote: String { store.gmap?.flipRegime?.text ?? "Flip distance in ATR" }

    private var driftValue: String {
        guard let mig = store.gmap?.kingDrift?.mig else { return "—" }
        return Fmt.sgn(mig)
    }

    private var driftNote: String {
        guard let drift = store.gmap?.kingDrift else { return "Needs 15 minutes of captures" }
        return "\(Fmt.px(drift.knRef, 0)) → \(Fmt.px(drift.kn, 0)) · \(drift.rel ?? "drift")"
    }

    private var ivValue: String {
        guard let iv = store.gmap?.iv else { return "—" }
        return String(format: "%.1f%%", iv * 100)
    }

    private var atmNote: String {
        let source = store.gmap?.ivSrc ?? "Chain IV"
        if source.contains("0DTE") { return "0DTE ATM chain IV" }
        return source
    }

    private var emValue: String {
        guard let em = store.gmap?.em1sd else { return "—" }
        return "±\(Fmt.px(em))"
    }

    private var straddleNote: String {
        guard let straddle = store.gmap?.straddle else { return "1σ to the close" }
        return "Straddle ±\(Fmt.px(straddle))"
    }

    private func tile(_ title: String, _ value: String, _ note: String, id: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.sans(10, .bold)).tracking(0.6).foregroundStyle(Theme.text3)
            Text(value).font(Theme.mono(16, .semibold)).foregroundStyle(Theme.text1).lineLimit(1).minimumScaleFactor(0.7)
            Text(note).font(Theme.sans(11)).foregroundStyle(Theme.text2).lineLimit(3).fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 168, alignment: .leading)
        .padding(10)
        .card(14)
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(id ?? "kpi-\(title)")
        .accessibilityLabel("\(title) \(value). \(note)")
    }
}

struct BiasLogCard: View {
    @Environment(TerminalStore.self) private var store

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("PLAYBOOK BIAS").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
            Text(DeskWords.human(current)).font(Theme.sans(16, .semibold)).foregroundStyle(tone(current))
            Text(items.isEmpty ? "The watcher logs a bias read from the open. Changes appear here with the reason." : "\(items.count) change\(items.count == 1 ? "" : "s") this session.")
                .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            ForEach(Array(items.prefix(8).enumerated()), id: \.offset) { _, item in
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(item["et"]?.stringValue ?? Fmt.etTime(item["t"]?.doubleValue.map { Int64($0) })).font(Theme.mono(11)).foregroundStyle(Theme.goldPale)
                        Text(DeskWords.human(item["to"]?.stringValue)).font(Theme.sans(13, .semibold)).foregroundStyle(tone(item["to"]?.stringValue))
                    }
                    if let from = item["from"]?.stringValue, !from.isEmpty {
                        Text("from \(DeskWords.human(from))").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                    }
                    if let why = item["why"]?.stringValue, !why.isEmpty {
                        Text(DeskWords.clean(why)).font(Theme.sans(12)).foregroundStyle(Theme.text2)
                    }
                }
                .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .card(16)
        .accessibilityIdentifier("bias-log")
    }

    private var items: [[String: JSONValue]] {
        let raw = store.payload("playbook")?["live"]?["bias_logs"]?[store.symbol]?.arrayValue?.compactMap(\.object) ?? []
        return raw.sorted { ($0["t"]?.doubleValue ?? 0) > ($1["t"]?.doubleValue ?? 0) }
    }

    private var current: String { DeskWords.human(items.first?["to"]?.stringValue).isEmpty ? "No read yet" : DeskWords.human(items.first?["to"]?.stringValue) }

    private func tone(_ text: String?) -> Color {
        let value = (text ?? "").lowercased()
        if value.contains("neg") { return Theme.coral }
        if value.contains("pos") { return Theme.teal }
        return Theme.text1
    }
}

private struct Candle: Identifiable {
    let t: Int64
    var o: Double
    var h: Double
    var l: Double
    var c: Double
    var v: Double
    var id: Int64 { t }
    var date: Date { Date(timeIntervalSince1970: Double(t) / 1000) }

    static func aggregate(_ bars: [Bar], minutes: Int, live: Double?) -> [Candle] {
        let span = Int64(max(1, minutes)) * 60_000
        var out: [Candle] = []
        for bar in bars {
            let bucket = minutes <= 1 ? bar.t : (bar.t / span) * span
            if var last = out.last, last.t == bucket {
                last.h = max(last.h, bar.h)
                last.l = min(last.l, bar.l)
                last.c = bar.c
                last.v += bar.v
                out[out.count - 1] = last
            } else {
                out.append(Candle(t: bucket, o: bar.o, h: bar.h, l: bar.l, c: bar.c, v: bar.v))
            }
        }
        guard let live, var last = out.last else { return out }
        let now = Int64(Date().timeIntervalSince1970 * 1000)
        let bucket = (now / span) * span
        if last.t == bucket {
            last.h = max(last.h, live)
            last.l = min(last.l, live)
            last.c = live
            out[out.count - 1] = last
        } else if bucket > last.t, bucket - last.t <= span {
            out.append(Candle(t: bucket, o: last.c, h: max(last.c, live), l: min(last.c, live), c: live, v: 0))
        }
        return out
    }
}

private struct VWAPPoint: Identifiable {
    let t: Int64
    let value: Double
    var id: Int64 { t }
    var date: Date { Date(timeIntervalSince1970: Double(t) / 1000) }
}

private struct PriceLevel: Identifiable {
    let name: String
    let price: Double
    let color: Color
    let dashed: Bool
    var id: String { name }
}

private struct NetPoint: Identifiable {
    let t: Int64
    let net: Double
    let spot: Double?
    let flip: Double?
    let call: Double?
    let put: Double?
    var id: Int64 { t }
    var date: Date { Date(timeIntervalSince1970: Double(t) / 1000) }
}

struct HeatFrame {
    var strikes: [Double]
    var times: [Int64]
    var spots: [Double?]
    var values: [[Double?]]

    func windowed(around spot: Double?) -> HeatFrame {
        var times = times
        var spots = spots
        var values = values
        if times.count > 72 {
            let step = max(1, times.count / 72)
            times = stride(from: 0, to: times.count, by: step).map { times[$0] }
            spots = stride(from: 0, to: spots.count, by: step).map { spots[$0] }
            values = stride(from: 0, to: values.count, by: step).map { values[$0] }
        }
        guard strikes.count > 48 else { return HeatFrame(strikes: strikes, times: times, spots: spots, values: values) }
        let center = spot ?? strikes[strikes.count / 2]
        let ranked = strikes.enumerated().sorted { abs($0.element - center) < abs($1.element - center) }
        let keep = Set(ranked.prefix(48).map(\.offset))
        let indexes = strikes.indices.filter { keep.contains($0) }
        return HeatFrame(
            strikes: indexes.map { strikes[$0] },
            times: times,
            spots: spots,
            values: values.map { row in indexes.map { $0 < row.count ? row[$0] : nil } }
        )
    }
}

private extension View {
    @ViewBuilder func goldChip(_ on: Bool) -> some View {
        if on { self.background(NG2.brushed, in: Capsule()) } else { self }
    }
}

private struct HeatCanvas: View {
    var frame: HeatFrame
    var column: Int?

    var body: some View {
        Canvas { context, size in
            let padL: CGFloat = 44
            let padB: CGFloat = 16
            let padT: CGFloat = 6
            let plot = CGRect(x: padL, y: padT, width: max(1, size.width - padL - 8), height: max(1, size.height - padT - padB))
            let nT = max(frame.times.count, 1)
            let nK = max(frame.strikes.count, 1)
            let cellW = plot.width / CGFloat(nT)
            let cellH = plot.height / CGFloat(nK)
            var magnitudes: [Double] = []
            for row in frame.values {
                for value in row {
                    if let value { magnitudes.append(abs(value)) }
                }
            }
            magnitudes.sort()
            let scale = magnitudes.isEmpty ? 1 : max(magnitudes[min(magnitudes.count - 1, Int(Double(magnitudes.count) * 0.985))], 0.01)
            for (timeIndex, row) in frame.values.enumerated() {
                for (strikeIndex, value) in row.enumerated() where strikeIndex < nK {
                    guard let value else { continue }
                    let strength = min(1, pow(abs(value) / scale, 0.8))
                    if strength < 0.04 { continue }
                    let color = (value >= 0 ? Theme.teal : Theme.coral).opacity(0.08 + strength * 0.78)
                    let rect = CGRect(
                        x: plot.minX + CGFloat(timeIndex) * cellW,
                        y: plot.maxY - CGFloat(strikeIndex + 1) * cellH,
                        width: max(1, cellW - 0.4),
                        height: max(1, cellH - 0.4)
                    )
                    context.fill(Path(roundedRect: rect, cornerRadius: 1), with: .color(color))
                }
            }
            var path = Path()
            var drawing = false
            for (index, spot) in frame.spots.enumerated() {
                guard let spot, let y = yPosition(spot, plot: plot, cellH: cellH) else { drawing = false; continue }
                let x = plot.minX + (CGFloat(index) + 0.5) * cellW
                if drawing { path.addLine(to: CGPoint(x: x, y: y)) } else { path.move(to: CGPoint(x: x, y: y)); drawing = true }
            }
            context.stroke(path, with: .color(Theme.goldPale), lineWidth: 1.5)
            if let column, frame.times.indices.contains(column) {
                let x = plot.minX + CGFloat(column) * cellW
                var marker = Path()
                marker.move(to: CGPoint(x: x, y: plot.minY))
                marker.addLine(to: CGPoint(x: x, y: plot.maxY))
                context.stroke(marker, with: .color(Theme.gold.opacity(0.8)), lineWidth: 1)
            }
            let labelStep = max(1, nK / 5)
            for index in stride(from: 0, to: frame.strikes.count, by: labelStep) {
                let y = plot.maxY - (CGFloat(index) + 0.5) * cellH
                let text = Text(Fmt.px(frame.strikes[index], 0)).font(Theme.mono(9)).foregroundStyle(Theme.text3)
                context.draw(text, at: CGPoint(x: padL - 6, y: y), anchor: .trailing)
            }
        }
    }

    private func yPosition(_ price: Double, plot: CGRect, cellH: CGFloat) -> CGFloat? {
        guard let nearest = frame.strikes.enumerated().min(by: { abs($0.element - price) < abs($1.element - price) }) else { return nil }
        return plot.maxY - (CGFloat(nearest.offset) + 0.5) * cellH
    }
}
