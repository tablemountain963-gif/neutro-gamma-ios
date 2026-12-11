import Foundation

public enum TradeBookHeader {
    /// Open rows use v2's unrealized mark (`upnl_mid`). Closed rows use one-contract P&L.
    public static func net(_ marks: [Double]) -> Double { marks.reduce(0, +) }
    public static func wins(_ marks: [Double]) -> Int { marks.filter { $0 > 0 }.count }
}

public enum VolSourceLabel {
    /// Gamma Map `gmap.iv` / `iv_src`. The demo chain print is about 6%.
    public static func chainNote(_ source: String?) -> String {
        let source = source ?? "Chain IV"
        if source.contains("0DTE") { return "0DTE ATM chain IV" }
        return source
    }

    /// Context `implied.atm_iv`. This fixture is the next session, not the 0DTE chain and not a 30-day vol.
    public static func implied(_ iv: Double, isZeroDte: Bool?) -> String {
        let pct = String(format: "%.1f%%", iv * 100)
        if isZeroDte == true { return "\(pct) 0DTE implied ATM IV" }
        if isZeroDte == false { return "\(pct) next-day ATM IV" }
        return "\(pct) ATM IV"
    }
}

public enum GammaMeasureLabel {
    /// Live hero sign is the 0DTE net GEX sum. It is not the flip-distance regime.
    public static func netHeadline(negative: Bool) -> String {
        negative ? "Negative 0DTE net" : "Positive 0DTE net"
    }

    public static func heroLine(negative: Bool, money: String) -> String {
        "\(netHeadline(negative: negative)) \(money)"
    }

    public static func dagLine(_ money: String) -> String { "Delta-adjusted gamma \(money) · 0DTE only" }

    /// Gamma Map subtitle is the flip-regime sentence. The tile title already says FLIP DISTANCE.
    public static func flipDistance(_ text: String?) -> String {
        guard let text, !text.isEmpty else { return "Flip distance in ATR" }
        return text
    }
}

public enum RegimeDot {
    public enum Tone: String { case crimson, teal, grey }

    /// Crimson below zero, teal at or above zero, grey only when that symbol has no net gamma.
    public static func tone(netGex: Double?) -> Tone {
        guard let netGex, netGex.isFinite else { return .grey }
        return netGex < 0 ? .crimson : .teal
    }

    /// Bundled `meta` feed, then the top bar. This is each symbol's own print, not the selected cap.
    public static func netGex(in meta: MetaPayload?, symbol: String) -> Double? {
        if let net = meta?.feed?.symbols?[symbol]?.netGex { return net }
        return meta?.topbar?[symbol]?.netGex
    }
}

public enum LabelRepeat {
    /// A content word used twice within a few tokens, as in "net −$36M net".
    public static func word(in label: String) -> String? {
        let stops: Set<String> = ["the", "a", "an", "of", "to", "and", "or", "in", "on", "for", "from", "into", "so", "vs", "by", "at", "is", "it", "its"]
        let raw = label.split(separator: " ").map { token -> String in
            String(token).lowercased().trimmingCharacters(in: CharacterSet.letters.inverted)
        }
        let words = raw.enumerated().filter { !$0.element.isEmpty && $0.element.count >= 3 && !stops.contains($0.element) && $0.element.contains(where: \.isLetter) }
        for left in words {
            for right in words where right.offset > left.offset && right.offset - left.offset <= 3 && right.element == left.element {
                return left.element
            }
        }
        return nil
    }
}

public enum LiveIngest {
    public static func keepsResponse(requested: String, selected: String) -> Bool { requested == selected }
    public static func keepsCapture(capSymbol: String, requested: String) -> Bool { capSymbol == requested }
    public static func keepsHist(histSymbol: String?, requested: String) -> Bool { histSymbol == nil || histSymbol == requested }
    public static func keepsGmap(gmapSymbol: String, selected: String) -> Bool { gmapSymbol == selected }
}

public enum LiveFlipChoice {
    /// Demo keeps the Gamma Map flip only, so QQQ without a map still says "Waiting for map".
    /// Live falls through to the capture's cumulative flip when the map is missing or drifted.
    public static func tilePrimary(demo: Bool, repriced: Double?, capFlip: Double?) -> Double? {
        if let repriced { return repriced }
        return demo ? nil : capFlip
    }
}

public enum FlipTileCopy {
    /// The tile value is the re-priced Gamma Map flip. A cumulative print is not that flip.
    public static func missing(cumulative: Double?) -> String {
        cumulative == nil ? "No flip in range" : "Waiting for map"
    }
}

public enum LadderBarSign {
    /// The row wash follows the value the selected ladder mode displays.
    public static func isPositive(net: Double?, deltaAdjusted: Double?, modeIsDeltaAdjusted: Bool) -> Bool {
        let shown = modeIsDeltaAdjusted ? (deltaAdjusted ?? 0) : (net ?? 0)
        return shown >= 0
    }
}

enum GEXUnits {
    /// levels.py:3-5. Dollars of dealer hedging per $1 of underlying move.
    static let caption = "Dealer hedging $ per $1 move · calls + · puts −"
}

enum BarScale: String, CaseIterable, Identifiable, Codable {
    case linear, sqrt
    var id: String { rawValue }
    var title: String { self == .linear ? "Linear" : "Sqrt" }

    func fraction(absValue: Double, maxAbs: Double) -> Double {
        guard maxAbs > 0, absValue > 0 else { return 0 }
        switch self {
        case .linear: return min(1, absValue / maxAbs)
        case .sqrt: return min(1, (absValue.squareRoot() / maxAbs.squareRoot()))
        }
    }
}

enum GammaAggregates {
    /// Net GEX is the sum of 0DTE per-strike gex (itm.ts:94-98, gscope.py:119).
    public static func netGex(_ rows: [GammaMath.KV]) -> Double { rows.reduce(0) { $0 + $1.v } }
    /// Net DAG is the sum of 0DTE delta-adjusted gamma. There is no DEX.
    public static func netDag(_ rows: [GammaMath.KV]) -> Double { rows.reduce(0) { $0 + $1.v } }

    /// Call wall = largest positive GEX within ±5% of spot. Put wall = most negative within ±5%.
    public static func walls(_ rows: [GammaMath.KV], spot: Double, pct: Double = 0.05) -> (call: Double?, put: Double?) {
        guard spot != 0 else { return (nil, nil) }
        let band = rows.filter { abs($0.k / spot - 1) <= pct }
        let call = band.filter { $0.v > 0 }.max(by: { $0.v < $1.v })?.k
        let put = band.filter { $0.v < 0 }.min(by: { $0.v < $1.v })?.k
        return (call, put)
    }
}

/// One Flip on screen: the ladder re-priced flip, else the cumulative crossing.
struct QuotedFlip: Equatable {
    static let primaryLabel = "Flip"
    static let cumulativeLabel = "Cumulative flip"
    static let chainLabel = "Zero γ (chain)"

    var primary: Double?
    var primaryIsRepriced: Bool
    var cumulative: Double?
    var chain: Double?
    /// gmap `flip_src`. Hidden when there is no flip.
    var source: String?

    /// Flip on screen is only `gmap.levels.flip`. Cumulative stays a separate label.
    static func resolve(repriced: Double?, cumulative: Double?, chain: Double?, source: String? = nil) -> QuotedFlip {
        QuotedFlip(primary: repriced, primaryIsRepriced: repriced != nil, cumulative: cumulative, chain: chain, source: repriced == nil ? nil : source)
    }

    var cumulativeText: String { cumulative.map { Fmt.px($0) } ?? "none" }
    var chainText: String { chain.map { Fmt.px($0) } ?? "—" }
    var primaryText: String { primary.map { Fmt.px($0) } ?? "—" }
    var sourceTag: String? { primary == nil ? nil : source }
}

enum DayChangeTrust: Equatable { case tradier, dashboard, unverified }

enum StrikeCallout {
    /// One badge when the king node and the put wall are the same strike.
    static func title(isKing: Bool, isPutWall: Bool, codes: String) -> String? {
        if isKing && isPutWall { return "KING · PUT WALL · KF" }
        if isKing { return codes.isEmpty ? "K" : codes }
        return nil
    }
}

struct DayChange: Equatable {
    var points: Double?
    var percent: Double?
    var trust: DayChangeTrust
    var note: String

    var headline: String {
        switch trust {
        case .tradier, .dashboard:
            guard let points else { return "—" }
            let pct = percent.map { " (" + Fmt.sgn($0 * 100) + "%)" } ?? ""
            return Fmt.sgn(points) + pct
        case .unverified:
            guard let points else { return "—" }
            let pct = percent.map { " (" + Fmt.sgn($0 * 100) + "%)" } ?? ""
            return Fmt.sgn(points) + pct
        }
    }

    var isTrusted: Bool { trust != .unverified }

    /// Tradier prevClose wins. Otherwise the dashboard's own prior (spec tape 721.14, or `prior_close_ref`).
    /// ITM `prior_close_spot` on state and the live grid is never read.
    static func resolve(spot: Double?, quotedChange: Double?, raw: Data?, dashboardPrior: Double? = nil) -> DayChange {
        if let spot, let prev = tradierPrevClose(in: raw), sane(prev, spot: spot) {
            let pts = spot - prev
            return DayChange(points: pts, percent: pts / prev, trust: .tradier, note: "vs Tradier prev close")
        }
        let prior = dashboardPrior ?? rootDashboardPrior(in: raw)
        if let spot, let prior, sane(prior, spot: spot) {
            let pts = spot - prior
            return DayChange(points: pts, percent: pts / prior, trust: .dashboard, note: "vs prior close")
        }
        if quotedChange != nil {
            return DayChange(points: quotedChange, percent: nil, trust: .unverified,
                             note: "Day change unverified. ITM prior close is not used.")
        }
        return DayChange(points: nil, percent: nil, trust: .unverified,
                         note: "Day change unverified. ITM prior close is not used.")
    }

    private static func sane(_ prior: Double, spot: Double) -> Bool {
        prior > 0 && spot != 0 && abs(prior - spot) / spot < 0.15
    }

    /// Top-level dashboard prior only. Nested `prior_close_spot` is the ITM field and is skipped.
    static func rootDashboardPrior(in data: Data?) -> Double? {
        guard let data, let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        for key in ["prior_close_ref", "dashboard_prior_close"] {
            if let n = obj[key] as? Double { return n }
            if let n = obj[key] as? Int { return Double(n) }
        }
        return nil
    }

    static func tradierPrevClose(in data: Data?) -> Double? {
        guard let data, let obj = try? JSONSerialization.jsonObject(with: data) else { return nil }
        return walk(obj)
    }

    private static let keys: Set<String> = ["prevClose", "prev_close", "tradierPrevClose", "tradier_prev_close"]

    private static func walk(_ any: Any) -> Double? {
        if let dict = any as? [String: Any] {
            for (key, value) in dict where keys.contains(key) {
                if let n = value as? Double { return n }
                if let n = value as? Int { return Double(n) }
            }
            for value in dict.values {
                if let found = walk(value) { return found }
            }
        } else if let list = any as? [Any] {
            for value in list {
                if let found = walk(value) { return found }
            }
        }
        return nil
    }
}

enum MapAvailability: Equatable {
    case ready
    case overnightMissingMap
    case empty

    /// A stored overnight record can omit `z` and `gamma_scope`. An empty chart is that case, not a zero book.
    static func of(chartCount: Int, gammaScope: String?, overnightOn: Bool) -> MapAvailability {
        if chartCount > 0 { return .ready }
        if overnightOn || gammaScope == nil { return .overnightMissingMap }
        return .empty
    }
}

enum SessionPhase: String, Equatable {
    case openDrive = "OPEN DRIVE"
    case midday = "MIDDAY CHOP"
    case gammaAccel = "GAMMA ACCEL"
    case power = "POWER HOUR / PINNING"
    case postClose = "POST-CLOSE"
    case pre = "PRE-MARKET"
    case after = "AFTER HOURS"
    case closed = "CLOSED"

    /// 4:00–4:15 PM ET is POST-CLOSE. After 8:00 PM, before 4:00 AM, and weekends the pill is CLOSED.
    static func resolve(date: Date, overnightOn: Bool) -> SessionPhase {
        _ = overnightOn
        switch MarketCalendar.sessionOf(date) {
        case .closed: return .closed
        case .pre: return .pre
        case .ah: return .after
        case .rth:
            let hm = MarketCalendar.etParts(date).hm
            if hm >= 1600 { return .postClose }
            if hm < 1030 { return .openDrive }
            if hm < 1400 { return .midday }
            if hm < 1500 { return .gammaAccel }
            return .power
        }
    }
}

enum IndexBook {
    static let symbols = ["SPY", "QQQ", "IWM"]
    static func contains(_ symbol: String?) -> Bool {
        guard let symbol else { return false }
        return symbols.contains(symbol.uppercased())
    }
}

/// Header chips. The session name is shown once. DEMO is always its own chip.
enum HeaderChips {
    static func titles(demo: Bool, market: String, phase: String, engineOn: Bool, showBudget: Bool) -> [String] {
        var chips: [String] = []
        if demo { chips.append("DEMO") }
        if market != "DEMO", chips.last != market { chips.append(market) }
        if phase != market, phase != "DEMO", chips.last != phase { chips.append(phase) }
        chips.append(engineOn ? "ON" : "OFF")
        if showBudget { chips.append("ITM") }
        return chips
    }
}

enum ExpectedMove {
    /// 3:59 PM ET 722C mid + 722P mid. Example only. Not a live quote.
    static let exampleStraddle = 7.90
    static let exampleSource = "EXAMPLE · 3:59 PM ET 722C+722P"
    static let staleAfterMs: Int64 = 15 * 60 * 1000

    static func isValid(_ value: Double?) -> Bool {
        guard let value, value.isFinite, value > 0 else { return false }
        return true
    }

    /// Hide the bracket when gmap `captured_at` is missing or older than 15 minutes.
    static func isFresh(capturedAt: Int64?, now: Int64) -> Bool {
        guard let capturedAt else { return false }
        let age = now - capturedAt
        return age >= 0 && age <= staleAfterMs
    }
    static func chip(_ straddle: Double, example: Bool = false) -> String {
        let money = String(format: "EM ±$%.2f", straddle)
        return example ? "\(money) EXAMPLE" : money
    }
}

struct PollPlan: Equatable {
    var tick: TimeInterval
    var gmap: TimeInterval
    var store: TimeInterval
    var leader: TimeInterval

    /// Foreground only. Live tabs poll /api/tick every 2s inside the dash window; other tabs stay at 8s or slower.
    static func make(date: Date, liveTab: Bool, gammaTab: Bool, session: SessionCode) -> PollPlan {
        let dash = MarketScheduler.isDashWindow(date)
        let tick: TimeInterval
        if liveTab && dash { tick = PollPolicy.tick }
        else if liveTab { tick = PollPolicy.tickOffHours }
        else if dash { tick = 8 }
        else { tick = PollPolicy.tickOffHours }
        let gmap: TimeInterval = (gammaTab && dash) ? PollPolicy.gmapLive : 300
        let store = PollPolicy.store(rthSeconds: 30, offSeconds: 300, session: session)
        return PollPlan(tick: tick, gmap: gmap, store: store, leader: PollPolicy.leader)
    }
}

enum MarketScheduler {
    public static func isDashWindow(_ date: Date) -> Bool {
        let p = MarketCalendar.etParts(date)
        if p.weekday == 1 || p.weekday == 7 || MarketCalendar.holidays.contains(p.date) { return false }
        return p.hm >= 700 && p.hm < 1700
    }

    /// min(base · 2^failures, 30s). Zero failures keeps the base cadence.
    public static func backoff(base: TimeInterval, failures: Int) -> TimeInterval {
        guard failures > 0 else { return base }
        return min(30, base * pow(2.0, Double(failures)))
    }
}

enum FeedWatchdog {
    public static let staleAfterSeconds = 15
    public static func isStale(ageSeconds: Int?, session: SessionCode) -> Bool {
        guard session == .rth else { return false }
        guard let ageSeconds else { return true }
        return ageSeconds > staleAfterSeconds
    }
}
