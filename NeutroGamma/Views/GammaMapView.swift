import SwiftUI

struct GammaMapView: View {
    @Environment(TerminalStore.self) private var store
    @State private var scrubStrike: Double?
    @State private var levelMenu: Double?
    @State private var showTouch = false

    var body: some View {
        VStack(spacing: 0) {
            FeedStatusCard().padding(.horizontal, 12).padding(.top, 8)
            GammaKpiStrip().padding(.top, 6)
            header
            if store.ladder?.availability == .overnightMissingMap {
                placeholder("This overnight payload has no 0DTE map. The stored record is missing z and gamma_scope, so the ladder stays empty.")
            } else if (store.ladder?.rows.isEmpty ?? true) {
                placeholder("Waiting for a 0DTE capture for \(store.symbol).")
            } else {
                ladder
            }
            if store.replay.count > 1 { replayBar }
        }
        .sheet(isPresented: $showTouch) { touchSheet }
        .confirmationDialog("Level", isPresented: Binding(get: { levelMenu != nil }, set: { if !$0 { levelMenu = nil } }), titleVisibility: .visible) {
            Button("Copy level summary") { store.copyLevelSummary() }
            Button("Risk / Reward") {
                if let strike = levelMenu { store.rrStrike = strike }
            }
            Button("Cancel", role: .cancel) {}
        }
        .overlay(alignment: .bottomTrailing) {
            if store.ladder?.availability == .ready {
                Button { store.pendingScroll = "spot" } label: {
                    Label("Snap to Spot", systemImage: "scope")
                        .font(Theme.sans(12.5, .semibold))
                        .padding(.horizontal, 12)
                        .frame(height: 36)
                        .foregroundStyle(Theme.sky)
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(Theme.sky.opacity(0.35), lineWidth: 0.5))
                }
                .buttonStyle(.plain)
                .padding(.trailing, 16)
                .padding(.bottom, store.replay.count > 1 ? 64 : 16)
            }
        }
    }

    @Environment(\.dynamicTypeSize) private var typeSize

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            let pills = HStack(spacing: 6) {
                keyPill("SPOT", Fmt.px(store.displaySpot), id: "spot", tint: .white, subtitle: spotChange)
                keyPill("FLIP", store.quotedFlip.primaryText, id: "flip", tint: Theme.text1, tag: store.quotedFlip.sourceTag)
                if let call = store.ladder?.callWall {
                    keyPill("CALL", "\(Fmt.px(call, 0)) C", id: "k\(call)", tint: Theme.sky)
                }
                if let king = store.ladder?.king {
                    keyPill("KING", "\(Fmt.px(king, 0)) KF", id: "k\(king)", tint: Theme.amber)
                }
            }
            if typeSize >= .xxxLarge {
                VStack(alignment: .leading, spacing: 6) { pills }
            } else {
                pills
            }
            HStack {
                Button("Touch odds") { showTouch = true }
                    .font(Theme.sans(12, .semibold))
                    .foregroundStyle(Theme.goldPale)
                Spacer()
                Text(store.captureLabel).font(Theme.mono(10)).foregroundStyle(Theme.text3)
            }
            if let scrubStrike { scrubBanner(scrubStrike) }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Theme.canvas.opacity(0.94))
    }

    private var spotChange: String? {
        guard let points = store.dayChange.points else { return nil }
        return Fmt.sgn(points)
    }

    private func metricButton(_ title: String, on: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(Theme.sans(12, .semibold))
                .foregroundStyle(on ? NG2.goldInk : Theme.text2)
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background { if on { Capsule().fill(NG2.brushed) } }
        }
        .buttonStyle(.plain)
    }

    private var columnHeader: some View {
        HStack(spacing: 0) {
            Menu {
                Button("ALL") { store.keyLevelsOnly = false }
                Button("KEY") { store.keyLevelsOnly = true }
                Button(store.distanceMode ? "RAW" : "Δ FROM SPOT") { store.setDistance(!store.distanceMode) }
                Button("±1%") { store.setLadderRange(0.01) }
                Button("±2%") { store.setLadderRange(0.02) }
                Button("±3%") { store.setLadderRange(0.03) }
            } label: {
                Text(store.keyLevelsOnly ? "KEY" : "ALL")
                    .font(Theme.sans(10, .bold))
                    .foregroundStyle(Theme.text1)
                    .frame(width: 44, height: 22)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 6))
            }
            Text(store.distanceMode ? "Δ SPOT" : "STRIKE").frame(width: 52, alignment: .leading)
            Text("NET GEX · Δ").frame(maxWidth: .infinity, alignment: .leading)
            Text("DAG · Δ").frame(width: 88, alignment: .trailing)
            Text("TOUCH").frame(width: 48, alignment: .trailing)
            if let em = store.emStraddle {
                VStack(alignment: .trailing, spacing: 1) {
                    Text(ExpectedMove.chip(em, example: store.emIsExample)).font(Theme.mono(8, .heavy)).foregroundStyle(NG.em).lineLimit(1)
                    if store.emIsExample {
                        Text("3:59 PM 722C+722P").font(Theme.mono(7, .semibold)).foregroundStyle(NG.em.opacity(0.8)).lineLimit(1)
                    }
                }
                .accessibilityLabel(store.emIsExample ? "\(ExpectedMove.chip(em, example: true)), \(ExpectedMove.exampleSource)" : ExpectedMove.chip(em))
            }
        }
        .font(Theme.sans(9.5, .bold))
        .foregroundStyle(Theme.text3)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .fixedSize(horizontal: false, vertical: true)
        .background(Theme.canvas)
        .accessibilityIdentifier("gamma-columns")
    }

    private var firstStrikeID: String? {
        items.first { if case .strike = $0 { return true } else { return false } }?.id
    }

    private var lastStrikeID: String? {
        items.last { if case .strike = $0 { return true } else { return false } }?.id
    }

    private var ladder: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                metricButton("Net gamma", on: !store.showDeltaAdjustedBars) { store.showDeltaAdjustedBars = false }
                metricButton("Delta-adjusted", on: store.showDeltaAdjustedBars) { store.showDeltaAdjustedBars = true }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 2)
            Text(store.showDeltaAdjustedBars ? "Bar color follows DAG" : "Bar color follows net gamma")
                .font(Theme.sans(11))
                .foregroundStyle(Theme.text3)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 12)
                .padding(.bottom, 6)
                .accessibilityIdentifier("ladder-bar-legend")
            columnHeader
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: 1) {
                        Color.clear
                            .frame(height: 8)
                            .id("ladder-top")
                            .accessibilityHidden(true)
                        ForEach(items) { item in
                            row(item).id(item.id)
                        }
                    }
                    .padding(.horizontal, 8)
                    .coordinateSpace(name: "ladder")
                }
                .clipped()
                .clearsDock()
                .accessibilityIdentifier("gamma-ladder")
                .refreshable { await store.forceRefresh() }
                .task(id: store.ladder?.rows.count ?? 0) {
                    await Task.yield()
                    alignLadder(proxy)
                }
                .onChange(of: store.pendingScroll) { _, id in
                    guard let id else { return }
                    withAnimation(.spring(duration: 0.25)) { proxy.scrollTo(id, anchor: .center) }
                    store.pendingScroll = nil
                }
                .gesture(scrubGesture)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func alignLadder(_ proxy: ScrollViewProxy) {
        let rows = store.ladder?.rows ?? []
        guard !rows.isEmpty else { return }
        // Scroll only after the strike ids exist. A LazyVStack scroll-to-King
        // before those rows were built parked the viewport on empty space.
        if let king = store.ladder?.king, rows.contains(where: { abs($0.strike - king) < 0.01 }) {
            proxy.scrollTo("k\(king)", anchor: UnitPoint(x: 0.5, y: 0.22))
        } else {
            proxy.scrollTo("ladder-top", anchor: .top)
        }
    }

    private var replayKingLabel: String {
        guard let when = store.viewingHistory ? store.activeFrame?.capturedAt : store.gmap?.trail.last?.t else { return "" }
        guard let point = store.gmap?.trail.min(by: { abs($0.t - when) < abs($1.t - when) }), let king = point.king else { return "" }
        return "king \(Fmt.px(king, 0))"
    }

    private var replayFlipLabel: String {
        let flip = store.viewingHistory ? store.activeFrame?.flip : store.quotedFlip.primary
        guard let flip else { return "flip —" }
        let src = store.viewingHistory ? store.activeFrame?.flipSrc : store.quotedFlip.sourceTag
        return src.map { "flip \(Fmt.px(flip)) \($0)" } ?? "flip \(Fmt.px(flip))"
    }

    private var replayBar: some View {
        HStack(spacing: 8) {
            Text(replayKingLabel)
                .font(Theme.mono(10, .semibold))
                .foregroundStyle(Theme.amber)
            Text(replayFlipLabel)
                .font(Theme.mono(10, .semibold))
                .foregroundStyle(Theme.text3)
            Text(store.viewingHistory ? (store.activeFrame?.label ?? "Replay") : "NOW")
                .font(Theme.mono(10, .bold))
                .foregroundStyle(store.viewingHistory ? Theme.amber : Theme.emerald)
                .frame(width: 78, alignment: .leading)
            Slider(
                value: Binding(get: { Double(store.replayIndex) }, set: { store.scrubReplay(to: Int($0.rounded())) }),
                in: 0...Double(max(store.replay.count - 1, 0)),
                step: 1
            )
            .tint(Theme.sky)
            Button("Now") { store.scrubReplay(to: store.replay.count - 1) }
                .font(Theme.sans(12, .semibold))
                .foregroundStyle(Theme.sky)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
    }

    private var items: [LadderItem] {
        let rows = visibleRows
        let spot = store.displaySpot ?? 0
        let flip = store.viewingHistory ? store.activeFrame?.flip : store.quotedFlip.primary
        let em = store.viewingHistory ? nil : store.emStraddle
        var output: [LadderItem] = []
        var spotDone = false
        var flipDone = flip == nil || (spot != 0 && abs((flip ?? 0) / spot - 1) > 0.04)
        var hiDone = em == nil
        var loDone = em == nil
        let hi = em.map { spot + $0 } ?? 0
        let lo = em.map { spot - $0 } ?? 0
        for row in rows {
            if !flipDone, let flip, flip > row.strike {
                output.append(.flip(flip)); flipDone = true
            }
            if !hiDone, hi > row.strike {
                output.append(.em(hi, "EM HIGH")); hiDone = true
            }
            if !spotDone, spot > row.strike {
                output.append(.spot(spot)); spotDone = true
            }
            if !loDone, lo > row.strike {
                output.append(.em(lo, "EM LOW")); loDone = true
            }
            output.append(.strike(row))
        }
        if !flipDone, let flip { output.append(.flip(flip)) }
        if !spotDone { output.append(.spot(spot)) }
        return output
    }

    private var visibleRows: [GammaStrikeRow] {
        let rows = store.ladder?.rows ?? []
        guard store.keyLevelsOnly else { return rows }
        let sum = rows.reduce(0.0) { $0 + abs($1.gex ?? 0) }
        let spot = store.displaySpot ?? 0
        return rows.filter { row in
            let magnitude = abs(row.gex ?? 0)
            if magnitude >= 0.04 * max(sum, 1) { return true }
            if !row.badges.isEmpty { return true }
            if abs(row.strike - spot) <= 1.6 { return true }
            if row.gexChange?.kind == .new || row.gexChange?.kind == .flip { return true }
            if row.strike == store.ladder?.callWall || row.strike == store.ladder?.king { return true }
            return false
        }
    }

    private var maxAbs: Double {
        max(visibleRows.map { abs(store.showDeltaAdjustedBars ? ($0.da ?? 0) : ($0.gex ?? 0)) }.max() ?? 1, 1)
    }

    @ViewBuilder private func row(_ item: LadderItem) -> some View {
        switch item {
        case .spot(let spot):
            ZStack(alignment: .leading) {
                Rectangle().fill(Theme.goldPale).frame(height: 1.5).shadow(color: Theme.gold.opacity(0.55), radius: 6)
                Text("▶ \(Fmt.px(spot))")
                    .font(Theme.mono(12, .heavy))
                    .foregroundStyle(NG2.goldInk)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(NG2.brushed, in: Capsule())
                    .padding(.leading, 6)
            }
            .frame(height: 24)
            .accessibilityIdentifier("ladder-spot")
            .accessibilityLabel("Spot \(Fmt.px(spot))")
        case .flip(let flip):
            ZStack(alignment: .leading) {
                Rectangle().stroke(Theme.text3, style: StrokeStyle(lineWidth: 1, dash: [4, 4])).frame(height: 1)
                HStack(spacing: 4) {
                    Text("Flip \(Fmt.px(flip))")
                    if let tag = store.quotedFlip.sourceTag, !store.viewingHistory {
                        Text(tag).font(Theme.sans(8.5, .semibold)).foregroundStyle(Theme.text3)
                    } else if store.viewingHistory, let tag = store.activeFrame?.flipSrc {
                        Text(tag).font(Theme.sans(8.5, .semibold)).foregroundStyle(Theme.text3)
                    }
                }
                    .font(Theme.mono(11.5, .semibold))
                    .foregroundStyle(Theme.text1)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(NG.flipPill, in: Capsule())
                    .overlay(Capsule().stroke(NG.hair2, lineWidth: 0.5))
                    .padding(.leading, 6)
            }
            .frame(height: 24)
        case .em(let level, let name):
            HStack {
                Text("\(name) \(Fmt.px(level))\(store.emIsExample ? " EXAMPLE" : "")")
                    .font(Theme.mono(10, .bold))
                    .foregroundStyle(NG.em)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 2)
                    .background(Theme.amber.opacity(0.12), in: Capsule())
                Spacer()
            }
            .frame(height: 20)
        case .strike(let row):
            StrikeRowView(row: row, maxAbs: maxAbs, scrubbed: scrubStrike == row.strike, edgeID: item.id == firstStrikeID ? "ladder-first" : item.id == lastStrikeID ? "ladder-last" : nil, kingID: row.badges.contains(.king))
                .onTapGesture {
                    guard !store.viewingHistory else { store.banner = "Replay: back to live to inspect a strike"; return }
                    scrubStrike = nil
                    store.inspectedStrike = row.strike
                }
        }
    }

    private func keyPill(_ title: String, _ value: String, id: String, tint: Color, tag: String? = nil, subtitle: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title).font(Theme.sans(9, .bold)).tracking(0.6).foregroundStyle(Theme.text3)
            Text(value).font(Theme.mono(13, .semibold)).foregroundStyle(tint).lineLimit(1).minimumScaleFactor(0.8)
            if let subtitle {
                Text(subtitle).font(Theme.mono(11, .semibold)).foregroundStyle(subtitle.hasPrefix("-") || subtitle.hasPrefix("−") ? Theme.coral : Theme.emerald).lineLimit(1).minimumScaleFactor(0.8)
            }
            if let tag {
                Text(tag).font(Theme.sans(8.5)).foregroundStyle(Theme.text3).lineLimit(1)
                    .padding(.horizontal, 4)
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.hair, lineWidth: 0.5))
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hair, lineWidth: 0.5))
        .onTapGesture { store.pendingScroll = id }
        .onLongPressGesture(minimumDuration: 0.5) {
            if title == "KING" { levelMenu = store.ladder?.king }
            else if title == "CALL" { levelMenu = store.ladder?.callWall }
            else { store.copyLevelSummary() }
        }
    }

    private func scrubBanner(_ strike: Double) -> some View {
        let spot = store.displaySpot ?? 0
        let delta = strike - spot
        let pct = spot == 0 ? 0 : delta / spot * 100
        let name = strike == store.ladder?.king ? " KF" : (strike == store.ladder?.callWall ? " C" : "")
        return Text("\(Fmt.sgn(delta)) pts / \(Fmt.sgn(pct))% to \(Fmt.px(strike, 0))\(name)")
            .font(Theme.mono(11.5, .semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(Theme.hair, lineWidth: 0.5))
    }

    private var scrubGesture: some Gesture {
        LongPressGesture(minimumDuration: 0.35)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .named("ladder")))
            .onChanged { value in
                guard case .second(true, let drag) = value, let drag else { return }
                let rows = visibleRows
                guard !rows.isEmpty else { return }
                let height: CGFloat = 52
                let index = min(rows.count - 1, max(0, Int(drag.location.y / height)))
                let strike = rows[index].strike
                if scrubStrike != strike {
                    scrubStrike = strike
                    FeedbackEngine.shared.scrub()
                }
            }
            .onEnded { _ in scrubStrike = nil }
    }

    private func placeholder(_ text: String) -> some View {
        VStack(spacing: 10) {
            Text(text).font(Theme.sans(14)).foregroundStyle(Theme.text2).multilineTextAlignment(.center)
            Text(GEXUnits.caption).font(Theme.sans(11)).foregroundStyle(Theme.text3).multilineTextAlignment(.center)
        }
        .padding(28)
        .frame(maxHeight: .infinity)
    }

    private var ladderLines: [String] {
        guard let text = store.gmap?.ladder?.text, !text.isEmpty else { return [] }
        return text.split(separator: " · ").map { String($0) }
    }

    private var touchLines: [TouchLine] {
        (store.gmap?.touch ?? []).enumerated().map { index, row in
            TouchLine(id: index, name: row.name?.capitalized ?? "Level", price: Fmt.px(row.level, 0), touch: percent(row.touch, "touch"), close: percent(row.closeBeyond, "close"))
        }
    }

    private func percent(_ value: Double?, _ label: String) -> String {
        guard let value else { return "—" }
        return "\(Int((value * 100).rounded()))% \(label)"
    }

    private var touchSheet: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    touchIntro
                    ForEach(touchLines) { row in
                        HStack {
                            Text(row.name).font(Theme.sans(13, .semibold)).foregroundStyle(Theme.text1).frame(width: 72, alignment: .leading)
                            Text(row.price).font(Theme.mono(13)).foregroundStyle(Theme.text2)
                            Spacer()
                            Text(row.touch).font(Theme.mono(12)).foregroundStyle(Theme.goldPale)
                            Text(row.close).font(Theme.mono(12)).foregroundStyle(Theme.text3)
                        }
                    }
                    Text("Touch is the chance price reaches the level by the close. Close is the chance it finishes beyond it. Display only.")
                        .font(Theme.sans(12)).foregroundStyle(Theme.text3)
                }
                .padding(16)
            }
            .background(Theme.canvas)
            .navigationTitle("Levels")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Done") { showTouch = false } } }
        }
        .presentationDetents([.medium, .large])
    }

    @ViewBuilder private var touchIntro: some View {
        if !ladderLines.isEmpty {
            Text("IF / THEN").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3)
            ForEach(ladderLines, id: \.self) { line in
                Text(line).font(Theme.mono(13)).foregroundStyle(Theme.text1)
            }
        }
        if let strike = store.gmap?.gate?.k {
            Text("Gate \(Fmt.px(strike, 0)) is the first large node between price and the King.")
                .font(Theme.sans(12)).foregroundStyle(Theme.text2)
        }
        Text("TOUCH BY THE CLOSE").font(Theme.sans(11, .bold)).tracking(0.8).foregroundStyle(Theme.text3).padding(.top, 8)
        if touchLines.isEmpty {
            Text("Touch odds publish with the gamma map.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
        }
    }
}

enum LadderItem: Identifiable {
    case strike(GammaStrikeRow)
    case spot(Double)
    case flip(Double)
    case em(Double, String)

    var id: String {
        switch self {
        case .strike(let row): return "k\(row.strike)"
        case .spot: return "spot"
        case .flip: return "flip"
        case .em(_, let name): return name
        }
    }
}

struct StrikeRowView: View {
    @Environment(TerminalStore.self) private var store
    var row: GammaStrikeRow
    var maxAbs: Double
    var scrubbed: Bool
    var edgeID: String? = nil
    var kingID: Bool = false

    var body: some View {
        let positive = LadderBarSign.isPositive(net: row.gex, deltaAdjusted: row.da, modeIsDeltaAdjusted: store.showDeltaAdjustedBars)
        let gex = store.showDeltaAdjustedBars ? (row.da ?? 0) : (row.gex ?? 0)
        let netPositive = (row.gex ?? 0) >= 0
        let fraction = store.barScale.fraction(absValue: abs(gex), maxAbs: maxAbs)
        let alpha = positive ? 0.15 + 0.13 * fraction : 0.15 + 0.17 * fraction
            let isKing = isKingFlag
            let isCall = row.strike == store.ladder?.callWall || row.badges.contains(.ceiling)
        ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill((positive ? Theme.sky : Theme.crimson).opacity(alpha))
                .frame(maxWidth: .infinity, alignment: .leading)
                .scaleEffect(x: max(fraction, 0.02), y: 1, anchor: .leading)
            HStack(spacing: 0) {
                strikeLabel(isKing: isKing, isCall: isCall)
                    .frame(width: 96, alignment: .leading)
                VStack(alignment: .leading, spacing: 1) {
                    Text(Fmt.cg(row.gex))
                        .font(Theme.mono(15, .bold))
                        .foregroundStyle(isKing ? NG.crimson : (isCall ? NG.sky : (netPositive ? NG.posNum : NG.negNum)))
                    deltaLine(row.gexChange)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .trailing, spacing: 1) {
                    Text(Fmt.cg(row.da)).font(Theme.mono(13, .semibold)).foregroundStyle((row.da ?? 0) < 0 ? NG.negNum : NG.posNum)
                    deltaLine(row.daChange)
                }
                .frame(width: 100, alignment: .trailing)
                Text(row.touchText)
                    .font(Theme.mono(13))
                    .foregroundStyle(Theme.text1.opacity(0.45 + 0.55 * (row.touchProbability ?? 0)))
                    .frame(width: 44, alignment: .trailing)
            }
            .padding(.horizontal, 6)
            if isKing || isCall {
                RoundedRectangle(cornerRadius: 1).fill(isKing ? Theme.crimson : Theme.sky).frame(width: 3).padding(.vertical, 8)
            }
        }
        .frame(height: 34)
        .background(scrubbed ? Color.white.opacity(0.07) : Color.clear, in: RoundedRectangle(cornerRadius: 8))
        .modifier(LevelCopyGesture(enabled: isKingFlag || isCallWall) { store.copyLevelSummary() })
        .accessibilityElement(children: .ignore)
        .accessibilityIdentifier(kingID ? "ladder-king" : (edgeID ?? "strike-\(row.strikeText)"))
        .accessibilityLabel(accessibilityName)
    }

    private var isCallWall: Bool {
        if let call = store.ladder?.callWall, abs(call - row.strike) < 0.01 { return true }
        return false
    }

    private var isPutWall: Bool {
        if let put = store.ladder?.putWall, abs(put - row.strike) < 0.01 { return true }
        return false
    }

    private var accessibilityName: String {
        let badge = StrikeCallout.title(isKing: isKingFlag, isPutWall: isPutWall, codes: row.badgeText) ?? row.badgeText
        return "Strike \(row.strikeText) \(badge) net \(Fmt.cg(row.gex)) dag \(Fmt.cg(row.da)) touch \(row.touchText)"
    }

    private var isKingFlag: Bool { row.badges.contains(.king) }

    @ViewBuilder private func strikeLabel(isKing: Bool, isCall: Bool) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            if isKing && isPutWall {
                Text(row.strikeText)
                    .font(Theme.mono(15, .bold))
                    .foregroundStyle(Theme.amber)
                Text("KING · PUT WALL · KF")
                    .font(Theme.sans(8, .heavy))
                    .foregroundStyle(Theme.amber)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            } else if isKing {
                Text("\(row.strikeText) \(row.badgeText.isEmpty ? "K" : row.badgeText)")
                    .font(Theme.mono(13, .bold))
                    .foregroundStyle(Theme.amber)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Theme.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
            } else if isCall {
                HStack(spacing: 4) {
                    Text(row.strikeText).font(Theme.mono(15, .semibold)).foregroundStyle(Theme.text1)
                    Text("C").font(Theme.mono(10, .heavy)).foregroundStyle(Theme.sky)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Theme.sky.opacity(0.18), in: RoundedRectangle(cornerRadius: 4))
                }
            } else {
                HStack(spacing: 4) {
                    Text(row.strikeText).font(Theme.mono(15, .semibold)).foregroundStyle(Theme.text2)
                    if !row.badgeText.isEmpty {
                        Text(row.badgeText).font(Theme.mono(10, .bold)).foregroundStyle(Theme.text3)
                    }
                }
            }
            if store.distanceMode, let spot = store.displaySpot, spot != 0 {
                let delta = row.strike - spot
                Text("\(Fmt.sgn(delta)) · \(Fmt.sgn(delta / spot * 100))%")
                    .font(Theme.mono(10))
                    .foregroundStyle(Theme.text3)
            }
        }
    }

    @ViewBuilder private func deltaLine(_ change: GammaChange?) -> some View {
        if let change {
            switch change.kind {
            case .new:
                HStack(spacing: 4) {
                    Text("NEW").font(Theme.sans(9, .heavy)).foregroundStyle(.white)
                        .padding(.horizontal, 4).padding(.vertical, 1)
                        .background(Theme.fresh, in: Capsule())
                    Text(change.usdText).font(Theme.mono(11)).foregroundStyle(NG.newText)
                }
            case .flip:
                Text("⇄ flip \(change.usdText)").font(Theme.mono(11)).foregroundStyle(NG.flipAmber)
            case .up:
                Text("\(change.pctText) \(change.usdText)").font(Theme.mono(11)).foregroundStyle(Theme.emerald)
            case .down:
                Text("\(change.pctText) \(change.usdText)").font(Theme.mono(11)).foregroundStyle(Theme.coral)
            case .flat:
                Text(change.pctText).font(Theme.mono(11)).foregroundStyle(Theme.text3)
            }
        } else {
            Text("·").font(Theme.mono(11)).foregroundStyle(Theme.text3)
        }
    }
}

private struct TouchLine: Identifiable {
    let id: Int
    let name: String
    let price: String
    let touch: String
    let close: String
}

private struct LevelCopyGesture: ViewModifier {
    var enabled: Bool
    var action: () -> Void
    @ViewBuilder func body(content: Content) -> some View {
        if enabled {
            content.highPriorityGesture(LongPressGesture(minimumDuration: 0.5).onEnded { _ in action() })
        } else {
            content
        }
    }
}
