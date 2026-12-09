import SwiftUI
import UIKit

struct RootView: View {
    @Environment(TerminalStore.self) private var store
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            StatusBar()
            TickerBar()
            Group {
                switch store.page {
                case .dock(.gamma): GammaMapView()
                case .dock(.live): LiveMapView()
                case .dock(.signals): SignalsView()
                case .dock(.trades): TradesView()
                case .module(let module): ModuleView(module: module)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Theme.canvas)
        .safeAreaInset(edge: .bottom, spacing: 6) { GlassDock() }
        .task(id: store.pollToken) { await store.pollLoop() }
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
                    .presentationDetents([.medium, .large])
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

    var body: some View {
        HStack(spacing: 8) {
            Text("NEUTRO")
                .font(Theme.sans(12, .bold))
                .tracking(1.2)
                .foregroundStyle(Theme.text1)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    chip(mode.text, mode.color, pulse: mode.pulse)
                    chip(store.phase.rawValue, Theme.text2, pulse: false)
                    chip(store.telemetry?.engine.rawValue ?? "OFF", store.telemetry?.engine == .on ? Theme.emerald : Theme.text3, pulse: false)
                    if let itm = store.tick?.itm {
                        chip(itm.label, itm.isNearTarget ? Theme.amber : Theme.text2, pulse: false)
                    }
                }
            }
            Button { store.setMuted(!store.muted) } label: {
                Image(systemName: store.muted ? "speaker.slash.fill" : "speaker.wave.2.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(IconChipStyle())
            Button { store.showSettings = true } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 30, height: 30)
            }
            .buttonStyle(IconChipStyle())
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 6)
        .foregroundStyle(Theme.text2)
    }

    private var mode: (text: String, color: Color, pulse: Bool) {
        let session = MarketCalendar.sessionOf(Date())
        let overnight = store.tick?.overnight?.on == true || store.cap?.overnight == true || session == .ah
        if overnight { return ("OVERNIGHT", Theme.amber, false) }
        if store.demoMode {
            switch session {
            case .closed: return ("DEMO · CLOSED", Theme.text2, false)
            case .pre: return ("DEMO · PRE", Theme.amber, false)
            case .ah: return ("OVERNIGHT", Theme.amber, false)
            case .rth: return ("DEMO", Theme.amber, false)
            }
        }
        let age = store.telemetry?.captureAgeSeconds ?? store.telemetry?.tickLagSeconds
        switch session {
        case .closed: return ("CLOSED", Theme.text2, false)
        case .pre: return ("PRE", Theme.amber, false)
        case .ah: return ("OVERNIGHT", Theme.amber, false)
        case .rth:
            if FeedWatchdog.isStale(ageSeconds: age, session: .rth) {
                let seconds = age ?? 0
                return ("STALE \(seconds)s", seconds > 30 ? Theme.crimson : Theme.amber, true)
            }
            return ("LIVE \(age ?? 0)s", Theme.emerald, true)
        }
    }

    private func chip(_ text: String, _ color: Color, pulse: Bool) -> some View {
        Button { store.showFeeds = true } label: {
            HStack(spacing: 5) {
                if pulse {
                    Circle().fill(color).frame(width: 6, height: 6)
                }
                Text(text).font(Theme.mono(11, .semibold)).foregroundStyle(color).lineLimit(1)
            }
            .padding(.horizontal, 8)
            .frame(height: 26)
            .background(Theme.elevated, in: Capsule())
            .overlay(Capsule().stroke(color.opacity(0.35), lineWidth: 0.5))
        }
        .buttonStyle(.plain)
    }
}

struct TickerBar: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 4) {
                ForEach(store.symbols, id: \.self) { symbol in
                    Button {
                        store.setSymbol(symbol)
                    } label: {
                        Text(symbol)
                            .font(Theme.sans(13, .semibold))
                            .foregroundStyle(symbol == store.symbol ? Theme.text1 : Theme.text3)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(symbol == store.symbol ? Theme.card : Color.clear, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(Theme.elevated, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(Theme.hair, lineWidth: 0.5))
            .padding(.horizontal, 14)
            .padding(.bottom, 6)
        }
    }
}

struct GlassDock: View {
    @Environment(TerminalStore.self) private var store
    @State private var showMore = false

    var body: some View {
        HStack(spacing: 0) {
            dock("chart.xyaxis.line", "Live Map", active: store.page == .dock(.live)) { store.page = .dock(.live) }
            dock("list.bullet.indent", "Gamma Map", active: store.page == .dock(.gamma)) { store.page = .dock(.gamma) }
            dock("bolt.fill", "Signals", active: store.page == .dock(.signals)) { store.page = .dock(.signals) }
            dock("rectangle.and.pencil.and.ellipsis", "Trades", active: store.page == .dock(.trades)) { store.page = .dock(.trades) }
            dock("square.grid.3x3.fill", "More", active: isMore) { showMore = true }
        }
        .padding(.horizontal, 6)
        .frame(height: 62)
        .background {
            Capsule().fill(.ultraThinMaterial)
            Capsule().fill(Theme.card.opacity(0.55))
        }
        .overlay(Capsule().stroke(Color.white.opacity(0.10), lineWidth: 0.5))
        .padding(.horizontal, 14)
        .padding(.bottom, 4)
        .sheet(isPresented: $showMore) { MoreGrid(dismiss: { showMore = false }) }
    }

    private var isMore: Bool { if case .module = store.page { return true } else { return false } }

    private func dock(_ icon: String, _ title: String, active: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium))
                Text(title).font(Theme.sans(10, .semibold))
            }
            .foregroundStyle(active ? Theme.text1 : Theme.text3)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 8)
            .background(active ? Color.white.opacity(0.07) : Color.clear, in: Capsule())
        }
        .buttonStyle(.plain)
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
                }
            }
            .padding(18)
            .background(Theme.elevated)
            .navigationTitle("More")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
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

struct IconChipStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(Theme.text2)
            .background(Theme.elevated, in: Circle())
            .overlay(Circle().stroke(Theme.hair, lineWidth: 0.5))
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
