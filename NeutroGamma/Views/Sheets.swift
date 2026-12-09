import Charts
import SwiftUI

struct StrikeInspectSheet: View {
    @Environment(TerminalStore.self) private var store
    var strike: Double

    private var row: GammaStrikeRow? { store.ladder?.rows.first { abs($0.strike - strike) < 0.01 } }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline) {
                    Text(Fmt.px(strike, strike.truncatingRemainder(dividingBy: 1) == 0 ? 0 : 1))
                        .font(Theme.mono(28, .bold))
                    if let text = row?.badgeText, !text.isEmpty {
                        Text(text).font(Theme.mono(12, .bold)).foregroundStyle(Theme.amber)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(Theme.amber.opacity(0.16), in: RoundedRectangle(cornerRadius: 6))
                    }
                    Spacer()
                    Button { store.inspectedStrike = nil } label: { Image(systemName: "xmark").foregroundStyle(Theme.text2) }
                }
                if let spot = store.displaySpot, spot != 0 {
                    let delta = strike - spot
                    Text("\(Fmt.sgn(delta)) pts · \(Fmt.sgn(delta / spot * 100))% from spot")
                        .font(Theme.mono(13)).foregroundStyle(Theme.text2)
                }
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    metric("Net GEX", Fmt.cg(row?.gex), (row?.gex ?? 0) < 0 ? Theme.coral : Theme.teal)
                    metric("Net DAG", Fmt.cg(row?.da), (row?.da ?? 0) < 0 ? Theme.coral : Theme.teal)
                    metric("Call OI", oi(row.flatMap { _ in chart?.coi }), Theme.text1)
                    metric("Put OI", oi(chart?.poi), Theme.text1)
                }
                Text(GEXUnits.caption).font(Theme.sans(11)).foregroundStyle(Theme.text3)
                quoteTable
                Text(QuotedFlip.primaryLabel).font(Theme.sans(11, .bold)).foregroundStyle(Theme.text3)
                Text("\(store.quotedFlip.primaryText) · \(store.quotedFlip.primaryIsRepriced ? "re-priced" : "cumulative fallback")")
                    .font(Theme.mono(14, .semibold))
                Text("\(QuotedFlip.cumulativeLabel) · \(store.quotedFlip.cumulativeText)").font(Theme.mono(13)).foregroundStyle(Theme.text2)
                Text("\(QuotedFlip.chainLabel) · \(store.quotedFlip.chainText)").font(Theme.mono(13)).foregroundStyle(Theme.text2)
                history
                HStack {
                    Button("Copy level") { store.copyLevelSummary() }
                    Spacer()
                    Button("Risk / reward") { store.rrStrike = strike }
                }
                .font(Theme.sans(14, .semibold))
                .foregroundStyle(Theme.sky)
            }
            .padding(18)
        }
        .background(Theme.elevated)
        .preferredColorScheme(.dark)
    }

    private var chart: ChartRow? { store.cap?.chart.first { abs($0.k - strike) < 0.01 } }

    private func oi(_ value: Double?) -> String {
        guard let value else { return "—" }
        return Fmt.cg(value)
    }

    private func metric(_ title: String, _ value: String, _ color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(Theme.sans(10, .bold)).tracking(0.7).foregroundStyle(Theme.text3)
            Text(value).font(Theme.mono(18, .semibold)).foregroundStyle(color)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(10)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
    }

    private var quoteTable: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(Fmt.px(strike, 0))C / \(Fmt.px(strike, 0))P").font(Theme.sans(11, .bold)).foregroundStyle(Theme.text3)
            Text("Bid —  Ask —  Mid —  IV —  Delta —  Gamma —  Theta —  Volume —")
                .font(Theme.mono(12)).foregroundStyle(Theme.text2)
            Text("Per-strike quotes are not on this feed yet. Open interest is the capture's call and put OI. Vanna and charm are not in this phase.")
                .font(Theme.sans(12)).foregroundStyle(Theme.text2)
        }
    }

    @ViewBuilder private var history: some View {
        let series = store.gexSeries(strike: strike)
        if series.count > 1 {
            Text("NET GEX SINCE THE SESSION TAPE").font(Theme.sans(10, .bold)).foregroundStyle(Theme.text3)
            Chart(Array(series.enumerated()), id: \.offset) { item in
                LineMark(x: .value("t", item.offset), y: .value("gex", item.element))
                    .foregroundStyle(item.element < 0 ? Theme.coral : Theme.teal)
            }
            .chartXAxis(.hidden)
            .frame(height: 70)
            Text("\(Fmt.cg(series.first)) → \(Fmt.cg(series.last))").font(Theme.mono(11)).foregroundStyle(Theme.text3)
        } else {
            Text("No intraday GEX build for this strike in the loaded tape.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
        }
    }
}

struct RiskRewardSheet: View {
    @Environment(TerminalStore.self) private var store
    var strike: Double
    @State private var side = "Put"
    @State private var entry = ""
    @State private var target = ""
    @State private var stop = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("\(Fmt.px(strike, 0))\(side == "Put" ? "P" : "C")") {
                    Text("NO QUOTES IN FEED")
                        .font(Theme.sans(10, .bold))
                        .foregroundStyle(Theme.amber)
                    Picker("Side", selection: $side) {
                        Text("Call").tag("Call")
                        Text("Put").tag("Put")
                    }
                    .pickerStyle(.segmented)
                    .onChange(of: side) { _, _ in entry = ""; stop = ""; target = "" }
                    Text("Bid —   Ask —   Mid —   Spread —")
                        .font(Theme.mono(13))
                    Text("Entry, stop and target start blank. Bid and ask stay — until the feed has per-strike quotes. This sheet does not send an order.")
                        .font(Theme.sans(13))
                    labeled("Entry premium", $entry)
                    labeled("Target premium", $target)
                    labeled("Stop premium", $stop)
                }
                Section("R multiple") {
                    LabeledContent("Reward", value: result.map { String(format: "%.2f", $0.reward) } ?? "—")
                    LabeledContent("Risk", value: result.map { String(format: "%.2f", $0.risk) } ?? "—")
                    LabeledContent("R", value: result.flatMap { $0.risk > 0 ? String(format: "%.2f R", $0.reward / $0.risk) : nil } ?? "—")
                }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.canvas)
            .navigationTitle("Risk / reward")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { store.rrStrike = nil } } }
        }
        .preferredColorScheme(.dark)
        .onAppear { side = store.preferredRRSide(strike: strike) }
    }

    private func labeled(_ title: String, _ value: Binding<String>) -> some View {
        HStack {
            Text(title)
            Spacer()
            TextField("0.00", text: value).keyboardType(.decimalPad).multilineTextAlignment(.trailing).font(Theme.mono(16))
                .frame(width: 100)
        }
    }

    private var result: (reward: Double, risk: Double)? {
        guard let entry = Double(entry), let target = Double(target), let stop = Double(stop) else { return nil }
        return (abs(target - entry), abs(entry - stop))
    }
}

struct SettingsView: View {
    @Environment(TerminalStore.self) private var store
    @State private var url: String = ""
    @State private var custom = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Data") {
                    Toggle("Demo mode", isOn: Binding(get: { store.demoMode }, set: { store.setDemo($0) }))
                    Picker("Demo tape", selection: Binding(get: { store.demoTape }, set: { store.setTape($0) })) {
                        ForEach(DemoTape.allCases) { tape in Text(tape.rawValue).tag(tape) }
                    }
                    Button(store.demoMode ? "Sign in for live data" : "Session is live") { store.showLogin = true }
                        .disabled(!store.demoMode)
                    Button("Log out", role: .destructive) { Task { await store.logout() } }
                }
                Section("Gamma bars") {
                    Picker("Scale", selection: Binding(get: { store.barScale }, set: { store.setScale($0) })) {
                        ForEach(BarScale.allCases) { scale in Text(scale.title).tag(scale) }
                    }
                    Text("Linear is |GEX| / max. Sqrt lifts the smaller strikes. Saved as ng.barScale.").font(Theme.sans(12)).foregroundStyle(Theme.text3)
                    LabeledContent("Change baseline", value: "5 min")
                }
                Section("Feedback") {
                    Toggle("Mute audio", isOn: Binding(get: { store.muted }, set: { store.setMuted($0) }))
                    Toggle("Haptics", isOn: Binding(get: { store.haptics }, set: { store.setHaptics($0) }))
                }
                Section("Server") {
                    TextField("https://neutro-gamma.vercel.app", text: $url)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button("Save URL") { store.setBaseURL(url) }
                    Text("The password stays in the Keychain. Tradier and ITMatrix keys are not on this phone.").font(Theme.sans(12))
                }
                Section("Ticker") {
                    TextField("Add symbol", text: $custom).textInputAutocapitalization(.characters)
                    Button("Add") { store.setSymbol(custom); custom = "" }
                }
                Section("Units") { Text(GEXUnits.caption).font(Theme.sans(13)) }
            }
            .scrollContentBackground(.hidden)
            .background(Theme.canvas)
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { store.showSettings = false } } }
            .onAppear { url = store.baseURL }
        }
        .preferredColorScheme(.dark)
    }
}

struct LoginView: View {
    @Environment(TerminalStore.self) private var store
    @State private var password = ""
    @State private var working = false

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 16) {
                Text("Same password as the Neutro dashboard. It is stored in the iOS Keychain and exchanged for an ng_session cookie. Nothing else is saved.")
                    .font(Theme.sans(14)).foregroundStyle(Theme.text2)
                SecureField("Dashboard password", text: $password)
                    .font(Theme.mono(16))
                    .padding(12)
                    .background(Theme.card, in: RoundedRectangle(cornerRadius: 12))
                if let banner = store.banner {
                    Text(banner).font(Theme.sans(13)).foregroundStyle(Theme.coral)
                }
                Button {
                    working = true
                    let value = password
                    password = ""
                    Task {
                        await store.login(password: value)
                        working = false
                    }
                } label: {
                    Text(working ? "Signing in" : "Sign in")
                        .font(Theme.sans(16, .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(Theme.sky, in: RoundedRectangle(cornerRadius: 12))
                        .foregroundStyle(.black)
                }
                .disabled(password.isEmpty || working)
                Spacer()
            }
            .padding(20)
            .background(Theme.canvas)
            .navigationTitle("Live data")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { store.showLogin = false } } }
        }
        .preferredColorScheme(.dark)
    }
}

struct FeedDiagnostics: View {
    @Environment(TerminalStore.self) private var store
    var body: some View {
        NavigationStack {
            List {
                row("Capture", store.telemetry?.captureLabel ?? "—")
                row("Tick lag", store.telemetry?.tickLagSeconds.map { "\($0)s" } ?? "—")
                row("Feeds", store.telemetry?.feedLabel ?? "—")
                row("Leader", store.leader?.leader ?? store.telemetry?.leader ?? "—")
                row("Server", store.serverReachable == nil ? "—" : (store.serverReachable! ? "reachable" : "unreachable"))
                row("Session", store.phase.rawValue)
                if let banner = store.banner { row("Last note", banner) }
                Text("Stale means the capture or tick lag is past 15 seconds during regular hours. Pull to refresh on the ladder. The app polls only while it is open.")
                    .font(Theme.sans(12)).foregroundStyle(Theme.text3)
            }
            .scrollContentBackground(.hidden)
            .background(Theme.canvas)
            .navigationTitle("Feed")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { store.showFeeds = false } } }
        }
        .presentationDetents([.medium])
        .preferredColorScheme(.dark)
    }

    private func row(_ name: String, _ value: String) -> some View {
        HStack {
            Text(name).foregroundStyle(Theme.text2)
            Spacer()
            Text(value).font(Theme.mono(13)).foregroundStyle(Theme.text1).multilineTextAlignment(.trailing)
        }
        .listRowBackground(Theme.elevated)
    }
}
