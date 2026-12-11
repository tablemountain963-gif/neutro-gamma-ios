import SwiftUI
import UIKit

struct RootView: View {
    @Environment(TerminalStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            if store.page.showsSymbolPicker { TickerBar() }
            Group {
                switch store.page {
                case .dock(.gamma): GammaMapView()
                case .dock(.live): LiveMapView()
                case .dock(.signals): SignalsView()
                case .dock(.trades): TradesView()
                case .moreList: MoreListView()
                case .module(let module): ModuleView(module: module)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            GlassDock()
        }
        .background(Theme.canvas)
        .safeAreaInset(edge: .top, spacing: 0) {
            if let banner = store.banner, !banner.isEmpty {
                Text(banner)
                    .font(Theme.sans(12, .semibold))
                    .foregroundStyle(Theme.text1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Theme.card)
                    .accessibilityIdentifier("banner")
            }
        }
        .task(id: store.pollToken) { await store.pollLoop() }
        .onChange(of: store.page) { _, _ in
            Task { await store.pageChanged() }
        }
        .onChange(of: scenePhase) { _, phase in
            store.foreground = phase == .active
            UIApplication.shared.isIdleTimerDisabled = phase == .active
        }
        .sheet(isPresented: bind(\.showSettings)) { SettingsView() }
        .sheet(isPresented: bind(\.showLogin)) { LoginView() }
        .sheet(isPresented: bind(\.showFeeds)) { FeedDiagnostics() }
        .sheet(isPresented: Binding(get: { store.inspectedStrike != nil }, set: { if !$0 { store.inspectedStrike = nil } })) {
            if let strike = store.inspectedStrike {
                StrikeInspectSheet(strike: strike)
                    .presentationDetents([.height(478), .height(880)])
                    .presentationDragIndicator(.visible)
            }
        }
        .sheet(isPresented: Binding(get: { store.rrStrike != nil }, set: { if !$0 { store.rrStrike = nil } })) {
            if let strike = store.rrStrike { RiskRewardSheet(strike: strike) }
        }
    }

    private func bind(_ keyPath: ReferenceWritableKeyPath<TerminalStore, Bool>) -> Binding<Bool> {
        Binding(get: { store[keyPath: keyPath] }, set: { store[keyPath: keyPath] = $0 })
    }
}

struct StatusBar: View {
    @Environment(TerminalStore.self) private var store
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 8) {
            Text("NEUTRO")
                .font(Theme.sans(typeSize.isAccessibilitySize ? 13 : 14, .bold))
                .tracking(typeSize.isAccessibilitySize ? 0.8 : 2.4)
                .foregroundStyle(Theme.goldPale)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .accessibilityIdentifier("wordmark")
            if let vix = store.tick?.vix?.p {
                Text("VIX \(String(format: "%.2f", vix))")
                    .font(Theme.mono(12, .semibold))
                    .foregroundStyle(Theme.text2)
                    .lineLimit(1)
            }
            Spacer(minLength: 8)
            marketPill
            feedPill
            iconButton(store.muted ? "speaker.slash.fill" : "speaker.wave.2.fill", gold: store.muted) { store.setMuted(!store.muted) }
            iconButton("gearshape", gold: false) { store.showSettings = true }
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.vertical, 8)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("header-chips")
        .accessibilityLabel("\(marketTitle) · \(feedTitle)")
    }

    private var marketTitle: String {
        if store.tick?.overnight?.on == true || store.cap?.overnight == true { return "Overnight" }
        switch MarketCalendar.sessionOf(Date()) {
        case .rth: return "Open"
        case .pre: return "Pre-market"
        case .ah: return "After hours"
        case .closed: return "Closed"
        }
    }

    private var marketIsOpen: Bool { marketTitle == "Open" }

    private var marketPill: some View {
        HStack(spacing: 5) {
            Circle().fill(marketIsOpen ? Theme.emerald : NG2.flipAmber).frame(width: 7, height: 7)
            Text(marketTitle).font(Theme.sans(12, .semibold)).foregroundStyle(marketIsOpen ? Theme.emerald : NG2.flipAmber).lineLimit(1).fixedSize()
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background((marketIsOpen ? Theme.emerald : Theme.amber).opacity(0.10), in: Capsule())
        .overlay(Capsule().stroke((marketIsOpen ? Theme.emerald : Theme.amber).opacity(0.38), lineWidth: 0.5))
    }

    private var feedTitle: String {
        if store.demoMode { return "Demo data" }
        if store.timedOut || store.serverReachable == false { return "Offline" }
        if store.tick == nil && store.cap == nil { return "Connecting" }
        let src = store.tick?.spots[store.symbol]?.src ?? ""
        if src.contains("rh") || src.contains("24") { return "24/5 feed" }
        return "ITM feed"
    }

    private var feedAge: String {
        let age = store.telemetry?.captureAgeSeconds ?? store.telemetry?.tickLagSeconds
        guard let age else { return "" }
        return "\(age)s"
    }

    private var feedPill: some View {
        let pill = feedCapsule
        return Group {
            if store.demoMode {
                Button { store.showLogin = true } label: { pill }
                    .buttonStyle(.plain)
                    .accessibilityHint("Sign in")
            } else {
                pill
            }
        }
    }

    private var feedCapsule: some View {
        let dot = store.demoMode ? Theme.gold : (feedTitle == "Offline" ? Theme.crimson : (feedTitle == "Connecting" ? Theme.text3 : Theme.emerald))
        return HStack(spacing: 5) {
            Circle().fill(dot).frame(width: 7, height: 7)
            Text(feedTitle).font(Theme.sans(12, .semibold)).foregroundStyle(Theme.text2).lineLimit(1).minimumScaleFactor(0.7)
            if !feedAge.isEmpty && !store.demoMode {
                Text(feedAge).font(Theme.mono(12)).foregroundStyle(Theme.text3).fixedSize()
            }
        }
        .padding(.horizontal, 10)
        .frame(height: 28)
        .background(NG2.l2, in: Capsule())
        .overlay(Capsule().stroke(NG2.hair2, lineWidth: 0.5))
        .accessibilityLabel("Feed: \(feedTitle)")
    }

    private func iconButton(_ name: String, gold: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: name)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(gold ? Theme.goldPale : Theme.text2)
                .frame(width: 36, height: 36)
                .background(NG2.l2, in: Circle())
                .overlay(Circle().stroke(gold ? Theme.gold.opacity(0.7) : NG2.hair2, lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}

struct TickerBar: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        HStack(spacing: 4) {
                ForEach(store.symbols, id: \.self) { symbol in
                    Button {
                        store.setSymbol(symbol)
                    } label: {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(regimeDot(symbol))
                                .frame(width: 6, height: 6)
                                .accessibilityLabel(regimeTone(symbol).rawValue)
                                .accessibilityIdentifier("regime-dot-\(symbol)")
                            Text(symbol)
                                .font(Theme.sans(15, .semibold))
                                .foregroundStyle(symbol == store.symbol ? NG2.goldInk : Theme.text2)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                        .background {
                            if symbol == store.symbol { NG2.brushed }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                    }
                    .buttonStyle(.plain)
                    .accessibilityElement(children: .contain)
                }
            }
            .padding(3)
            .background(NG2.l1, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(NG2.hair, lineWidth: 0.5))
            .padding(.horizontal, 14)
            .padding(.bottom, 8)
    }

    private func regimeTone(_ symbol: String) -> RegimeDot.Tone {
        let meta = store.decodePayload(MetaPayload.self, key: "meta")
        return RegimeDot.tone(netGex: RegimeDot.netGex(in: meta, symbol: symbol))
    }

    private func regimeDot(_ symbol: String) -> Color {
        switch regimeTone(symbol) {
        case .crimson: return Theme.crimson
        case .teal: return Theme.teal
        case .grey: return Theme.text3
        }
    }
}

enum DockMetrics {
    static let barHeight: CGFloat = 62
    static let bottomPadding: CGFloat = 4
    /// Full height the floating dock occupies. Live Map insets by this so a tile cannot layout under the bar.
    static var height: CGFloat { barHeight + bottomPadding }
}

struct GlassDock: View {
    @Environment(TerminalStore.self) private var store
    @State private var showMore = false

    var body: some View {
        HStack(spacing: 0) {
            dock("chart.xyaxis.line", "Live Map", id: "tab-live", active: store.page == .dock(.live)) { store.page = .dock(.live) }
            dock("list.bullet.indent", "Gamma Map", id: "tab-gamma", active: store.page == .dock(.gamma)) { store.page = .dock(.gamma) }
            dock("bolt.fill", "Signals", id: "tab-signals", active: store.page == .dock(.signals)) { store.page = .dock(.signals) }
            dock("rectangle.and.pencil.and.ellipsis", "Trades", id: "tab-trades", active: store.page == .dock(.trades)) { store.page = .dock(.trades) }
            dock("square.grid.3x3.fill", "More", id: "tab-more", active: isMore) { store.page = .moreList }
        }
        .padding(.horizontal, 6)
        .frame(height: DockMetrics.barHeight)
        .background {
            Capsule().fill(.ultraThinMaterial)
            Capsule().fill(Theme.card.opacity(0.55))
        }
        .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.5))
        .padding(.horizontal, 14)
        .padding(.bottom, DockMetrics.bottomPadding)
        .sheet(isPresented: $showMore) { MoreGrid(dismiss: { showMore = false }) }
    }

    private var isMore: Bool {
        if case .module = store.page { return true }
        if case .moreList = store.page { return true }
        return false
    }

    private func dock(_ icon: String, _ title: String, id: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium))
                Text(title).font(Theme.sans(10, .semibold))
            }
            .foregroundStyle(active ? Theme.goldPale : Theme.text3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(active ? Theme.gold.opacity(0.09) : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(id)
    }
}

struct MoreGrid: View {
    @Environment(TerminalStore.self) private var store
    var dismiss: () -> Void
    private let columns = [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())]

    var body: some View {
        NavigationStack {
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(MoreModule.allCases) { module in
                    Button {
                        store.page = .module(module)
                        dismiss()
                    } label: {
                        VStack(spacing: 8) {
                            Image(systemName: icon(module)).font(.system(size: 22)).foregroundStyle(Theme.text2)
                            Text(module.title).font(Theme.sans(12.5, .semibold)).foregroundStyle(Theme.text1)
                        }
                        .frame(maxWidth: .infinity)
                        .frame(height: 92)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .overlay(RoundedRectangle(cornerRadius: 18).stroke(Theme.hair, lineWidth: 0.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("more-\(module.rawValue)")
                }
            }
            .padding(18)
            .background(Theme.elevated)
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.large])
        .preferredColorScheme(.dark)
    }

    private func icon(_ module: MoreModule) -> String {
        switch module {
        case .shadows: return "square.on.square"
        case .uoa: return "waveform.path.ecg"
        case .pnl: return "chart.line.uptrend.xyaxis"
        case .learning: return "book"
        case .research: return "magnifyingglass"
        case .belief: return "lightbulb"
        case .review: return "checklist"
        case .book: return "text.book.closed"
        case .context: return "square.grid.2x2"
        }
    }
}

struct MoreListView: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("More").font(Theme.sans(32, .bold)).foregroundStyle(Theme.text1)
                    .accessibilityIdentifier("screen-more")
                Text("Performance, model and research. Everything here is read-only.")
                    .font(Theme.sans(15)).foregroundStyle(Theme.text2)
                group("PERFORMANCE", [
                    AnyView(moreRow(.pnl, pnlLine)),
                    AnyView(moreRow(.shadows, shadowLine)),
                    AnyView(moreRow(.uoa, uoaLine))
                ])
                group("MODEL", [
                    AnyView(moreRow(.belief, beliefLine)),
                    AnyView(moreRow(.review, reviewLine)),
                    AnyView(moreRow(.learning, learningLine))
                ])
                group("RESEARCH", [
                    AnyView(moreRow(.research, researchLine)),
                    AnyView(moreRow(.book, "Rules for the next session")),
                    AnyView(moreRow(.context, "Zones, implied move, and the tape"))
                ])
            }
            .padding(16)
            Color.clear.frame(height: 88)
        }
        .clearsDock()
    }

    private var shadowLine: String {
        let today = store.payload("shadows")?["live_baseline"]?["today"]
        if let net = today?["net"]?.doubleValue {
            let n = Int(today?["n"]?.doubleValue ?? 0)
            return "Live exit rule \(Fmt.money(net)) · \(n) trades"
        }
        return "Paper book · nothing is an order"
    }

    private var pnlLine: String {
        let rows = (store.decodePayload(TradesClosedPayload.self, key: "trades_closed")?.closed ?? []).filter {
            IndexBook.contains($0.symbol)
        }
        guard !rows.isEmpty else { return "No graded index trades yet" }
        let net = rows.reduce(0) { $0 + ($1.pnl1cMid ?? $1.pnlMid ?? 0) }
        return "\(Fmt.money(net)) · \(rows.count) trades · 1 contract"
    }

    private var uoaLine: String {
        let on = store.payload("uoa")?["status"]?["enabled"]?.bool == true
        let net = store.payload("uoa")?["as_run"]?["cons"]?["net"]?.doubleValue
        let state = on ? "Scanner on" : "Scanner off"
        return net.map { "\(state) · ask-to-bid \(Fmt.money($0))" } ?? state
    }

    private var beliefLine: String {
        let belief = store.payload("belief")?["syms"]?[store.symbol]
        let name = DeskWords.phrase(belief?["regime_top"]?.stringValue)
        let odds = belief?["regime"]?[belief?["regime_top"]?.stringValue ?? ""]?.doubleValue
        guard !name.isEmpty else { return "Regime odds for \(store.symbol)" }
        return odds.map { "\(store.symbol) \(name) · \(Int(($0 * 100).rounded()))% odds" } ?? "\(store.symbol) \(name)"
    }

    private var reviewLine: String {
        let review = store.payload("hypotheses")?["review"]
        let pass = review?["hypotheses"]?["pass"]?.doubleValue
        let n = review?["hypotheses"]?["n"]?.doubleValue
        if let day = review?["day"]?.stringValue, let pass, let n {
            return "\(day) · \(Int(pass)) of \(Int(n)) passed"
        }
        return "Written after the close"
    }

    private var learningLine: String {
        if let overall = store.payload("journal")?["overall"]?.arrayValue?.first ?? store.payload("playbook")?["scorecard"]?["live"]?["overall"]?.arrayValue?.first,
           let rate = overall["hit_rate"]?.doubleValue {
            let graded = Int(overall["graded"]?.doubleValue ?? 0)
            return String(format: "Idea hit rate %.1f%% · %d graded", rate * 100, graded)
        }
        return "Graded ideas for the index book"
    }

    private var researchLine: String {
        let days = store.payload("research")?["n_days"]?.doubleValue
        let auc = store.payload("research")?["model"]?["oos_auc"]?.doubleValue
        if let days, let auc { return "\(Int(days)) sessions · AUC \(String(format: "%.2f", auc))" }
        return "Sessions on file · live scores at the open"
    }

    private func moreIcon(_ module: MoreModule) -> String {
        switch module {
        case .pnl: return "chart.line.uptrend.xyaxis"
        case .shadows: return "square.on.square"
        case .uoa: return "waveform.path.ecg"
        case .belief: return "lightbulb"
        case .review: return "checklist"
        case .learning: return "book"
        case .research: return "magnifyingglass"
        case .book: return "text.book.closed"
        case .context: return "square.grid.2x2"
        }
    }

    private func moreRow(_ module: MoreModule, _ subtitle: String) -> some View {
        Button { store.page = .module(module) } label: {
            HStack(spacing: 12) {
                Image(systemName: moreIcon(module))
                    .frame(width: 36, height: 36)
                    .foregroundStyle(Theme.goldPale)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(NG2.hairGold, lineWidth: 0.5))
                VStack(alignment: .leading, spacing: 2) {
                    Text(module == .uoa ? "Unusual options" : (module == .book ? "Strategy book" : module.title))
                        .font(Theme.sans(16, .semibold)).foregroundStyle(Theme.text1)
                    Text(subtitle).font(Theme.sans(13)).foregroundStyle(Theme.text3).lineLimit(1)
                }
                Spacer()
                Image(systemName: "chevron.right").foregroundStyle(Theme.text3)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("more-\(module.rawValue)")
    }

    private func group(_ title: String, _ rows: [AnyView]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).sectionCaption()
            VStack(spacing: 8) { ForEach(0..<rows.count, id: \.self) { rows[$0] } }
                .padding(.vertical, 4)
                .background(NG2.l1, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 18).stroke(NG2.hair, lineWidth: 0.5))
        }
    }
}

struct FeedStatusCard: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        let session = MarketCalendar.sessionOf(Date())
        let closed = session == .ah || session == .closed || session == .pre
        VStack(alignment: .leading, spacing: 4) {
            if store.timedOut && store.tick == nil && store.cap == nil {
                Text("Neutro is taking too long").font(Theme.sans(15, .semibold)).foregroundStyle(Theme.text1)
                Text("No response after 10 seconds. Your connection may be slow, or the server may be busy.")
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                Text("Timed out after 10 s").font(Theme.mono(12)).foregroundStyle(Theme.text3)
                Button("Try again") { Task { await store.forceRefresh() } }
                    .font(Theme.sans(14, .bold)).foregroundStyle(NG2.goldInk)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(NG2.brushed, in: Capsule())
            } else if store.serverReachable == false && store.tick == nil && store.cap == nil {
                Text("Can't reach Neutro").font(Theme.sans(15, .semibold)).foregroundStyle(Theme.crimson)
                Text("The last request failed. Old numbers are hidden so nothing stale passes for live.")
                    .font(Theme.sans(13)).foregroundStyle(Theme.text2)
                Button("Try again") { Task { await store.forceRefresh() } }
                    .font(Theme.sans(14, .bold)).foregroundStyle(NG2.goldInk)
                    .padding(.horizontal, 14).padding(.vertical, 8)
                    .background(NG2.brushed, in: Capsule())
            } else if store.demoMode {
                Text("Demo data").font(Theme.sans(13, .bold)).foregroundStyle(Theme.goldPale)
                Text("SPY, QQQ and IWM only. Turn it off in Settings.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text2)
            } else if store.tick == nil && store.cap == nil {
                RoundedRectangle(cornerRadius: 16).fill(NG2.l1).frame(height: 120)
                RoundedRectangle(cornerRadius: 14).fill(NG2.l1).frame(height: 72)
                HStack {
                    RoundedRectangle(cornerRadius: 14).fill(NG2.l1).frame(height: 88)
                    RoundedRectangle(cornerRadius: 14).fill(NG2.l1).frame(height: 88)
                }
                Text(store.banner ?? "Connecting")
                    .font(Theme.sans(13, .semibold))
                    .foregroundStyle(store.banner == nil ? Theme.text2 : Theme.coral)
                Button("Retry") { Task { await store.forceRefresh() } }
                    .font(Theme.sans(13, .bold))
                    .foregroundStyle(Theme.sky)
            } else if closed {
                Text(session == .pre ? "Pre-market" : (session == .ah ? "After hours" : "Market closed"))
                    .font(Theme.sans(13, .bold)).foregroundStyle(Theme.amber)
                Text("Last published session. Levels are not a live print.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text2)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(Theme.hair, lineWidth: 0.5))
    }
}

struct EmptyFeed: View {
    @Environment(TerminalStore.self) private var store
    var kind: String
    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: "chart.xyaxis.line")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Theme.goldPale)
                .frame(width: 64, height: 64)
                .overlay(Circle().stroke(Theme.gold.opacity(0.45), lineWidth: 1))
            Text(kind == "Live Map" ? "No capture yet for \(store.symbol)" : "\(kind) has no capture yet.")
                .font(Theme.sans(18, .semibold)).foregroundStyle(Theme.text1)
                .multilineTextAlignment(.center)
            Text(kind == "Live Map" ? "The first capture of the session lands at 9:30 AM ET. Levels appear here the moment it does." : (store.banner ?? "Pull to refresh, or sign in if this phone has no session."))
                .font(Theme.sans(14)).foregroundStyle(Theme.text2)
                .multilineTextAlignment(.center)
            Button("Retry") { Task { await store.forceRefresh() } }
                .font(Theme.sans(14, .bold)).foregroundStyle(Theme.goldPale)
        }
        .frame(maxWidth: .infinity)
        .padding(28)
        .card(premium: true)
    }
}

struct IconChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.text2)
            .background(Theme.elevated, in: Circle())
            .overlay(Circle().stroke(Theme.hair, lineWidth: 0.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
