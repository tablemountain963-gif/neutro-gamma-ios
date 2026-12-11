import Foundation
import UIKit
import WidgetKit

enum DockTab: String, CaseIterable, Identifiable {
    case live, gamma, signals, trades
    var id: String { rawValue }
    var title: String {
        switch self {
        case .live: return "Live Map"
        case .gamma: return "Gamma Map"
        case .signals: return "Signals"
        case .trades: return "Trades"
        }
    }
    var isLiveChannel: Bool { self == .live || self == .gamma }
}

enum MoreModule: String, CaseIterable, Identifiable {
    case shadows, uoa, pnl, learning, research, belief, review, book, context
    var id: String { rawValue }
    var title: String {
        switch self {
        case .shadows: return "Shadows"
        case .uoa: return "UOA"
        case .pnl: return "P&L"
        case .learning: return "Learning"
        case .research: return "Research"
        case .belief: return "Belief"
        case .review: return "Review"
        case .book: return "Book"
        case .context: return "Context"
        }
    }
    var keys: [String] {
        switch self {
        case .shadows: return ["shadows"]
        case .uoa: return ["uoa"]
        case .pnl: return ["meta", "trades_closed"]
        case .learning: return ["playbook", "meta", "journal", "docs", "signals"]
        case .research: return ["research"]
        case .belief: return ["belief", "landing_zones", "defense", "hypotheses", "t226_status"]
        case .review: return ["hypotheses", "belief"]
        case .book: return ["strategy_book"]
        case .context: return ["ctx"]
        }
    }
}

enum AppPage: Equatable {
    case dock(DockTab)
    case moreList
    case module(MoreModule)

    var isLiveChannel: Bool { if case .dock(let t) = self { return t.isLiveChannel } else { return false } }
    var isGamma: Bool { if case .dock(.gamma) = self { return true } else { return false } }
    var showsSymbolPicker: Bool {
        switch self {
        case .dock, .module(.belief), .module(.context): return true
        default: return false
        }
    }
}

struct ReplayFrame: Identifiable, Equatable {
    var id: Millis { capturedAt }
    var capturedAt: Millis
    var spot: Double
    var flip: Double?
    var flipSrc: String?
    var netGex: Double?
    var netDa: Double?
    var chart: [ChartRow]
    var label: String
}

struct LadderModel: Equatable {
    var rows: [GammaStrikeRow]
    var markers: GammaMarkers
    var callWall: Double?
    var putWall: Double?
    var king: Double?
    var availability: MapAvailability
}

@MainActor
@Observable
final class TerminalStore {
    var page: AppPage = .dock(.gamma)
    var symbol: String = "SPY"
    var symbols: [String] = ["SPY", "QQQ", "IWM"]
    var demoMode: Bool = true
    var demoTape: DemoTape = .spec
    var barScale: BarScale = .sqrt
    var distanceMode = false
    var keyLevelsOnly = false
    var ladderRangePct: Double = 0.02
    var showDeltaAdjustedBars = false
    var muted = false
    var haptics = true
    var baseURL: String = "https://neutro-gamma.vercel.app"
    var foreground = true

    var tick: Tick?
    var cap: Capture?
    var hist: Hist?
    var gmap: GmapResponse?
    var bars: BarsPayload?
    var symbolState: StatePayload?
    var leader: LeaderStatus?
    var summary: TickerSummary?
    var positions = OpenPositionsSummary(rows: [], totalPnl: nil, postedN: 0, postedPnl: nil)
    var telemetry: TelemetryHeader?
    var dayChange = DayChange(points: nil, percent: nil, trust: .unverified, note: "Day change unverified.")
    var quotedFlip = QuotedFlip(primary: nil, primaryIsRepriced: false, cumulative: nil, chain: nil)
    var ladder: LadderModel?
    var replay: [ReplayFrame] = []
    var replayIndex: Int = 0
    var emStraddle: Double?
    var emIsExample = false
    var sessionHigh: Double?
    var sessionLow: Double?
    var dashboardPrior: Double?
    var footnote: String = ""
    var banner: String?
    var timedOut = false
    private var connectStarted: Date?
    var phase: SessionPhase = .closed
    var inspectedStrike: Double?
    var rrStrike: Double?
    var pendingScroll: String?
    var showSettings = false
    var showLogin = false
    var showFeeds = false
    var serverReachable: Bool?

    private var client: NetworkClient
    private var tickJSON: JSONValue?
    private var storeJSON: [String: JSONValue] = [:]
    private var loadedStoreKeys: Set<String> = []
    private var haveCapBySymbol: [String: Millis] = [:]
    private var haveHistBySymbol: [String: Millis] = [:]
    private var lastTickAt = Date.distantPast
    private var lastGmapAt = Date.distantPast
    private var lastStoreAt = Date.distantPast
    private var lastLeaderAt = Date.distantPast
    private var failures = 0
    private var didRetryAuth = false
    private var didTryGrid = false
    private var didWarnStale = false
    private var previousSpot: Double?
    private var alertedFlow: Set<String> = []
    private let archive = ReplayArchive()
    private var recvAt: Millis?
    private var serverTs: Millis?

    init() {
        let defaults = UserDefaults.standard
        let storedURL = defaults.string(forKey: "baseURL")
        let resolvedURL = (storedURL?.hasPrefix("https://") == true) ? storedURL! : "https://neutro-gamma.vercel.app"
        let url = URL(string: resolvedURL) ?? URL(string: "https://neutro-gamma.vercel.app")!
        client = NetworkClient(config: NeutroConfig(baseURL: url))
        baseURL = resolvedURL
        if defaults.object(forKey: "demoMode") != nil {
            demoMode = defaults.bool(forKey: "demoMode")
        } else if let saved = KeychainStore.readPassword(), !saved.isEmpty {
            demoMode = false
        }
        if let raw = defaults.string(forKey: "demoTape"), let tape = DemoTape(rawValue: raw) { demoTape = tape }
        barScale = .sqrt
        symbols = IndexBook.symbols
        if let saved = defaults.string(forKey: "symbol"), IndexBook.contains(saved) { symbol = saved }
        if ProcessInfo.processInfo.arguments.contains("-uitest") {
            demoMode = true
            symbol = "SPY"
            demoTape = .spec
            showLogin = false
        }
        muted = defaults.bool(forKey: "muted")
        haptics = defaults.object(forKey: "haptics") as? Bool ?? true
        distanceMode = defaults.bool(forKey: "distanceMode")
        FeedbackEngine.shared.isMuted = muted
        FeedbackEngine.shared.hapticsEnabled = haptics
        if demoMode { loadDemo() }
    }

    var pollToken: String { "\(foreground)|\(demoMode)|\(symbol)|\(page)|\(demoTape.rawValue)" }
    var viewingHistory: Bool { replayIndex < replay.count - 1 }
    var activeFrame: ReplayFrame? {
        guard replay.indices.contains(replayIndex) else { return nil }
        return replay[replayIndex]
    }

    func setDemo(_ on: Bool) {
        demoMode = on
        UserDefaults.standard.set(on, forKey: "demoMode")
        failures = 0
        banner = nil
        if on {
            loadDemo()
        } else {
            resetLiveState()
            Task { await pageChanged(); await forceRefresh() }
        }
    }

    /// Drops the capture, map, bars, and fetch clocks so a symbol change cannot keep the previous book.
    func resetLiveState() {
        tick = nil
        cap = nil
        hist = nil
        gmap = nil
        bars = nil
        symbolState = nil
        tickJSON = nil
        storeJSON = [:]
        loadedStoreKeys = []
        haveCapBySymbol = [:]
        haveHistBySymbol = [:]
        lastTickAt = .distantPast
        lastGmapAt = .distantPast
        lastStoreAt = .distantPast
        lastLeaderAt = .distantPast
        sessionHigh = nil
        sessionLow = nil
        didTryGrid = false
        apply()
    }

    func setTape(_ tape: DemoTape) {
        demoTape = tape
        UserDefaults.standard.set(tape.rawValue, forKey: "demoTape")
        if demoMode { loadDemo() }
    }

    func setSymbol(_ next: String) {
        let cleaned = next.uppercased()
        guard IndexBook.contains(cleaned) else { return }
        symbol = cleaned
        UserDefaults.standard.set(cleaned, forKey: "symbol")
        didTryGrid = false
        previousSpot = nil
        FeedbackEngine.shared.selection()
        if demoMode {
            loadDemo()
        } else {
            resetLiveState()
            Task { await pageChanged(); await forceRefresh() }
        }
    }

    func setScale(_ scale: BarScale) {
        barScale = scale
        UserDefaults.standard.set(scale.rawValue, forKey: "ng.barScale")
    }

    func setMuted(_ on: Bool) {
        muted = on
        UserDefaults.standard.set(on, forKey: "muted")
        FeedbackEngine.shared.isMuted = on
    }

    func setHaptics(_ on: Bool) {
        haptics = on
        UserDefaults.standard.set(on, forKey: "haptics")
        FeedbackEngine.shared.hapticsEnabled = on
    }

    func setLadderRange(_ pct: Double) {
        ladderRangePct = pct
        apply()
        FeedbackEngine.shared.selection()
    }

    func setDistance(_ on: Bool) {
        distanceMode = on
        UserDefaults.standard.set(on, forKey: "distanceMode")
    }

    func setBaseURL(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        guard let url = URL(string: trimmed), url.scheme == "https" else {
            banner = "Base URL must be https."
            return
        }
        baseURL = trimmed
        UserDefaults.standard.set(trimmed, forKey: "baseURL")
        client = NetworkClient(config: NeutroConfig(baseURL: url))
    }

    func pageChanged() async {
        guard !demoMode else { return }
        if page.isGamma || page == .dock(.live) { await fetchGmap() }
        await fetchStore()
    }

    func focus(_ id: String) {
        page = .dock(.gamma)
        pendingScroll = id
    }

    func scrubReplay(to index: Int) {
        guard !replay.isEmpty else { return }
        replayIndex = min(max(0, index), replay.count - 1)
        let liveSpot = tick?.spots[symbol]?.p ?? cap?.spot
        rebuildLadder(spot: viewingHistory ? activeFrame?.spot ?? liveSpot : liveSpot, gmapMatches: gmapMatchesSpot(liveSpot) && !viewingHistory)
    }

    func payload(_ key: String) -> JSONValue? {
        if let cached = storeJSON[key] { return cached }
        guard demoMode, !loadedStoreKeys.contains(key) else { return nil }
        loadedStoreKeys.insert(key)
        let value = MockDataService.storeValue(key: key)
        if let value { storeJSON[key] = value }
        return value
    }

    func decodePayload<T: Decodable>(_ type: T.Type, key: String) -> T? {
        guard let value = payload(key), let data = try? JSONEncoder().encode(value) else { return nil }
        return try? JSONDecoder().decode(type, from: data)
    }

    func pollLoop() async {
        while !Task.isCancelled {
            if !foreground { return }
            if demoMode {
                timedOut = false
                connectStarted = nil
                loadDemo()
                return
            }
            if tick == nil, connectStarted == nil { connectStarted = Date() }
            await refresh(force: false)
            if tick != nil || cap != nil {
                timedOut = false
                connectStarted = nil
            } else if let connectStarted, Date().timeIntervalSince(connectStarted) >= 10 {
                timedOut = true
                banner = "Neutro is taking too long"
            }
            let plan = currentPlan()
            let wait = failures > 0 ? MarketScheduler.backoff(base: plan.tick, failures: failures) : plan.tick
            try? await Task.sleep(nanoseconds: UInt64(max(wait, 0.5) * 1_000_000_000))
        }
    }

    func forceRefresh() async {
        timedOut = false
        connectStarted = demoMode ? nil : Date()
        if demoMode {
            loadedStoreKeys.removeAll()
            storeJSON.removeAll()
            loadDemo()
            banner = "Reloaded demo fixtures."
            return
        }
        await refresh(force: true)
    }

    func login(password: String) async {
        do {
            try await client.login(password: password)
            try KeychainStore.save(password: password)
            didRetryAuth = false
            setDemo(false)
            banner = nil
            showLogin = false
            await refresh(force: true)
        } catch NeutroError.unauthorized {
            banner = "Wrong password."
        } catch {
            banner = "Login failed."
        }
    }

    func logout() async {
        try? await client.logout()
        KeychainStore.delete()
        setDemo(true)
    }

    /// Put when this strike is the King and its GEX is negative. Otherwise Call.
    func preferredRRSide(strike: Double) -> String {
        guard let king = ladder?.king, abs(king - strike) < 0.01 else { return "Call" }
        let gex = ladder?.rows.first { abs($0.strike - strike) < 0.01 }?.gex ?? 0
        return gex < 0 ? "Put" : "Call"
    }

    func copyLevelSummary() {
        let king = ladder?.king
        let call = ladder?.callWall
        let kingG = ladder?.rows.first { $0.strike == king }?.gex
        let flip = quotedFlip.primary.map { Fmt.px($0) } ?? "n/a"
        let kingText: String
        if let king, let kingG {
            let millions = kingG / 1_000_000
            kingText = String(format: "%@ (%.1fM)", Fmt.px(king, 0), millions).replacingOccurrences(of: "−", with: "-")
        } else {
            kingText = king.map { Fmt.px($0, 0) } ?? "—"
        }
        let text = "\(symbol) 0DTE | Spot \(Fmt.px(displaySpot)) | Flip \(flip) | Call Wall \(call.map { Fmt.px($0, 0) } ?? "—") | King \(kingText)"
        UIPasteboard.general.string = text
        banner = "Copied \(symbol) 0DTE levels"
    }

    func gexSeries(strike: Double) -> [Double] {
        guard let hist, histMatches else { return [] }
        guard let idx = hist.strikes.firstIndex(where: { abs($0 - strike) < 0.01 }) else { return [] }
        return hist.cols.compactMap { col in
            guard idx < col.g.count, let m = col.g[idx] else { return nil }
            return m * 1_000_000
        }
    }

    var displaySpot: Double? {
        if viewingHistory { return activeFrame?.spot }
        return tick?.spots[symbol]?.p ?? cap?.spot ?? activeGmap?.spot
    }

    var captureLabel: String {
        let stamp = viewingHistory ? activeFrame?.capturedAt : cap?.capturedAt
        guard let stamp else { return "—" }
        return Fmt.etTime(stamp, seconds: true)
    }

    // MARK: - Demo

    func loadDemo() {
        let load = MockDataService.load(tape: demoTape, symbol: symbol)
        footnote = load.footnote
        dashboardPrior = load.dashboardPrior
        tick = load.response?.tick
        cap = load.response?.cap
        hist = load.response?.hist
        gmap = load.gmap
        bars = load.bars
        sessionHigh = load.sessionHigh ?? bars?.vol?.sessionHigh
        sessionLow = load.sessionLow ?? bars?.vol?.sessionLow
        serverTs = load.response?.serverTs
        recvAt = millisNow()
        if let raw = load.raw { tickJSON = try? JSONDecoder().decode(JSONValue.self, from: raw) }
        apply()
    }

    // MARK: - Live

    private func refresh(force: Bool) async {
        let plan = currentPlan()
        let now = Date()
        if force || now.timeIntervalSince(lastTickAt) >= plan.tick - 0.05 {
            await fetchTick()
            lastTickAt = Date()
        }
        if page.isLiveChannel, force || now.timeIntervalSince(lastGmapAt) >= plan.gmap {
            await fetchGmap()
            lastGmapAt = Date()
        }
        if force || now.timeIntervalSince(lastStoreAt) >= plan.store {
            await fetchStore()
            lastStoreAt = Date()
        }
        if force || now.timeIntervalSince(lastLeaderAt) >= plan.leader {
            await fetchLeader()
            lastLeaderAt = Date()
        }
        if force || serverReachable == nil {
            await probeHealth()
        }
    }

    private func fetchTick() async {
        let requested = symbol
        do {
            let (response, raw) = try await client.tickPayload(symbol: requested, haveCap: haveCapBySymbol[requested] ?? 0, haveHist: haveHistBySymbol[requested] ?? 0)
            guard LiveIngest.keepsResponse(requested: requested, selected: symbol) else { return }
            tick = response.tick
            serverTs = response.serverTs
            recvAt = millisNow()
            tickJSON = try? JSONDecoder().decode(JSONValue.self, from: raw)
            if let cap = response.cap, LiveIngest.keepsCapture(capSymbol: cap.symbol, requested: requested) {
                self.cap = cap
                haveCapBySymbol[requested] = cap.capturedAt
            }
            if let hist = response.hist, LiveIngest.keepsHist(histSymbol: hist.sym, requested: requested) {
                self.hist = hist
                if let stamp = hist.t { haveHistBySymbol[requested] = stamp }
            }
            if cap == nil, !didTryGrid, MarketCalendar.sessionOf(Date()) == .rth {
                didTryGrid = true
                await fetchGridFallback()
            }
            failures = 0
            didRetryAuth = false
            banner = nil
            apply()
        } catch let error as NeutroError {
            await handle(error)
        } catch {
            failures += 1
            banner = error.localizedDescription
        }
    }

    private func fetchGridFallback() async {
        do {
            let grid = try await client.liveGrid(symbol: symbol, since: 0)
            cap = Capture(symbol: grid.symbol, capturedAt: grid.capturedAt ?? millisNow(), spot: grid.spot, netGex: grid.netGex, netDa: grid.netDa, flip: grid.cumFlip, chart: grid.chart, levels: grid.levels, gammaScope: grid.gammaScope, overnight: false, label: nil, zExpiry: grid.refDay)
            apply()
        } catch {
            return
        }
    }

    private func fetchGmap() async {
        let requested = symbol
        do {
            let map = try await client.gmap(symbol: requested)
            guard LiveIngest.keepsGmap(gmapSymbol: map.symbol, selected: symbol), requested == symbol else { return }
            gmap = map
            failures = 0
            apply()
        } catch let error as NeutroError {
            await handle(error)
        } catch {
            failures += 1
        }
    }

    private func fetchStore() async {
        let keys = currentKeys()
        guard !keys.isEmpty else { return }
        var start = 0
        while start < keys.count {
            let end = min(start + 8, keys.count)
            let slice = Array(keys[start..<end])
            start = end
            do {
                if let env = try await client.store(keys: slice) {
                    for (key, entry) in env.entries {
                        if let data = entry.data { storeJSON[key] = data }
                    }
                    ingestTypedStore()
                }
                failures = 0
            } catch let error as NeutroError {
                await handle(error)
            } catch {
                failures += 1
            }
        }
    }

    private func fetchLeader() async {
        do {
            leader = try await client.leader()
            apply()
        } catch NeutroError.unauthorized {
            await handle(.unauthorized)
        } catch {
            return
        }
    }

    private func probeHealth() async {
        do {
            let health = try await client.health()
            serverReachable = health.ok
        } catch {
            serverReachable = false
        }
    }

    private func handle(_ error: NeutroError) async {
        switch error {
        case .unauthorized:
            guard !didRetryAuth, let password = KeychainStore.readPassword(), !password.isEmpty else {
                showLogin = true
                banner = "Sign in with the dashboard password."
                failures += 1
                return
            }
            didRetryAuth = true
            do { try await client.login(password: password) } catch {
                showLogin = true
                banner = "Session expired."
                failures += 1
            }
        case .offline:
            failures += 1
            banner = "Offline. Next try in \(Int(MarketScheduler.backoff(base: 2, failures: failures)))s."
        case .notModified:
            break
        case .http(let code, let message):
            failures += 1
            banner = message ?? "HTTP \(code)"
        case .decoding(let message):
            failures += 1
            banner = "Could not read the feed. \(message)"
        }
    }

    private func currentPlan() -> PollPlan {
        PollPlan.make(date: Date(), liveTab: page.isLiveChannel, gammaTab: page.isGamma, session: MarketCalendar.sessionOf(Date()))
    }

    private func currentKeys() -> [String] {
        var keys: [String]
        switch page {
        case .dock(.live):
            keys = ["state/\(symbol)", "bars/\(symbol)", "meta", "scan"]
        case .dock(.gamma):
            keys = ["meta"]
        case .dock(.signals):
            keys = ["playbook", "signals", "meta"]
        case .dock(.trades):
            keys = ["meta", "trades_open", "trades_closed"]
        case .moreList:
            keys = ["shadows", "uoa", "trades_closed", "belief", "hypotheses", "journal", "research", "strategy_book"]
        case .module(let module):
            keys = module.keys.map { $0 == "state/SPY" ? "state/\(symbol)" : $0 }
        }
        return keys
    }

    private func ingestTypedStore() {
        if let bars = decodePayload(BarsPayload.self, key: "bars/\(symbol)") { self.bars = bars }
        if bars == nil, symbol == "SPY", let bars = decodePayload(BarsPayload.self, key: "bars/SPY") { self.bars = bars }
        apply()
    }

    // MARK: - Derive

    private func apply() {
        let now = Date()
        let overnightOn = tick?.overnight?.on == true || cap?.overnight == true
        phase = SessionPhase.resolve(date: now, overnightOn: overnightOn)
        let spot = tick?.spots[symbol]?.p ?? cap?.spot
        let state = decodePayload(StatePayload.self, key: "state/\(symbol)") ?? (symbol == "SPY" ? decodePayload(StatePayload.self, key: "state/SPY") : nil)
        symbolState = state
        summary = TickerSummary.make(symbol: symbol, cap: cap, state: state, bars: bars, liveSpot: spot)
        if sessionHigh == nil { sessionHigh = bars?.vol?.sessionHigh }
        if sessionLow == nil { sessionLow = bars?.vol?.sessionLow }
        positions = OpenPositionsSummary.make(tick: tick)
        telemetry = TelemetryHeader.make(tick: tick, serverTs: serverTs, recvAt: recvAt, cap: cap, meta: decodePayload(MetaPayload.self, key: "meta"), leader: leader, now: millisNow())
        dayChange = DayChange.resolve(spot: spot, quotedChange: tick?.spots[symbol]?.chg, raw: tickJSON.flatMap { try? JSONEncoder().encode($0) }, dashboardPrior: demoMode ? dashboardPrior : nil)
        let map = activeGmap
        let gmapMatches = gmapMatchesSpot(spot)
        var chain: Double?
        if let stateSpot = state?.spot, let spot, spot != 0, abs(spot - stateSpot) / spot < 0.005 {
            chain = state?.zeroGamma
        }
        let repriced = gmapMatches ? map?.levels?.flip : nil
        let primary = LiveFlipChoice.tilePrimary(demo: demoMode, repriced: repriced, capFlip: cap?.flip)
        let source = repriced != nil ? map?.flipSrc : (primary != nil && repriced == nil ? (cap?.flipSrc ?? "0DTE cumulative") : nil)
        quotedFlip = QuotedFlip(primary: primary, primaryIsRepriced: repriced != nil, cumulative: cap?.flip, chain: chain, source: source)
        emStraddle = nil
        emIsExample = false
        if gmapMatches, let straddle = map?.straddle, let spot, ExpectedMove.isValid(straddle), straddle < spot * 0.2,
           ExpectedMove.isFresh(capturedAt: map?.capturedAt, now: millisNow()) {
            emStraddle = straddle
            emIsExample = abs(straddle - ExpectedMove.exampleStraddle) < 0.02
        }
        rebuildReplay(spot: spot)
        rebuildLadder(spot: viewingHistory ? activeFrame?.spot ?? spot : spot, gmapMatches: gmapMatches && !viewingHistory)
        watchFeed(spot: spot)
        writeWidget(spot: spot)
    }

    var activeGmap: GmapResponse? {
        guard let gmap, LiveIngest.keepsGmap(gmapSymbol: gmap.symbol, selected: symbol) else { return nil }
        return gmap
    }

    private func gmapMatchesSpot(_ spot: Double?) -> Bool {
        guard let gmap = activeGmap, let spot, spot != 0 else { return false }
        // The spec tape (722.45) and the Dec 8 map (724.71) are the same session.
        // A 0.15% gate hid that map's flip and left the FLIP pill as "—".
        return abs(gmap.spot - spot) / spot < 0.004
    }

    private var histMatches: Bool {
        guard let hist else { return false }
        if hist.day == nil { return true }
        return hist.day == cap?.zExpiry || hist.day == tick?.session
    }

    /// Flip trail only. King is not on `state.timeline.points`, so replay draws no king notches.
    private func timelineFlip(near t: Millis) -> (flip: Double?, src: String?) {
        let state = decodePayload(StatePayload.self, key: "state/\(symbol)") ?? (symbol == "SPY" ? decodePayload(StatePayload.self, key: "state/SPY") : nil)
        guard let point = state?.timeline?.min(by: { abs($0.t - t) < abs($1.t - t) }), abs(point.t - t) < 180_000 else { return (nil, nil) }
        return (point.flip, point.flip == nil ? nil : point.flipSrc)
    }

    private func rebuildReplay(spot: Double?) {
        var frames: [ReplayFrame] = []
        if let hist, histMatches, let cap {
            for col in hist.cols {
                var chart: [ChartRow] = []
                for (index, strike) in hist.strikes.enumerated() {
                    let million = index < col.g.count ? col.g[index] : nil
                    chart.append(.row(k: strike, gex: million.map { $0 * 1_000_000 }))
                }
                let trail = timelineFlip(near: col.t)
                frames.append(ReplayFrame(capturedAt: col.t, spot: col.spot ?? cap.spot, flip: trail.flip, flipSrc: trail.src, netGex: nil, netDa: nil, chart: chart, label: Fmt.etTime(col.t)))
            }
        }
        if let cap {
            frames.append(ReplayFrame(capturedAt: cap.capturedAt, spot: spot ?? cap.spot, flip: quotedFlip.primary, flipSrc: quotedFlip.sourceTag, netGex: cap.netGex, netDa: cap.netDa, chart: cap.chart, label: "NOW"))
            archive.remember(symbol: symbol, capturedAt: cap.capturedAt, spot: spot ?? cap.spot, flip: quotedFlip.primary, netGex: cap.netGex, netDa: cap.netDa, chart: cap.chart)
        }
        let stickToEnd = replayIndex >= replay.count - 1 || replay.isEmpty
        replay = frames
        if stickToEnd { replayIndex = max(0, frames.count - 1) }
        else { replayIndex = min(replayIndex, max(0, frames.count - 1)) }
    }

    private func rebuildLadder(spot: Double?, gmapMatches: Bool) {
        let sourceCap: Capture?
        let sourceFlip: Double?
        if viewingHistory, let frame = activeFrame {
            sourceCap = Capture(symbol: symbol, capturedAt: frame.capturedAt, spot: frame.spot, netGex: frame.netGex, netDa: frame.netDa, flip: frame.flip, chart: frame.chart, gammaScope: cap?.gammaScope, overnight: cap?.overnight, zExpiry: cap?.zExpiry)
            sourceFlip = frame.flip
        } else {
            sourceCap = cap
            if gmapMatches {
                sourceFlip = activeGmap?.levels?.flip
            } else if let spot, let rows = cap?.chart {
                let years = GammaMath.yearsToClose(closeMs: activeGmap?.closeMs ?? MarketCalendar.nextCloseMillis(), now: millisNow())
                let iv = activeGmap?.ivTouch ?? activeGmap?.iv ?? symbolState?.impliedMove?.zero?.atmIv ?? 0
                sourceFlip = GammaMath.repricedFlip(rows: rows, spot: spot, iv: iv, years: years)
            } else {
                sourceFlip = nil
            }
        }
        guard let sourceCap, let spot else {
            ladder = nil
            return
        }
        let overnightOn = tick?.overnight?.on == true || sourceCap.overnight == true
        let availability = MapAvailability.of(chartCount: sourceCap.chart.count, gammaScope: sourceCap.gammaScope, overnightOn: overnightOn)
        guard availability == .ready else {
            ladder = LadderModel(rows: [], markers: GammaMarkers(spot: spot, flip: sourceFlip), callWall: nil, putWall: nil, king: nil, availability: availability)
            return
        }
        let wall = millisNow()
        let publishedClose = activeGmap?.closeMs
        let close = (publishedClose ?? 0) > wall ? publishedClose : MarketCalendar.nextCloseMillis()
        let iv = activeGmap?.ivTouch ?? activeGmap?.iv ?? symbolState?.impliedMove?.zero?.atmIv
        let em = gmapMatches ? emStraddle : nil
        let built = GammaStrikeRow.build(
            cap: sourceCap, spot: spot,
            closeMs: close,
            now: wall,
            iv: iv,
            em: em,
            rangePct: ladderRangePct,
            baseline: viewingHistory ? nil : baseline(),
            flip: sourceFlip)
        let call = sourceCap.levels?.zeroDte?.callWall?.strike ?? sourceCap.levels?.all?.callWall?.strike ?? built.rows.first { $0.badges.contains(.ceiling) }?.strike
        let put = sourceCap.levels?.zeroDte?.putWall?.strike ?? sourceCap.levels?.all?.putWall?.strike
        let king = built.rows.first { $0.badges.contains(.king) }?.strike
        ladder = LadderModel(rows: built.rows, markers: built.markers, callWall: call, putWall: put, king: king, availability: .ready)
    }

    private func baseline() -> [Double: [Double]]? {
        guard histMatches, let snap = hist?.snaps?.m5 ?? hist?.snaps?.open ?? hist?.snaps?.first else { return nil }
        var out: [Double: [Double]] = [:]
        for (key, value) in snap.rows {
            if let strike = Double(key) { out[strike] = value }
        }
        return out
    }

    private func watchFeed(spot: Double?) {
        guard !demoMode, let spot else { return }
        if let prev = previousSpot, let flip = quotedFlip.primary, (prev - flip) * (spot - flip) < 0 {
            FeedbackEngine.shared.flipCross(intoPositive: spot > flip)
        }
        previousSpot = spot
        var levels: [(String, Double)] = []
        if let king = ladder?.king { levels.append(("king", king)) }
        if let call = ladder?.callWall { levels.append(("call", call)) }
        for (name, level) in levels where abs(spot - level) <= 1 || abs(spot - level) / spot <= 0.0015 {
            FeedbackEngine.shared.proximity(key: "\(symbol)-\(name)-\(Int(level))")
        }
        for row in ladder?.rows ?? [] {
            let kind = row.gexChange?.kind
            guard kind == .new || kind == .flip else { continue }
            let key = "\(symbol)-\(row.strike)-\(kind!.rawValue)"
            if alertedFlow.insert(key).inserted { FeedbackEngine.shared.flowEvent() }
        }
        let session = MarketCalendar.sessionOf(Date())
        let age = telemetry?.captureAgeSeconds ?? telemetry?.tickLagSeconds
        if FeedWatchdog.isStale(ageSeconds: age, session: session) {
            if !didWarnStale {
                didWarnStale = true
                FeedbackEngine.shared.staleWarning()
            }
        } else {
            didWarnStale = false
        }
    }

    private func writeWidget(spot: Double?) {
        let regime = (summary?.regime == .positive) ? "POS" : "NEG"
        let snap = WidgetSnapshot(
            symbol: symbol,
            spotText: Fmt.px(spot),
            regime: regime,
            flipText: quotedFlip.primaryText,
            kingText: ladder?.king.map { Fmt.px($0, 0) } ?? "—",
            sessionLabel: phase.rawValue,
            updatedAt: Date())
        snap.write()
        WidgetCenter.shared.reloadAllTimelines()
    }

    private func millisNow() -> Millis { Millis(Date().timeIntervalSince1970 * 1000) }
}
