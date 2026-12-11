//
//  Models.swift — Neutro Gamma native data contract (Phase 1)
//
//  Mirrors the REAL JSON of the deployed web app (https://neutro-gamma.vercel.app), as read from
//  /workspace/gamma-dashboard (Next.js routes) and /workspace/gamma (box publisher: livepush.py, publish.py).
//  Every field name below is the exact API name (see CodingKeys). Every field the API can omit or null is Optional.
//  Foundation only (compiles on Linux and iOS 17+, Swift 5.10+). No UIKit/SwiftUI. No secrets.
//
//  Layers:
//    1. Wire models      Codable, 1:1 with the routes (/api/tick, /api/gmap, /api/live, /api/data store keys, ...).
//    2. View models      TelemetryHeader, TickerSummary, OpenPositionsSummary, GammaStrikeRow, GammaMarkers:
//                        what the iOS screens bind to, built from wire models with the SAME rules as the web code
//                        (file:line cited in API_BRIDGE_SPEC.md).
//    3. Pure helpers     compact number format "cg", change text "pctText", calcChange, cumFlip, levelsOf, kingNode,
//                        market-session calendar. Ported line-for-line so the app and the web page agree.
//
import Foundation

public typealias Millis = Int64

// MARK: - Opaque JSON (for payloads whose full schema is Phase 2+ work)

public enum JSONValue: Codable, Equatable, Sendable {
    case null, bool(Bool), number(Double), string(String), array([JSONValue]), object([String: JSONValue])

    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .bool(b) }
        else if let n = try? c.decode(Double.self) { self = .number(n) }
        else if let s = try? c.decode(String.self) { self = .string(s) }
        else if let a = try? c.decode([JSONValue].self) { self = .array(a) }
        else if let o = try? c.decode([String: JSONValue].self) { self = .object(o) }
        else { throw DecodingError.dataCorruptedError(in: c, debugDescription: "unsupported JSON value") }
    }
    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .null: try c.encodeNil()
        case .bool(let b): try c.encode(b)
        case .number(let n): try c.encode(n)
        case .string(let s): try c.encode(s)
        case .array(let a): try c.encode(a)
        case .object(let o): try c.encode(o)
        }
    }
    public subscript(key: String) -> JSONValue? { if case .object(let o) = self { return o[key] } else { return nil } }
    public var doubleValue: Double? { if case .number(let n) = self { return n } else { return nil } }
    public var stringValue: String? { if case .string(let s) = self { return s } else { return nil } }
    public var arrayValue: [JSONValue]? { if case .array(let a) = self { return a } else { return nil } }
}

// MARK: - Enums for states

/// Web label "ON" exists only for the overnight watcher chip (Live.tsx:30). There is no other engine switch in the web app.
public enum EngineState: String, Codable, Sendable { case on = "ON", off = "OFF" }

/// Spec names: CLOSED / OPEN / PRE / AFTER. Web names (lib/market.ts:51-65): CLOSED / RTH / PRE-MARKET / AFTER HOURS.
public enum MarketStatus: String, Codable, Sendable {
    case closed = "CLOSED", open = "OPEN", pre = "PRE", after = "AFTER"
    public var webLabel: String {
        switch self { case .closed: return "CLOSED"; case .open: return "RTH"; case .pre: return "PRE-MARKET"; case .after: return "AFTER HOURS" }
    }
}

public enum GammaRegime: String, Codable, Sendable {
    case positive, negative
    public init(from decoder: Decoder) throws {
        let s = try decoder.singleValueContainer().decode(String.self).lowercased()
        self = s.hasPrefix("pos") ? .positive : .negative
    }
    /// Hero rule (Dashboard.tsx:89,189): net 0DTE GEX > 0 is positive; zero, negative or missing is negative.
    public static func from(netGex: Double?) -> GammaRegime { (netGex ?? 0) > 0 ? .positive : .negative }
    public var title: String { self == .positive ? "▲ POSITIVE GAMMA" : "▼ NEGATIVE GAMMA" }
    /// Dashboard.tsx:190
    public var playbook: String {
        self == .positive ? "Dealers buy dips / sell rallies: mean reversion, fade the edges."
                          : "Dealers chase moves: momentum, respect continuation."
    }
}

public enum ChangeKind: String, Codable, Sendable { case up, down, flat, new, flip }
public enum StrikeBadge: String, Codable, Sendable { case king = "K", ceiling = "C", floor = "F", gate = "G" }   // GammaLadder.tsx:16-17
public enum MarkSource: String, Codable, Sendable { case estimated = "1s", chain = "chain" }                         // Live.tsx:104

// MARK: - 1. Wire models: /api/tick

public struct Spot: Codable, Equatable, Sendable {
    public let p: Double
    public let chg: Double?
    public let t: Millis?
    public let src: String?       // "cnbc" | "itm-1s" | "itm-stream" | "capture" | "rh-24_5" ...
}

public struct FeedItem: Decodable, Equatable, Sendable {      // wire: [feed, sym, age_s, stale, limit_s, crit]  (livepush.py:187)
    public let feed: String
    public let sym: String?
    public let ageS: Double?
    public let stale: Bool
    public let limitS: Double?
    public let critical: Bool
    public init(from decoder: Decoder) throws {
        var c = try decoder.unkeyedContainer()
        feed = try c.decode(String.self)
        sym = try c.decodeNil() ? nil : c.decode(String.self)
        ageS = try c.decodeNil() ? nil : c.decode(Double.self)
        stale = try c.decode(Bool.self)
        limitS = try c.decodeNil() ? nil : c.decode(Double.self)
        critical = try c.decode(Bool.self)
    }
}

public struct FastQuoteStats: Codable, Equatable, Sendable {
    public let ageS: Double?, ticks: Int?, avgS: Double?, p95S: Double?, maxS: Double?, r429: Int?, errors: Int?, hot: Int?, src: String?
    enum CodingKeys: String, CodingKey { case ageS = "age_s", ticks, avgS = "avg_s", p95S = "p95_s", maxS = "max_s", r429, errors, hot, src }
}

public struct TickFeeds: Decodable, Equatable, Sendable {
    public let items: [FeedItem]
    public let staleN: Int            // CRITICAL stale feeds ("13 critical")
    public let otherN: Int            // idle on-demand feeds ("89 idle")
    public let writtenAgeS: Double?
    public let error: String?
    public let fastq: FastQuoteStats?
    enum CodingKeys: String, CodingKey { case items, staleN = "stale_n", otherN = "other_n", writtenAgeS = "written_age_s", error, fastq }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        items = try c.decodeIfPresent([FeedItem].self, forKey: .items) ?? []
        staleN = try c.decodeIfPresent(Int.self, forKey: .staleN) ?? 0
        otherN = try c.decodeIfPresent(Int.self, forKey: .otherN) ?? 0
        writtenAgeS = try c.decodeIfPresent(Double.self, forKey: .writtenAgeS)
        error = try c.decodeIfPresent(String.self, forKey: .error)
        fastq = try c.decodeIfPresent(FastQuoteStats.self, forKey: .fastq)
    }
}

/// ITMatrix request budget: tick.itm (livepush.py:646-658, gamma/client.py usage_breakdown). "ITM 57/240/min" = (n + peer) / target.
public struct ItmBudget: Codable, Equatable, Sendable {
    public let n: Int?            // requests by THIS host in the last 60 s
    public let peer: Int?         // requests by the other host (VM / box), nil when its report is stale
    public let srv: Int?          // server-side view: 300 - x-ratelimit-remaining
    public let target: Int?       // self-imposed ceiling (80% of the account limit) = 240
    public let limit: Int?        // ITMatrix API Pro account limit = 300 / rolling 60 s
    public let by: [String: Int]?
    public let prio: [String: Int]?
    public var used: Int { (n ?? 0) + (peer ?? 0) }
    public var label: String { "ITM \(used)/\(target ?? 240)/min" }
    /// Live.tsx:77 turns the chip amber at >= 90% of target.
    public var isNearTarget: Bool { Double(used) >= Double(target ?? 240) * 0.9 }
}

public struct GexLive: Codable, Equatable, Sendable {      // tick.gex_live[sym]  (0DTE scope: spot/time only)
    public let spot: Double?, netGex: Double?, flip: Double?, tMs: Millis?, ageS: Double?, src: String?, n: Int?, stale: Bool?
    enum CodingKeys: String, CodingKey { case spot, netGex = "net_gex", flip, tMs = "t_ms", ageS = "age_s", src, n, stale }
}

public struct TickTrade: Codable, Equatable, Sendable, Identifiable {   // livepush.py:91-131 (+ build_tick adds spot_now/to_target/to_stop)
    public let id: Int
    public let sym: String
    public let opt: String?, exp: String?, setup: String?, cat: String?
    public let dir: Int?, mode: String?, opened: String?, inMin: Double?
    public let entry: Double?, mark: Double?, markT: Millis?, markSrc: String?, markKind: String?, bid: Double?
    public let pnl: Double?, ret: Double?, peakRet: Double?
    public let floor: Double?, floorRet: Double?, pstop: Double?, tpPx: Double?, stop: Double?, target: Double?
    public let spot: Double?, spotT: Millis?, half: Bool?, locked: Bool?, chainT: Millis?, tape: String?
    public let spotNow: Double?, toTarget: Double?, toStop: Double?
    enum CodingKeys: String, CodingKey {
        case id, sym, opt, exp, setup, cat, dir, mode, opened
        case inMin = "in_min", entry, mark, markT = "mark_t", markSrc = "mark_src", markKind = "mark_kind", bid, pnl, ret
        case peakRet = "peak_ret", floor, floorRet = "floor_ret", pstop, tpPx = "tp_px", stop, target
        case spot, spotT = "spot_t", half, locked, chainT = "chain_t", tape
        case spotNow = "spot_now", toTarget = "to_target", toStop = "to_stop"
    }
    /// Live.tsx:104: "1s" = ESTIMATED mark (spot + chain greeks), otherwise a REAL chain quote.
    public var isEstimatedMark: Bool { markSrc == "1s" }
}

public struct OvernightNote: Codable, Equatable, Sendable {
    public let et: String?, sym: String?, type: String?, level: Double?, spot: Double?, text: String?
}
public struct OvernightSym: Codable, Equatable, Sendable {
    public let spot: Double?, t: Millis?, spotSrc: String?, king: Double?, callWall: Double?, putWall: Double?, flip: Double?, netM: Double?
    enum CodingKeys: String, CodingKey { case spot, t, spotSrc = "spot_src", king, callWall = "call_wall", putWall = "put_wall", flip, netM = "net_m" }
}
/// tick.overnight (overnight.py:503). Present only while the VM overnight service pushes (16:01 ET -> 05:30 ET).
public struct OvernightState: Codable, Equatable, Sendable {
    public let on: Bool
    public let targetSession: String?
    public let label: String?      // "OVERNIGHT · next-session 0DTE 2026-12-09"
    public let notes: [OvernightNote]?
    public let syms: [String: OvernightSym]?
    enum CodingKeys: String, CodingKey { case on, targetSession = "target_session", label, notes, syms }
}

public struct Tick: Decodable, Equatable, Sendable {
    public let ts: Millis
    public let et: String?                    // "15:54:55" (box wall clock, ET)
    public let session: String?               // "2026-12-08"
    public let spots: [String: Spot]
    public let vix: Spot?
    public let trades: [TickTrade]
    public let openN: Int?, openPnl: Double?, postedN: Int?, postedPnl: Double?
    public let feeds: TickFeeds?
    public let caps: [String: Millis]         // newest capture time per symbol; page refetches cap when newer than what it holds
    public let cadenceS: Double?
    public let itm: ItmBudget?
    public let gexLive: [String: GexLive]?
    public let histT: [String: Millis]?
    public let overnight: OvernightState?
    enum CodingKeys: String, CodingKey {
        case ts, et, session, spots, vix, trades, openN = "open_n", openPnl = "open_pnl", postedN = "posted_n", postedPnl = "posted_pnl"
        case feeds, caps, cadenceS = "cadence_s", itm, gexLive = "gex_live", histT = "hist_t", overnight
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        ts = try c.decode(Millis.self, forKey: .ts)
        et = try c.decodeIfPresent(String.self, forKey: .et)
        session = try c.decodeIfPresent(String.self, forKey: .session)
        spots = try c.decodeIfPresent([String: Spot].self, forKey: .spots) ?? [:]
        vix = try c.decodeIfPresent(Spot.self, forKey: .vix)
        trades = try c.decodeIfPresent([TickTrade].self, forKey: .trades) ?? []
        openN = try c.decodeIfPresent(Int.self, forKey: .openN)
        openPnl = try c.decodeIfPresent(Double.self, forKey: .openPnl)
        postedN = try c.decodeIfPresent(Int.self, forKey: .postedN)
        postedPnl = try c.decodeIfPresent(Double.self, forKey: .postedPnl)
        feeds = try c.decodeIfPresent(TickFeeds.self, forKey: .feeds)
        caps = try c.decodeIfPresent([String: Millis].self, forKey: .caps) ?? [:]
        cadenceS = try c.decodeIfPresent(Double.self, forKey: .cadenceS)
        itm = try c.decodeIfPresent(ItmBudget.self, forKey: .itm)
        gexLive = try c.decodeIfPresent([String: GexLive].self, forKey: .gexLive)
        histT = try c.decodeIfPresent([String: Millis].self, forKey: .histT)
        overnight = try c.decodeIfPresent(OvernightState.self, forKey: .overnight)
    }
}

// MARK: - 1b. Wire models: capture (tick.cap, /api/live, state/SYM)

public struct Wall: Codable, Equatable, Sendable { public let strike: Double, gex: Double }
public struct WallPair: Codable, Equatable, Sendable {
    public let callWall: Wall?, putWall: Wall?, netGex: Double?
    enum CodingKeys: String, CodingKey { case callWall = "call_wall", putWall = "put_wall", netGex = "net_gex" }
}
public struct CapLevels: Codable, Equatable, Sendable {
    public let all: WallPair?
    public let zeroDte: WallPair?
    enum CodingKeys: String, CodingKey { case all, zeroDte = "0dte" }
}

/// One strike of the 0DTE chain.
/// GEX units (levels.py:3-5): dollars of dealer hedging per $1 underlying move.
/// Calls are positive and puts are negative (dealers long calls, short puts). There is no DEX column; `da` is delta-adjusted gamma.
public struct ChartRow: Codable, Equatable, Sendable, Identifiable {
    public let k: Double
    public let gex: Double?, da: Double?          // scope-selected (0DTE) values
    public let gex0: Double?, da0: Double?        // explicit 0DTE
    public let gex15: Double?, da15: Double?      // 1-5 DTE context (/api/live only)
    public let coi: Double?, poi: Double?         // call/put open interest
    public var id: Double { k }
    public var gexValue: Double { gex ?? gex0 ?? 0 }
    public var daValue: Double { da ?? da0 ?? 0 }
}

public struct TimelinePoint: Codable, Equatable, Sendable {
    public let t: Millis, spot: Double?, net: Double?, flip: Double?, flipSrc: String?, cw: Double?, pw: Double?
    public let gexNear: Double?, daNear: Double?
    enum CodingKeys: String, CodingKey { case t, spot, net, flip, flipSrc = "flip_src", cw, pw, gexNear = "gex_near", daNear = "da_near" }
}

/// state.heat and the gamma-map heat: strikes × captures, values in $M. `gex[time][strike]`.
public struct StrikeHeat: Codable, Equatable, Sendable {
    public let strikes: [Double]
    public let times: [Millis]
    public let spot: [Double?]
    public let gex: [[Double?]]
    public let da: [[Double?]]?
}
public struct HeatColumn: Codable, Equatable, Sendable {
    public let t: Millis, spot: Double?
    public let col: [String: [Double]]            // strike -> [gex_M, da_M]
}
public struct CtxAll: Codable, Equatable, Sendable {
    public let net: Double?, flip: Double?, netGex: Double?, serverNetGex: Double?, serverFlip: Double?, note: String?
    enum CodingKeys: String, CodingKey { case net, flip, netGex = "net_gex", serverNetGex = "server_net_gex", serverFlip = "server_flip", note }
}

/// tick.cap — the per-capture bundle the box pushes (livepush.py build_cap). Also the shape of data/state/SYM (superset).
public struct Capture: Codable, Equatable, Sendable {
    public let symbol: String
    public let capturedAt: Millis
    public let spot: Double
    public let netGex: Double?, netDa: Double?
    public let flip: Double?, flipSrc: String?
    public let zExpiry: String?, zN: Int?, n: Int?
    public let gammaScope: String?
    public let ctxAll: CtxAll?
    public let note: String?
    public let chart: [ChartRow]
    public let levels: CapLevels?
    public let tl: TimelinePoint?
    public let heat: HeatColumn?
    // overnight-only
    public let session: String?, targetSession: String?, overnight: Bool?, label: String?
    enum CodingKeys: String, CodingKey {
        case symbol, capturedAt = "captured_at", spot, netGex = "net_gex", netDa = "net_da", flip, flipSrc = "flip_src"
        case zExpiry = "z_expiry", zN = "z_n", n, gammaScope = "gamma_scope", ctxAll = "ctx_all", note, chart, levels, tl, heat
        case session, targetSession = "target_session", overnight, label
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        symbol = try c.decode(String.self, forKey: .symbol)
        capturedAt = try c.decode(Millis.self, forKey: .capturedAt)
        spot = try c.decode(Double.self, forKey: .spot)
        netGex = try c.decodeIfPresent(Double.self, forKey: .netGex)
        netDa = try c.decodeIfPresent(Double.self, forKey: .netDa)
        flip = try c.decodeIfPresent(Double.self, forKey: .flip)
        flipSrc = try c.decodeIfPresent(String.self, forKey: .flipSrc)
        zExpiry = try c.decodeIfPresent(String.self, forKey: .zExpiry)
        zN = try c.decodeIfPresent(Int.self, forKey: .zN)
        n = try c.decodeIfPresent(Int.self, forKey: .n)
        gammaScope = try c.decodeIfPresent(String.self, forKey: .gammaScope)
        ctxAll = try c.decodeIfPresent(CtxAll.self, forKey: .ctxAll)
        note = try c.decodeIfPresent(String.self, forKey: .note)
        chart = try c.decodeIfPresent([ChartRow].self, forKey: .chart) ?? []
        levels = try c.decodeIfPresent(CapLevels.self, forKey: .levels)
        tl = try c.decodeIfPresent(TimelinePoint.self, forKey: .tl)
        heat = try c.decodeIfPresent(HeatColumn.self, forKey: .heat)
        session = try c.decodeIfPresent(String.self, forKey: .session)
        targetSession = try c.decodeIfPresent(String.self, forKey: .targetSession)
        overnight = try c.decodeIfPresent(Bool.self, forKey: .overnight)
        label = try c.decodeIfPresent(String.self, forKey: .label)
    }
}

/// Intraday gamma history for the ladder deltas (session hist, tick.hist). rows: strike -> [raw $Γ, Δ-adj $Γ]
public struct HistSnap: Codable, Equatable, Sendable {
    public let t: Millis, spot: Double?, net: Double?, netDa: Double?
    public let rows: [String: [Double]]
    enum CodingKeys: String, CodingKey { case t, spot, net, netDa = "net_da", rows }
}
public struct HistSnaps: Codable, Equatable, Sendable {
    public let open: HistSnap?, first: HistSnap?, close: HistSnap?, h1: HistSnap?, m5: HistSnap?
}
public struct HistColumn: Decodable, Equatable, Sendable {
    public let t: Millis, spot: Double?
    public let g: [Double?]                       // $M per strike aligned with Hist.strikes; null = no data
}
public struct Hist: Decodable, Equatable, Sendable {
    public let t: Millis?, sym: String?, day: String?, stepS: Double?
    public let strikes: [Double]
    public let cols: [HistColumn]
    public let snaps: HistSnaps?
    enum CodingKeys: String, CodingKey { case t, sym, day, stepS = "step_s", strikes, cols, snaps }
}

/// GET /api/tick?sym=SPY[&cap=<capMs>][&hist=<histMs>]  (cookie auth). Empty store: {"tick":null,"cap":null,"hist":null,...}
public struct TickResponse: Decodable, Sendable {
    public let tick: Tick?
    public let cap: Capture?
    public let hist: Hist?
    public let src: String?
    public let serverTs: Millis
    public let receivedAt: Millis?
    enum CodingKeys: String, CodingKey { case tick, cap, hist, src, serverTs = "server_ts", receivedAt = "received_at" }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        tick = try c.decodeIfPresent(Tick.self, forKey: .tick)
        cap = try c.decodeIfPresent(Capture.self, forKey: .cap)
        hist = try c.decodeIfPresent(Hist.self, forKey: .hist)
        src = try c.decodeIfPresent(String.self, forKey: .src)
        serverTs = try c.decodeIfPresent(Millis.self, forKey: .serverTs) ?? 0
        receivedAt = try c.decodeIfPresent(Millis.self, forKey: .receivedAt)
    }
}

// MARK: - 1c. Wire models: /api/live and /api/gmap (server-side ITMatrix grids)

public struct EngineSpot: Codable, Equatable, Sendable { public let price: Double, ts: Millis? }

public struct LiveGridResponse: Codable, Equatable, Sendable {            // GET /api/live/SPY[?since=<capMs>]   (lib/itm.ts liveGrid)
    public let symbol: String, refDay: String?, source: String?
    public let capturedAt: Millis?, spot: Double
    public let engineSpot: EngineSpot?
    public let priorCloseSpot: Double?
    public let netGex: Double?, netDa: Double?
    public let serverNetGex: Double?, serverFlip: Double?, cumFlip: Double?
    public let regime: String?, gammaScope: String?
    public let ctxAll: CtxAll?
    public let levels: CapLevels?
    public let chart: [ChartRow]
    public let fetchedAt: String?
    enum CodingKeys: String, CodingKey {
        case symbol, refDay = "ref_day", source, capturedAt = "captured_at", spot, engineSpot = "engine_spot"
        case priorCloseSpot = "prior_close_spot", netGex = "net_gex", netDa = "net_da"
        case serverNetGex = "server_net_gex", serverFlip = "server_flip", cumFlip = "cum_flip"
        case regime, gammaScope = "gamma_scope", ctxAll = "ctx_all", levels, chart, fetchedAt = "fetched_at"
    }
}

public struct GmapLevels: Codable, Equatable, Sendable { public let flip: Double?, king: Double?, gate: Double?, floor: Double?, ceiling: Double? }
public struct GmapGate: Codable, Equatable, Sendable { public let k: Double?, g: Double?, frac: Double?, side: String? }
public struct GmapTouch: Codable, Equatable, Sendable {
    public let name: String?
    public let level: Double?
    public let dist: Double?
    public let touch: Double?
    public let closeBeyond: Double?
    enum CodingKeys: String, CodingKey { case name, level, dist, touch, closeBeyond = "close_beyond" }
}
public struct GmapStep: Codable, Equatable, Sendable { public let k: Double, name: String? }
public struct GmapLadder: Codable, Equatable, Sendable { public let down: [GmapStep], up: [GmapStep], text: String? }
public struct GmapFlipRegime: Codable, Equatable, Sendable { public let atr: Double?, pts: Double?, side: String?, label: String?, text: String? }
public struct GmapTrailPoint: Codable, Equatable, Sendable { public let t: Millis, spot: Double?, flip: Double?, king: Double?, floor: Double?, ceiling: Double? }
public struct GmapKingDrift: Codable, Equatable, Sendable {
    public let kn: Double?, knRef: Double?, mig: Double?, rel: String?, refT: Millis?
    enum CodingKeys: String, CodingKey { case kn, knRef = "kn_ref", mig, rel, refT = "ref_t" }
}
public struct GmapHeat: Decodable, Equatable, Sendable {
    public let strikes: [Double], times: [Millis], spot: [Double?], gex: [[Double?]]
}

/// GET /api/gmap/SPY   (lib/gmap.ts) — Gamma Map engine output (zero-gamma, King/Floor/Ceiling/Gate, touch odds).
public struct GmapResponse: Decodable, Sendable {
    public let symbol: String, session: String?, refDay: String?, nextSession: Bool?
    public let closeMs: Millis?, openMs: Millis?, sessionCloseMs: Millis?
    public let spot: Double, capturedAt: Millis?, fetchedAt: String?
    public let netGex: Double?, regime: String?, map: String?, zdteShare: Double?, flipSrc: String?
    public let iv: Double?, ivSrc: String?, ivStraddle: Double?, ivTouch: Double?, ivTouchSrc: String?, touchLambda: Double?, ivStale: Bool?
    public let winStartMs: Millis?, winEndMs: Millis?, straddle: Double?, chainError: String?
    public let tMin: Double?, em1sd: Double?, atr5: Double?
    public let levels: GmapLevels?, kingG: Double?, gate: GmapGate?
    public let nodes: [[Double]]                   // [[strike, gex]] significant nodes
    public let touch: [GmapTouch]
    public let ladder: GmapLadder?, flipRegime: GmapFlipRegime?
    public let am: GmapTrailPoint?, drift: [String: Double?]?, kingDrift: GmapKingDrift?
    public let trail: [GmapTrailPoint]
    public let heat: GmapHeat?
    public let notes: [String]
    enum CodingKeys: String, CodingKey {
        case symbol, session, refDay = "ref_day", nextSession = "next_session", closeMs = "close_ms", openMs = "open_ms"
        case sessionCloseMs = "session_close_ms", spot, capturedAt = "captured_at", fetchedAt = "fetched_at", netGex = "net_gex"
        case regime, map, zdteShare = "zdte_share", flipSrc = "flip_src", iv, ivSrc = "iv_src", ivStraddle = "iv_straddle"
        case ivTouch = "iv_touch", ivTouchSrc = "iv_touch_src", touchLambda = "touch_lambda", ivStale = "iv_stale"
        case winStartMs = "win_start_ms", winEndMs = "win_end_ms", straddle, chainError = "chain_error", tMin = "T_min"
        case em1sd = "em_1sd", atr5, levels, kingG = "king_g", gate, nodes, touch, ladder, flipRegime = "flip_regime"
        case am, drift, kingDrift = "king_drift", trail, heat, notes
    }
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        symbol = try c.decode(String.self, forKey: .symbol)
        session = try c.decodeIfPresent(String.self, forKey: .session)
        refDay = try c.decodeIfPresent(String.self, forKey: .refDay)
        nextSession = try c.decodeIfPresent(Bool.self, forKey: .nextSession)
        closeMs = try c.decodeIfPresent(Millis.self, forKey: .closeMs)
        openMs = try c.decodeIfPresent(Millis.self, forKey: .openMs)
        sessionCloseMs = try c.decodeIfPresent(Millis.self, forKey: .sessionCloseMs)
        spot = try c.decode(Double.self, forKey: .spot)
        capturedAt = try c.decodeIfPresent(Millis.self, forKey: .capturedAt)
        fetchedAt = try c.decodeIfPresent(String.self, forKey: .fetchedAt)
        netGex = try c.decodeIfPresent(Double.self, forKey: .netGex)
        regime = try c.decodeIfPresent(String.self, forKey: .regime)
        map = try c.decodeIfPresent(String.self, forKey: .map)
        zdteShare = try c.decodeIfPresent(Double.self, forKey: .zdteShare)
        flipSrc = try c.decodeIfPresent(String.self, forKey: .flipSrc)
        iv = try c.decodeIfPresent(Double.self, forKey: .iv)
        ivSrc = try c.decodeIfPresent(String.self, forKey: .ivSrc)
        ivStraddle = try c.decodeIfPresent(Double.self, forKey: .ivStraddle)
        ivTouch = try c.decodeIfPresent(Double.self, forKey: .ivTouch)
        ivTouchSrc = try c.decodeIfPresent(String.self, forKey: .ivTouchSrc)
        touchLambda = try c.decodeIfPresent(Double.self, forKey: .touchLambda)
        ivStale = try c.decodeIfPresent(Bool.self, forKey: .ivStale)
        winStartMs = try c.decodeIfPresent(Millis.self, forKey: .winStartMs)
        winEndMs = try c.decodeIfPresent(Millis.self, forKey: .winEndMs)
        straddle = try c.decodeIfPresent(Double.self, forKey: .straddle)
        chainError = try c.decodeIfPresent(String.self, forKey: .chainError)
        tMin = try c.decodeIfPresent(Double.self, forKey: .tMin)
        em1sd = try c.decodeIfPresent(Double.self, forKey: .em1sd)
        atr5 = try c.decodeIfPresent(Double.self, forKey: .atr5)
        levels = try c.decodeIfPresent(GmapLevels.self, forKey: .levels)
        kingG = try c.decodeIfPresent(Double.self, forKey: .kingG)
        gate = try c.decodeIfPresent(GmapGate.self, forKey: .gate)
        nodes = try c.decodeIfPresent([[Double]].self, forKey: .nodes) ?? []
        touch = try c.decodeIfPresent([GmapTouch].self, forKey: .touch) ?? []
        ladder = try c.decodeIfPresent(GmapLadder.self, forKey: .ladder)
        flipRegime = try c.decodeIfPresent(GmapFlipRegime.self, forKey: .flipRegime)
        am = try c.decodeIfPresent(GmapTrailPoint.self, forKey: .am)
        drift = try c.decodeIfPresent([String: Double?].self, forKey: .drift)
        kingDrift = try c.decodeIfPresent(GmapKingDrift.self, forKey: .kingDrift)
        trail = try c.decodeIfPresent([GmapTrailPoint].self, forKey: .trail) ?? []
        heat = try c.decodeIfPresent(GmapHeat.self, forKey: .heat)
        notes = try c.decodeIfPresent([String].self, forKey: .notes) ?? []
    }
}

// MARK: - 1d. Wire models: /api/data store envelope and typed keys

/// Every /api/data value is an envelope {data, published_at, received_at, schema}; an undecodable value comes back as {error}.
public struct StoreEntry<T: Decodable & Sendable>: Decodable, Sendable {
    public let data: T?
    public let publishedAt: String?, receivedAt: String?
    public let schema: Int?
    public let error: String?
    enum CodingKeys: String, CodingKey { case data, publishedAt = "published_at", receivedAt = "received_at", schema, error }
}

/// GET /api/data?keys=meta,trades/open,... -> {"<key>": envelope | null}. Missing keys are null (dropped here).
/// ETag/If-None-Match is supported by the route: send the last ETag, a 304 means "unchanged".
public struct StoreResponse: Decodable, Sendable {
    public let entries: [String: StoreEntry<JSONValue>]
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        let raw = try c.decode([String: StoreEntry<JSONValue>?].self)
        entries = raw.compactMapValues { $0 }
    }
    public func payload<T: Decodable & Sendable>(_ type: T.Type, key: String) throws -> T? {
        guard let d = entries[key]?.data else { return nil }
        return try JSONDecoder().decode(T.self, from: JSONEncoder().encode(d))
    }
    public func publishedAt(_ key: String) -> String? { entries[key]?.publishedAt }
}

public struct FreshFeed: Codable, Equatable, Sendable {
    public let feed: String, sym: String?, ageS: Double?, limitS: Double?, stale: Bool?, dataEt: String?, crit: Bool?, why: String?, gaps: Int?
    enum CodingKeys: String, CodingKey { case feed, sym, ageS = "age_s", limitS = "limit_s", stale, dataEt = "data_et", crit, why, gaps }
}
public struct FeedFreshness: Codable, Equatable, Sendable {
    public let feeds: [FreshFeed]?, at: String?, fileAgeS: Double?, staleN: Int?, rawStaleN: Int?, otherStaleN: Int?
    public let bridge: [String: Double]?, openSyms: [String]?
    enum CodingKeys: String, CodingKey { case feeds, at, fileAgeS = "file_age_s", staleN = "stale_n", rawStaleN = "raw_stale_n", otherStaleN = "other_stale_n", bridge, openSyms = "open_syms" }
}
public struct SymbolFeed: Codable, Equatable, Sendable {
    public let capturedAt: Millis?, mode: String?, errors: Int?, spot: Double?, netGex: Double?, regime: String?, priorCloseSpot: Double?
    enum CodingKeys: String, CodingKey { case capturedAt = "captured_at", mode, errors, spot, netGex = "net_gex", regime, priorCloseSpot = "prior_close_spot" }
}
public struct TopbarEntry: Codable, Equatable, Sendable {
    public let spot: Double?, regime: String?, netGex: Double?, flip: Double?, king: Double?, kingGex: Double?
    public let cw: Double?, pw: Double?, bias: String?, biasAt: String?, openN: Int?, openPnl: Double?, mode: String?, capturedAt: Millis?
    enum CodingKeys: String, CodingKey {
        case spot, regime, netGex = "net_gex", flip, king, kingGex = "king_gex", cw, pw, bias, biasAt = "bias_at"
        case openN = "open_n", openPnl = "open_pnl", mode, capturedAt = "captured_at"
    }
}
public struct MetaFeed: Codable, Equatable, Sendable {
    public struct Proc: Codable, Equatable, Sendable { public let running: Bool?, loopRunning: Bool?, lastLogAt: String?, lastLog: String?
        enum CodingKeys: String, CodingKey { case running, loopRunning = "loop_running", lastLogAt = "last_log_at", lastLog = "last_log" } }
    public let symbols: [String: SymbolFeed]?, watcher: Proc?, publisher: Proc?, freshness: FeedFreshness?
}
public struct MetaPayload: Codable, Equatable, Sendable {      // store key "meta"
    public let symbols: [String]?, publishedAt: String?, ok: [String: Bool]?
    public let feed: MetaFeed?, topbar: [String: TopbarEntry]?
    public let watcher: JSONValue?
    enum CodingKeys: String, CodingKey { case symbols, publishedAt = "published_at", ok, feed, topbar, watcher }
}

/// store key "trades/open" (tab: Trades, Live Map). $ values are per 1 contract at mid.
public struct OpenTradeRow: Codable, Equatable, Sendable, Identifiable {
    public let id: Int, symbol: String
    public let setup: String?, cat: String?, option: String?, expiry: String?, dir: Int?
    public let entryMid: Double?, markMid: Double?, markBid: Double?, spot: Double?, markAgeS: Double?
    public let upnlMid: Double?, upnlCons: Double?, retMid: Double?, inTradeMin: Double?, opened: String?
    public let halfTaken: Bool?, mode: String?, locked: Bool?, lockPx: Double?, target: Double?, stop: Double?, hardExit: Double?
    public let tape: String?, peakRet: Double?, ratchetFloorPx: Double?, ratchetFloorRet: Double?, ratchetSlip: Double?
    public let premStopPx: Double?, toTarget: Double?, toStop: Double?
    enum CodingKeys: String, CodingKey {
        case id, symbol, setup, cat, option, expiry, dir, entryMid = "entry_mid", markMid = "mark_mid", markBid = "mark_bid", spot
        case markAgeS = "mark_age_s", upnlMid = "upnl_mid", upnlCons = "upnl_cons", retMid = "ret_mid", inTradeMin = "in_trade_min", opened
        case halfTaken = "half_taken", mode, locked, lockPx = "lock_px", target, stop, hardExit = "hard_exit", tape, peakRet = "peak_ret"
        case ratchetFloorPx = "ratchet_floor_px", ratchetFloorRet = "ratchet_floor_ret", ratchetSlip = "ratchet_slip"
        case premStopPx = "prem_stop_px", toTarget = "to_target", toStop = "to_stop"
    }
}
public struct TradesOpenPayload: Codable, Equatable, Sendable {
    public let generatedAt: String?, open: [OpenTradeRow], since: String?
    enum CodingKeys: String, CodingKey { case generatedAt = "generated_at", open, since }
}
public struct ClosedTradeRow: Codable, Equatable, Sendable, Identifiable {
    public let id: Int, day: String?, symbol: String?, setup: String?, cat: String?, source: String?, option: String?
    public let opened: String?, closed: String?, tod: String?
    public let entryMid: Double?, pnlMid: Double?, pnlCons: Double?, retMid: Double?, retCons: Double?, reason: String?
    public let pnl1cMid: Double?, pnl1cCons: Double?, tape: String?, exitBasis: String?, estExitMid: Double?
    enum CodingKeys: String, CodingKey {
        case id, day, symbol, setup, cat, source, option, opened, closed, tod, entryMid = "entry_mid", pnlMid = "pnl_mid", pnlCons = "pnl_cons"
        case retMid = "ret_mid", retCons = "ret_cons", reason, pnl1cMid = "pnl_1c_mid", pnl1cCons = "pnl_1c_cons", tape, exitBasis = "exit_basis"
        case estExitMid = "est_exit_mid"
    }
}
public struct TradesClosedPayload: Codable, Equatable, Sendable {
    public let generatedAt: String?, closed: [ClosedTradeRow], metrics: JSONValue?, since: String?
    enum CodingKeys: String, CodingKey { case generatedAt = "generated_at", closed, metrics, since }
}

public struct Bar: Decodable, Equatable, Sendable {            // wire: [t, o, h, l, c, v]
    public let t: Millis, o: Double, h: Double, l: Double, c: Double, v: Double
    public init(from decoder: Decoder) throws {
        var u = try decoder.unkeyedContainer()
        t = try u.decode(Millis.self); o = try u.decode(Double.self); h = try u.decode(Double.self)
        l = try u.decode(Double.self); c = try u.decode(Double.self); v = try u.decodeIfPresent(Double.self) ?? 0
    }
}
public struct TimeValue: Decodable, Equatable, Sendable {      // wire: [t, value]
    public let t: Millis, value: Double?
    public init(from decoder: Decoder) throws {
        var u = try decoder.unkeyedContainer()
        t = try u.decode(Millis.self)
        value = try u.decodeNil() ? nil : u.decode(Double.self)
    }
}
public struct VolRead: Codable, Equatable, Sendable {
    public let sessionHigh: Double?, sessionLow: Double?, vwap: Double?, lastPx: Double?, cumV: Double?, nBars: Int?, interval: String?
    public let rvolCum: Double?, rvol5: Double?, dayType: String?, poc: Double?, hvn: [Double]?
    enum CodingKeys: String, CodingKey {
        case sessionHigh = "session_high", sessionLow = "session_low", vwap, lastPx = "last_px", cumV = "cum_v", nBars = "n_bars", interval
        case rvolCum = "rvol_cum", rvol5, dayType = "day_type", poc, hvn
    }
}
public struct BarsPayload: Decodable, Equatable, Sendable {    // store key "bars/SPY"
    public let symbol: String?, session: String?, interval: String?, source: String?, live: Bool?
    public let bars: [Bar], vwap: [TimeValue]?, vol: VolRead?
    public let rvol: [TimeValue]?, baselineN: Int?
    public init(from decoder: Decoder) throws {
        enum K: String, CodingKey { case symbol, session, interval, source, live, bars, vwap, vol, rvol, baselineN = "baseline_n" }
        let c = try decoder.container(keyedBy: K.self)
        symbol = try c.decodeIfPresent(String.self, forKey: .symbol); session = try c.decodeIfPresent(String.self, forKey: .session)
        interval = try c.decodeIfPresent(String.self, forKey: .interval); source = try c.decodeIfPresent(String.self, forKey: .source)
        live = try c.decodeIfPresent(Bool.self, forKey: .live)
        bars = try c.decodeIfPresent([Bar].self, forKey: .bars) ?? []
        vwap = try c.decodeIfPresent([TimeValue].self, forKey: .vwap); vol = try c.decodeIfPresent(VolRead.self, forKey: .vol)
        rvol = try c.decodeIfPresent([TimeValue].self, forKey: .rvol)
        baselineN = try c.decodeIfPresent(Int.self, forKey: .baselineN)
    }
}

public struct KingNode: Codable, Equatable, Sendable {
    public let strike: Double, gex: Double
    public let map: String?, zdteShare: Double?, prominence: Double?, share: Double?, dist: Double?, window: Double?
    enum CodingKeys: String, CodingKey { case strike, gex, map, zdteShare = "zdte_share", prominence, share, dist, window }
}
public struct ImpliedMoveZero: Codable, Equatable, Sendable {
    public let expiry: String?, atmStrike: Double?, callMid: Double?, putMid: Double?, atmIv: Double?, straddle: Double?
    public let straddleMovePct: Double?, iv1sdMove: Double?, tYears: Double?, dte: Int?
    enum CodingKeys: String, CodingKey {
        case expiry, atmStrike = "atm_strike", callMid = "call_mid", putMid = "put_mid", atmIv = "atm_iv", straddle
        case straddleMovePct = "straddle_move_pct", iv1sdMove = "iv_1sd_move", tYears = "T_years", dte
    }
}
public struct ImpliedMove: Codable, Equatable, Sendable { public let zero: ImpliedMoveZero? }
public struct StateLevels: Codable, Equatable, Sendable {
    public struct Group: Codable, Equatable, Sendable {
        public let regime: String?, callWall: Wall?, putWall: Wall?
        enum CodingKeys: String, CodingKey { case regime, callWall = "call_wall", putWall = "put_wall" }
    }
    public let all: Group?, zeroDte: Group?, oneToFiveDte: Group?
    enum CodingKeys: String, CodingKey { case all, zeroDte = "0dte", oneToFiveDte = "1_5dte" }
}
/// store key "state/SPY" — the box's full per-symbol analysis (hero, heat map, timeline). Subset typed; the rest is Phase 2 (Gamma Map tab).
public struct StatePayload: Codable, Equatable, Sendable {
    public let symbol: String, mode: String?, session: String?, refDay: String?, computedAt: String?, capturedAt: Millis?
    public let spot: Double?, engineSpot: EngineSpot?, priorCloseSpot: Double?, netGex: Double?, netDa: Double?
    public let serverNetGex: Double?, serverFlip: Double?, regime: String?, zeroGamma: Double?, zeroGammaAll: [Double]?, zeroGamma05dte: [Double]?
    public let levels: StateLevels?, impliedMove: ImpliedMove?, chart: [ChartRow]?, kingNode: KingNode?
    public let timeline: [TimelinePoint]?, heat: StrikeHeat?, notes: [String]?
    enum CodingKeys: String, CodingKey {
        case symbol, mode, session, refDay = "ref_day", computedAt = "computed_at", capturedAt = "captured_at", spot
        case engineSpot = "engine_spot", priorCloseSpot = "prior_close_spot", netGex = "net_gex", netDa = "net_da"
        case serverNetGex = "server_net_gex", serverFlip = "server_flip", regime, zeroGamma = "zero_gamma", zeroGammaAll = "zero_gamma_all", zeroGamma05dte = "zero_gamma_0_5dte"
        case levels, impliedMove = "implied_move", chart, kingNode = "king_node", timeline, heat, notes
    }
}

public struct ScanSymbol: Codable, Equatable, Sendable {
    public let t: Millis?, spot: Double?, net: Double?, em: Double?, flip: Double?
    public let cw: [Double]?, pw: [Double]?              // [strike, gex]
    public let magnet: JSONValue?, daNear: Double?, gexNear: Double?, scannedAt: String?
    enum CodingKeys: String, CodingKey { case t, spot, net, em, flip, cw, pw, magnet, daNear = "da_near", gexNear = "gex_near", scannedAt = "scanned_at" }
}
public struct ScanPayload: Codable, Equatable, Sendable { public let symbols: [String: ScanSymbol], scannedAt: String?
    enum CodingKeys: String, CodingKey { case symbols, scannedAt = "scanned_at" } }

/// GET /api/leader — failover chip. leader nil = nobody holds the lock; ttl_ms -2 = no lock key.
public struct LeaderStatus: Codable, Equatable, Sendable {
    public let leader: String?, epoch: Int?, ttlMs: Int?, want: String?, stateAgeS: Int?, quota: Bool?, error: String?, at: Millis?
    enum CodingKeys: String, CodingKey { case leader, epoch, ttlMs = "ttl_ms", want, stateAgeS = "state_age_s", quota, error, at }
}
/// GET /api/health — public. Safe to call without a cookie; reveals booleans only.
public struct HealthResponse: Codable, Equatable, Sendable {
    public struct Configured: Codable, Equatable, Sendable {
        public let password: Bool, authSecret: Bool, ingestSecret: Bool, itmKey: Bool, store: String, redis: Bool
        enum CodingKeys: String, CodingKey { case password, authSecret = "auth_secret", ingestSecret = "ingest_secret", itmKey = "itm_key", store, redis }
    }
    public let ok: Bool, configured: Configured
}
/// POST /api/login {password} -> 200 {ok:true} + Set-Cookie ng_session (30 d), 401 {error}.   POST /api/logout clears it.
public struct LoginRequest: Codable, Sendable { public let password: String; public init(password: String) { self.password = password } }
public struct OkResponse: Codable, Sendable { public let ok: Bool?, error: String? }

/// GET /api/strategy/swap — READ ONLY in the iOS app. POST/ack/pending routes can change live strategy; never call from the app.
public struct SwapCmd: Codable, Equatable, Sendable {
    public let id: String?, profile: String?, entry: String?, entryActive: String?, setup: String?, action: String?
    public let requestedAt: String?, reason: String?, status: String?, appliedAt: String?, from: String?, active: String?
    public let changed: Bool?, ok: Bool?, error: String?, message: String?, published: Bool?
    enum CodingKeys: String, CodingKey {
        case id, profile, entry, entryActive = "entry_active", setup, action, requestedAt = "requested_at", reason, status
        case appliedAt = "applied_at", from, active, changed, ok, error, message, published
    }
}

/// GET /api/strategy/swap -> {"pending": SwapCmd | null}
public struct SwapResponse: Decodable, Sendable { public let pending: SwapCmd?, error: String? }

// MARK: - 3. Pure helpers (ported 1:1 from the web code; cited in API_BRIDGE_SPEC.md)

public enum Fmt {
    /// GammaLadder.tsx:20 "cg": 32.42M · −9.75M · 163,617 · 0
    public static func cg(_ v: Double?) -> String {
        guard let v, v.isFinite else { return "" }
        let a = abs(v), s = v < 0 ? "−" : ""
        if a >= 1e9 { return s + String(format: "%.2f", a / 1e9) + "B" }
        if a >= 1e6 { return s + String(format: "%.2f", a / 1e6) + "M" }
        if a >= 1e3 { return s + String(format: "%.2f", a / 1e3) + "K" }
        return a < 0.5 ? "0" : s + String(Int(a.rounded(.toNearestOrAwayFromZero)))
    }
    static func grouped(_ x: Double) -> String {
        var s = String(Int(x)), out = ""
        while s.count > 3 { out = "," + s.suffix(3) + out; s = String(s.dropLast(3)) }
        return s + out
    }
    /// fmt.ts:1 money(): +$248M · −$2.48B · +$157M
    public static func money(_ x: Double?, signed: Bool = true) -> String {
        guard let x, x.isFinite else { return "—" }
        let a = abs(x)
        let s = a >= 1e9 ? String(format: "%.2f", a / 1e9) + "B" : a >= 1e6 ? String(format: "%.0f", a / 1e6) + "M" : a >= 1e3 ? String(format: "%.0f", a / 1e3) + "K" : String(format: "%.0f", a)
        return (x < 0 ? "−" : signed ? "+" : "") + "$" + s
    }
    /// fmt.ts:7 px()
    public static func px(_ x: Double?, _ d: Int = 2) -> String {
        guard let x, x.isFinite else { return "—" }
        let f = NumberFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.numberStyle = .decimal
        f.usesGroupingSeparator = true; f.groupingSeparator = ","; f.minimumFractionDigits = d; f.maximumFractionDigits = d
        return f.string(from: NSNumber(value: x)) ?? String(format: "%.\(d)f", x)
    }
    /// fmt.ts:11 sgn()
    public static func sgn(_ x: Double?, _ d: Int = 2) -> String {
        guard let x, x.isFinite else { return "—" }
        return (x > 0 ? "+" : x < 0 ? "−" : "") + String(format: "%.\(d)f", abs(x))
    }
    /// fmt.ts:41 compact()
    public static func compact(_ x: Double?, _ d: Int = 1) -> String {
        guard let x, x.isFinite else { return "—" }
        let a = abs(x)
        let s = a >= 1e9 ? String(format: "%.2f", a / 1e9) + "B" : a >= 1e6 ? String(format: "%.\(d)f", a / 1e6) + "M" : a >= 1e3 ? String(format: "%.0f", a / 1e3) + "K" : String(format: "%.0f", a)
        return (x < 0 ? "−" : "") + s
    }
    /// fmt.ts:20 etTime(): "3:54 PM ET"
    public static func etTime(_ ms: Millis?, seconds: Bool = false) -> String {
        guard let ms else { return "—" }
        let f = DateFormatter(); f.locale = Locale(identifier: "en_US_POSIX"); f.timeZone = TimeZone(identifier: "America/New_York")
        f.dateFormat = seconds ? "h:mm:ss a" : "h:mm a"
        return f.string(from: Date(timeIntervalSince1970: Double(ms) / 1000)) + " ET"
    }
    /// ISO-8601 timestamp as a readable local date and time.
    public static func when(_ iso: String?) -> String {
        guard let iso, !iso.isEmpty else { return "—" }
        let parser = ISO8601DateFormatter()
        parser.formatOptions = [.withInternetDateTime]
        guard let date = parser.date(from: iso) else { return iso }
        let out = DateFormatter()
        out.locale = Locale(identifier: "en_US")
        out.dateStyle = .medium
        out.timeStyle = .short
        return out.string(from: date)
    }
    /// fmt.ts:32 ago(): "12s ago" · "5m ago" · "3h ago" · "2d ago"
    public static func ago(_ ms: Millis?, now: Millis) -> String {
        guard let ms, ms != 0 else { return "" }
        let s = Int((Double(now - ms) / 1000).rounded())
        if s < 90 { return "\(s)s ago" }
        if s < 5400 { return "\(Int((Double(s) / 60).rounded()))m ago" }
        if s < 172800 { return "\(Int((Double(s) / 3600).rounded()))h ago" }
        return "\(Int((Double(s) / 86400).rounded()))d ago"
    }
}

/// One strike, now vs a baseline (gchange.ts:46 calcChange, :56 pctText).
public struct GammaChange: Codable, Equatable, Sendable {
    public let pct: Double?       // change in SIZE (|now| vs |base|); nil for "new"
    public let usd: Double        // |now|-|base|, or signed now-base for "flip"
    public let kind: ChangeKind
    public static func floorFor(maxAbsBase: Double) -> Double { max(20000, 0.01 * maxAbsBase) }     // gchange.ts:42
    public static func calc(now: Double?, base: Double?, floor: Double) -> GammaChange? {
        guard let now, let base, now.isFinite, base.isFinite else { return nil }
        let a = abs(base), b = abs(now)
        if a < floor && b < floor { return nil }
        if a < floor { return GammaChange(pct: nil, usd: b - a, kind: .new) }
        let pct = (b - a) / a
        if base * now < 0 && b >= floor { return GammaChange(pct: pct, usd: now - base, kind: .flip) }
        return GammaChange(pct: pct, usd: b - a, kind: abs(pct) < 0.005 ? .flat : pct > 0 ? .up : .down)
    }
    /// "▲ +65%" · "▼ −45%" · "NEW" · "⇄ flip" · "· 0%"
    public var pctText: String {
        switch kind {
        case .new: return "NEW"
        case .flip: return "⇄ flip"
        case .flat: return "· 0%"
        default:
            let p = (pct ?? 0) * 100
            let s = abs(p) > 999 ? ">999%" : (abs(p) >= 10 ? "\(Int(abs(p).rounded()))%" : String(format: "%.1f", abs(p)) + "%")
            return (p >= 0 ? "▲ +" : "▼ −") + s
        }
    }
    /// "+59.44M" / "−3.10M" / "+287,176"; empty for flat (GammaLadder.tsx:213)
    public var usdText: String { kind == .flat ? "" : (usd >= 0 ? "+" : "") + Fmt.cg(usd) }
}

public enum GammaMath {
    public struct KV { public let k: Double, v: Double; public init(k: Double, v: Double) { self.k = k; self.v = v } }
    public struct Levels: Equatable, Sendable { public var flip: Double?, king: Double?, kingG: Double?, floor: Double?, ceiling: Double? }

    /// maptools.ts re-priced flip. Nil unless time to the close is at least 15 minutes.
    /// Positions are strike GEX divided by Black-Scholes gamma at each trial spot, then the cumulative crossing nearest spot.
    public static func repricedFlip(rows: [ChartRow], spot: Double, iv: Double, years: Double) -> Double? {
        let minimum = 15.0 * 60 / (365 * 86400)
        guard spot > 0, iv > 0, years >= minimum else { return nil }
        var best: (distance: Double, flip: Double)?
        for step in -100...100 {
            let trial = spot * (1 + 0.0005 * Double(step))
            var weights: [KV] = []
            for row in rows {
                guard let gex = row.gex, let gamma = bsGamma(spot: trial, strike: row.k, iv: iv, years: years), gamma != 0 else { continue }
                weights.append(KV(k: row.k, v: gex / (gamma * trial * trial)))
            }
            guard let flip = cumFlip(weights, spot: trial, maxd: trial * 0.05) else { continue }
            let distance = abs(flip - spot)
            if best == nil || distance < best!.distance { best = (distance, flip) }
        }
        return best?.flip
    }

    static func bsGamma(spot: Double, strike: Double, iv: Double, years: Double) -> Double? {
        guard spot > 0, strike > 0, iv > 0, years > 0 else { return nil }
        let root = iv * years.squareRoot()
        let d1 = log(spot / strike) / root + 0.5 * root
        let density = exp(-0.5 * d1 * d1) / (2 * Double.pi).squareRoot()
        let gamma = density / (spot * root)
        return gamma.isFinite && gamma > 0 ? gamma : nil
    }

    /// maptools.ts:99 cumFlip — cumulative 0DTE gamma, zero crossing nearest spot within maxd (linear interpolation between strikes).
    public static func cumFlip(_ rows: [KV], spot: Double, maxd: Double) -> Double? {
        var cum = 0.0, prev: Double? = nil, best: Double? = nil
        for r in rows.sorted(by: { $0.k < $1.k }) {
            let nw = cum + r.v
            if let p = prev, cum != 0, (cum < 0) != (nw < 0) {
                let x = p + ((r.k - p) * abs(cum)) / (abs(cum) + abs(nw))
                if abs(x - spot) <= maxd, best == nil || abs(x - spot) < abs(best! - spot) { best = x }
            }
            cum = nw; prev = r.k
        }
        return best
    }
    /// maptools.ts:117 levelsOf — King = max |gex| within ±win; Floor/Ceiling = most negative below / most positive above (≤3%); Flip = cumFlip within 5%.
    public static func levelsOf(_ rows: [KV], spot: Double, win: Double) -> Levels {
        let near = rows.filter { abs($0.k - spot) <= win }
        let king = near.isEmpty ? nil : near.dropFirst().reduce(near[0]) { abs($1.v) > abs($0.v) ? $1 : $0 }
        let w3 = rows.filter { abs($0.k / spot - 1) <= 0.03 }
        let below = w3.filter { $0.k < spot && $0.v < 0 }, above = w3.filter { $0.k > spot && $0.v > 0 }
        let floor = below.isEmpty ? nil : below.dropFirst().reduce(below[0]) { $1.v < $0.v ? $1 : $0 }.k
        let ceiling = above.isEmpty ? nil : above.dropFirst().reduce(above[0]) { $1.v > $0.v ? $1 : $0 }.k
        return Levels(flip: cumFlip(rows, spot: spot, maxd: spot * 0.05), king: king?.k, kingG: king?.v, floor: floor, ceiling: ceiling)
    }
    /// gamma.ts:10 kingNode — dominant |GEX| strike within ±1.5 implied moves (0DTE map when 0DTE > 50% of |GEX|).
    /// The hero only searches `cap.chart`, which livepush builds at ±4% of spot (livepush.py:280). A node outside that band is never King.
    public static func kingNode(_ rows: [ChartRow], spot: Double, em: Double?) -> KingNode? {
        guard !rows.isEmpty, spot != 0 else { return nil }
        let band = rows.filter { abs($0.k / spot - 1) <= 0.04 }
        guard !band.isEmpty else { return nil }
        let w = (em ?? 0) != 0 ? 1.5 * em! : spot * 0.012
        let win = band.filter { abs($0.k - spot) <= w }
        guard !win.isEmpty else { return nil }
        let gsum = win.reduce(0) { $0 + abs($1.gex ?? 0) }, gabs = gsum == 0 ? 1.0 : gsum
        let zabs = win.reduce(0) { $0 + abs($1.gex0 ?? 0) }
        let zshare = zabs / gabs
        let use0 = zshare > 0.5
        func f(_ r: ChartRow) -> Double { use0 ? (r.gex0 ?? 0) : (r.gex ?? 0) }
        let srt = win.sorted { abs(f($0)) > abs(f($1)) }
        let top = srt[0]
        let second = srt.count > 1 ? abs(f(srt[1])) : 0
        let totRaw = win.reduce(0) { $0 + abs(f($1)) }
        let tot = totRaw == 0 ? 1 : totRaw
        return KingNode(strike: top.k, gex: f(top), map: use0 ? "0dte" : "all", zdteShare: zshare,
                        prominence: abs(f(top)) / max(second, 1), share: abs(f(top)) / tot, dist: top.k - spot, window: nil)
    }
    /// maptools.ts:17 touchProb — driftless barrier-hit probability: 2·N(−|ln(L/S)| / (σ√T)). The right-hand % column of the ladder.
    public static func touchProb(spot: Double?, level: Double?, iv: Double?, t: Double?) -> Double? {
        guard let S = spot, let L = level, S > 0, L > 0 else { return nil }
        if abs(L - S) < 1e-9 { return 1 }
        guard let t, t > 0 else { return 0 }
        guard let iv, iv > 0 else { return nil }
        return min(1, 2 * (1 - ncdf(abs(log(L / S)) / (iv * t.squareRoot()))))
    }
    /// Abramowitz-Stegun 7.1.26 (|err| < 1.5e-7), same as maptools.ts:7
    public static func ncdf(_ x: Double) -> Double {
        let z = x / 2.0.squareRoot(), s: Double = z < 0 ? -1 : 1, a = abs(z), t = 1 / (1 + 0.3275911 * a)
        let y = 1 - (((((1.061405429 * t - 1.453152027) * t) + 1.421413741) * t - 0.284496736) * t + 0.254829592) * t * exp(-a * a)
        return 0.5 * (1 + s * y)
    }
    /// time to the 0DTE close in years, as GammaLadder.tsx:86
    public static func yearsToClose(closeMs: Millis?, now: Millis) -> Double {
        guard let c = closeMs else { return 0 }
        return Double(max(c - now, 0)) / 1000 / (365 * 86400)
    }
}

// MARK: - Market calendar (lib/market.ts, mirrors gamma/config.py)

public enum SessionCode: String, Codable, Sendable { case rth = "RTH", pre = "PRE", ah = "AH", closed = "CLOSED" }

public enum MarketCalendar {
    /// lib/market.ts:2. Early closes (maptools.ts:4: 2026-12-24 13:00, 2027-11-26 13:00) are NOT applied by sessionOf.
    public static let holidays: Set<String> = [
        "2026-01-01", "2026-01-19", "2026-02-16", "2026-04-03", "2026-05-25", "2026-06-19", "2026-07-03", "2026-09-07", "2026-11-26", "2026-12-25",
        "2027-01-01", "2027-01-18", "2027-02-15", "2027-03-26", "2027-05-31", "2027-06-18", "2027-07-05", "2027-09-06", "2027-11-25", "2027-12-24",
    ]
    static let ny = TimeZone(identifier: "America/New_York")!
    public static func etParts(_ d: Date) -> (date: String, hm: Int, weekday: Int) {
        var cal = Calendar(identifier: .gregorian); cal.timeZone = ny
        let c = cal.dateComponents([.year, .month, .day, .hour, .minute, .weekday], from: d)
        return (String(format: "%04d-%02d-%02d", c.year!, c.month!, c.day!), c.hour! * 100 + c.minute!, c.weekday!)
    }
    public static func sessionOf(_ d: Date = Date()) -> SessionCode {
        let p = etParts(d)
        if p.weekday == 1 || p.weekday == 7 || holidays.contains(p.date) { return .closed }
        if p.hm >= 930 && p.hm <= 1615 { return .rth }          // NB: 16:15 end, not 16:00 (index options trade to 16:15)
        if p.hm >= 400 && p.hm < 930 { return .pre }
        if p.hm > 1615 && p.hm <= 2000 { return .ah }
        return .closed
    }

    /// Next 4:00 PM ET close after `date`. Used when a fixture close is already in the past, so touch odds are not all zero.
    public static func nextCloseMillis(after date: Date = Date()) -> Millis {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = ny
        var day = date
        for _ in 0..<10 {
            let parts = etParts(day)
            let open = parts.weekday != 1 && parts.weekday != 7 && !holidays.contains(parts.date)
            var components = cal.dateComponents([.year, .month, .day], from: day)
            components.hour = 16
            components.minute = 0
            components.second = 0
            if open, let close = cal.date(from: components), close > date {
                return Millis(close.timeIntervalSince1970 * 1000)
            }
            day = cal.date(byAdding: .day, value: 1, to: day) ?? day.addingTimeInterval(86400)
        }
        return Millis(date.addingTimeInterval(6 * 3600).timeIntervalSince1970 * 1000)
    }
}
extension MarketStatus {
    public init(_ s: SessionCode) {
        switch s { case .rth: self = .open; case .pre: self = .pre; case .ah: self = .after; case .closed: self = .closed }
    }
}

// MARK: - 2. View models

public enum Severity: String, Codable, Sendable { case ok, warn, bad, neutral }

/// Status strip: capture age, "Ns lag", engine ON/OFF, market state, feed health, ITM budget, leader.
public struct TelemetryHeader: Equatable, Sendable {
    public var captureAgeSeconds: Int?          // now - cap.captured_at
    public var captureLabel: String             // "3:54:59 PM ET · 6s ago"
    public var tickLagSeconds: Int?             // round((server_ts - tick.ts + (now - recvAt)) / 1000)   (live.ts:46, :118; StatusBar.tsx:35)
    public var lagSeverity: Severity            // >30 bad, >8 warn, else ok  (StatusBar.tsx:45)
    public var engine: EngineState              // ON only while the overnight watcher is pushing (tick.overnight.on)
    public var market: MarketStatus
    public var criticalFeeds: Int               // tick.feeds.stale_n (+ bar-file gaps from meta)
    public var idleFeeds: Int                   // tick.feeds.other_n
    public var feedLabel: String                // "feeds · 13 critical · 89 idle" / "feeds ok"
    public var itm: ItmBudget?
    public var leader: String?
    public var overnightLabel: String?
    public var isStaleBox: Bool                 // meta/state capture older than 15 min (Dashboard.tsx:100)

    /// serverTs = TickResponse.server_ts; recvAt = DEVICE clock (ms) when that response arrived; now = DEVICE clock (ms).
    /// Lag therefore ignores device/server clock skew exactly like the web (live.ts:46,118).
    public static func make(tick: Tick?, serverTs: Millis?, recvAt: Millis?, cap: Capture?, meta: MetaPayload?,
                            leader: LeaderStatus?, now: Millis) -> TelemetryHeader {
        var lag: Int? = nil
        if let t = tick, let r = recvAt {
            let ageAtRecv = max(0, (serverTs ?? r) - t.ts)
            lag = Int((Double(ageAtRecv + (now - r)) / 1000).rounded())
        }
        let sev: Severity = lag == nil ? .neutral : (lag! > 30 ? .bad : lag! > 8 ? .warn : .ok)
        let fr = meta?.feed?.freshness
        let metaCrit = (fr?.feeds ?? []).filter { ($0.crit ?? false) && ($0.stale ?? false) && $0.feed != "bars_rh" }.count
        let gaps = (fr?.feeds ?? []).filter { $0.feed == "bars_rh" && ($0.gaps ?? 0) > 0 }.count
        let liveHas = !(tick?.feeds?.items.isEmpty ?? true)
        let crit = (liveHas ? tick!.feeds!.staleN : metaCrit) + gaps
        let idle = liveHas ? tick!.feeds!.otherN : (fr?.otherStaleN ?? 0)
        let capAge = cap.map { max(0, Int((Double(now - $0.capturedAt) / 1000).rounded())) }
        let capLabel = cap.map { Fmt.etTime($0.capturedAt, seconds: true) + " · " + Fmt.ago($0.capturedAt, now: now) } ?? "—"
        let label = "feeds" + (crit > 0 ? " · \(crit) critical" : " ok") + (idle > 0 ? " · \(idle) idle" : "")
        let session = MarketCalendar.sessionOf(Date(timeIntervalSince1970: Double(now) / 1000))
        return TelemetryHeader(captureAgeSeconds: capAge, captureLabel: capLabel, tickLagSeconds: lag, lagSeverity: sev,
                               engine: (tick?.overnight?.on ?? false) ? .on : .off, market: MarketStatus(session),
                               criticalFeeds: crit, idleFeeds: idle, feedLabel: label, itm: tick?.itm, leader: leader?.leader,
                               overnightLabel: tick?.overnight?.label, isStaleBox: false)
    }
}

public struct SparkPoint: Equatable, Sendable { public let t: Millis, close: Double }

public struct SummaryCard: Equatable, Sendable {
    public let title: String          // "0DTE net GEX"
    public let value: String          // "+$248M"
    public let subtitle: String       // "context: all-expiry −$913M"
    public let tone: Severity         // ok = positive/teal, bad = negative/red, neutral = purple/gold
}

/// Hero panel: spot, change vs prior close, regime, sparkline, and the four KPI cards (Dashboard.tsx:70-205).
public struct TickerSummary: Equatable, Sendable {
    public var symbol: String
    public var session: String?
    public var spot: Double?
    public var change: Double?                 // spot - prior_close_spot
    public var changePct: Double?
    public var priorClose: Double?
    public var regime: GammaRegime
    public var playbook: String
    public var sessionHigh: Double?, sessionLow: Double?
    public var sparkline: [SparkPoint]
    public var netGexCard: SummaryCard, netDagCard: SummaryCard, zeroGammaCard: SummaryCard, kingCard: SummaryCard
    public var callWall: Double?, putWall: Double?

    /// spot precedence (Dashboard.tsx:87): engine_spot.price ?? spot; the live tick spot overrides in HeroSpot.
    public static func make(symbol: String, cap: Capture?, state: StatePayload?, bars: BarsPayload?, liveSpot: Double?) -> TickerSummary {
        let lvA = cap?.levels?.zeroDte ?? cap?.levels?.all ?? state?.levels?.zeroDte.map { WallPair(callWall: $0.callWall, putWall: $0.putWall, netGex: nil) }
        let spot = liveSpot ?? state?.engineSpot?.price ?? cap?.spot ?? state?.spot
        let net = cap?.netGex ?? state?.netGex
        let da = cap?.netDa ?? state?.netDa
        // ITM prior_close_spot is not the previous regular close (728.08 vs ~721.05 on 2026-12-08). Do not subtract it here.
        // Day change is resolved by DayChange from a Tradier prevClose when the payload actually carries one.
        let reg = GammaRegime.from(netGex: net)
        let em = state?.impliedMove?.zero?.straddle
        let rows = cap?.chart ?? state?.chart ?? []
        let kn = spot.flatMap { GammaMath.kingNode(rows, spot: cap?.spot ?? $0, em: em) } ?? state?.kingNode
        let chainZero = state?.zeroGamma
        let ctx = cap?.ctxAll?.netGex ?? cap?.ctxAll?.net
        let spark = (bars?.bars ?? []).map { SparkPoint(t: $0.t, close: $0.c) }
        return TickerSummary(
            symbol: symbol, session: state?.session ?? cap?.zExpiry, spot: spot,
            change: nil,
            changePct: nil,
            priorClose: nil, regime: reg, playbook: reg.playbook,
            sessionHigh: bars?.vol?.sessionHigh, sessionLow: bars?.vol?.sessionLow, sparkline: spark,
            netGexCard: SummaryCard(title: "0DTE net GEX", value: Fmt.money(net), subtitle: ctx != nil ? "context: all-expiry " + Fmt.money(ctx) : "0DTE expiry only", tone: reg == .positive ? .ok : .bad),
            netDagCard: SummaryCard(title: "0DTE net DAG", value: Fmt.money(da), subtitle: "delta-adjusted · 0DTE", tone: (da ?? 0) > 0 ? .ok : .bad),
            zeroGammaCard: SummaryCard(title: "Zero γ (chain)", value: Fmt.px(chainZero), subtitle: chainZero == nil ? "not in this payload" : "chain re-priced profile", tone: .neutral),
            kingCard: SummaryCard(title: "♛ King node", value: kn.map { Fmt.px($0.strike, $0.strike.truncatingRemainder(dividingBy: 1) != 0 ? 1 : 0) } ?? "—",
                                  subtitle: kn.map { Fmt.sgn($0.dist ?? $0.strike - (spot ?? 0)) + " · 0DTE · " + String(format: "%.1f", $0.prominence ?? 0) + "× next" } ?? "no dominant node", tone: .neutral),
            callWall: lvA?.callWall?.strike, putWall: lvA?.putWall?.strike)
    }
}

/// Live open trades strip (Live.tsx): "OPEN POSITIONS · PAPER · $ per contract @ mid" + one row per trade.
public struct OpenPositionsSummary: Equatable, Sendable {
    public struct Row: Equatable, Sendable, Identifiable {
        public let id: Int
        public let symbol: String, option: String?, setup: String?, isLong: Bool
        public let entry: Double?, mark: Double?, pnl: Double?, retPct: Double?, peakRetPct: Double?
        public let markIsEstimated: Bool, minutesInTrade: Double?, toTarget: Double?, toStop: Double?, locked: Bool, halfTaken: Bool
    }
    public var rows: [Row]
    public var totalPnl: Double?              // tick.open_pnl (sum of pnl)
    public var postedN: Int, postedPnl: Double?
    public var isFlat: Bool { rows.isEmpty }
    public var totalLabel: String { isFlat ? "flat" : Fmt.money(totalPnl) }
    public static func make(tick: Tick?) -> OpenPositionsSummary {
        let r = (tick?.trades ?? []).map { t in
            Row(id: t.id, symbol: t.sym, option: t.opt, setup: t.setup, isLong: (t.dir ?? 1) >= 0, entry: t.entry, mark: t.mark, pnl: t.pnl,
                retPct: t.ret, peakRetPct: t.peakRet, markIsEstimated: t.isEstimatedMark, minutesInTrade: t.inMin,
                toTarget: t.toTarget, toStop: t.toStop, locked: t.locked ?? false, halfTaken: t.half ?? false)
        }
        return OpenPositionsSummary(rows: r, totalPnl: tick?.openPnl ?? r.compactMap { $0.pnl }.reduce(0, +), postedN: tick?.postedN ?? 0, postedPnl: tick?.postedPnl)
    }
}

/// Spot / Flip marker rows inserted between strikes (GammaLadder.tsx:146-156).
public struct GammaMarkers: Equatable, Sendable {
    public let spot: Double
    public let flip: Double?
    public enum Item: Equatable, Sendable { case strike(Double), spot(Double), flip(Double) }
    /// strikes: descending. flip marker is dropped when |flip/spot - 1| > range (2% near, 4% wide).
    public func layout(strikesDescending ks: [Double], rangePct: Double) -> [Item] {
        var out: [Item] = []
        var spotDone = false
        var flipDone = flip == nil || abs(flip! / spot - 1) > rangePct
        for k in ks {
            var marks: [Item] = []
            if !spotDone && spot > k { marks.append(.spot(spot)); spotDone = true }
            if !flipDone, let f = flip, f > k { marks.append(.flip(f)); flipDone = true }
            if marks.count == 2, let f = flip, f > spot { marks.reverse() }
            out += marks; out.append(.strike(k))
        }
        if !spotDone { out.append(.spot(spot)) }
        if !flipDone, let f = flip { out.append(.flip(f)) }
        return out
    }
}

/// One ladder row (Gamma tab). Column 1 = Raw $Γ, column 2 = Δ-adj $Γ ("DAG"), each with its change vs the chosen baseline;
/// the right-hand % is the touch probability of reaching that strike before the close.
public struct GammaStrikeRow: Equatable, Sendable, Identifiable {
    public var id: Double { strike }
    public let strike: Double
    public let badges: [StrikeBadge]                  // in K, C, F, G order — "KF" = King + Floor
    public let gex: Double?, gexChange: GammaChange?  // "163,617" "▲ +65% +59.44M"
    public let da: Double?,  daChange: GammaChange?   // secondary: "-9.75M" "▼ −45% −3.10M" / "NEW +287,176" / "⇄ flip"
    public let touchProbability: Double?              // 0...1; nil = "—"
    public let isNearestToSpot: Bool, isTopPositive: Bool, isTopNegative: Bool
    public var badgeText: String { badges.map(\.rawValue).joined() }
    public var strikeText: String { strike.truncatingRemainder(dividingBy: 1) == 0 ? String(Int(strike)) : String(format: "%.1f", strike) }
    public var touchText: String {
        guard let touchProbability else { return "—" }
        let percent = Int((touchProbability * 100).rounded())
        if percent <= 0 { return "<1%" }
        return "\(percent)%"
    }

    /// Port of the GammaLadder useMemo (GammaLadder.tsx:76-135) for the "Raw | Δ-adj" view.
    /// baseline: strike -> [raw, da] from hist.snaps (open/close/m5) or the app's own rolling ring.
    public static func build(cap: Capture, spot: Double, closeMs: Millis?, now: Millis, iv: Double?, em: Double?,
                             rangePct: Double = 0.02, baseline: [Double: [Double]]?, flip flipOverride: Double? = nil) -> (rows: [GammaStrikeRow], markers: GammaMarkers) {
        let emv = em ?? spot * 0.008
        let kv = cap.chart.map { GammaMath.KV(k: $0.k, v: $0.gex ?? 0) }
        let lv = GammaMath.levelsOf(kv, spot: spot, win: 1.5 * emv)
        let g = Dictionary(uniqueKeysWithValues: cap.chart.map { ($0.k, $0.gex ?? $0.gex0 ?? 0) })
        let d = Dictionary(uniqueKeysWithValues: cap.chart.map { ($0.k, $0.da ?? $0.da0 ?? 0) })
        let ks = cap.chart.map(\.k).filter { strike in
            abs(strike / spot - 1) <= rangePct && (abs(g[strike] ?? 0) >= 0.5 || abs(d[strike] ?? 0) >= 0.5)
        }.sorted(by: >)
        var tags: [Double: [StrikeBadge]] = [:]
        func tag(_ k: Double?, _ b: StrikeBadge) { if let k { tags[k, default: []].append(b) } }
        tag(lv.king, .king); tag(lv.ceiling, .ceiling); tag(lv.floor, .floor)
        // gate: first node (|g| >= 4% of window) strictly between spot and King with |g| >= 35% of |King g| (maptools.ts:48)
        let inN = kv.filter { abs($0.k - spot) <= 3.5 * emv }
        let gabsRaw = inN.reduce(0) { $0 + abs($1.v) }, gabs = gabsRaw == 0 ? 1 : gabsRaw
        let nodes = inN.filter { abs($0.v) >= 0.04 * gabs }
        if let kk = lv.king {
            let lo = min(spot, kk), hi = max(spot, kk), thr = abs(lv.kingG ?? 0) * 0.35
            let c = nodes.filter { $0.k > lo && $0.k < hi && $0.k != kk && abs($0.v) >= thr && abs($0.v) > 0 }
            if let best = c.min(by: { abs($0.k - spot) < abs($1.k - spot) }) { tag(best.k, .gate) }
        }
        let T = GammaMath.yearsToClose(closeMs: closeMs, now: now)
        let nearest = ks.min(by: { abs($0 - spot) < abs($1 - spot) })
        let maxAbsG = max(1, ks.compactMap { g[$0] }.map(abs).max() ?? 1), maxAbsD = max(1, ks.compactMap { d[$0] }.map(abs).max() ?? 1)
        _ = maxAbsG; _ = maxAbsD
        let gv = ks.compactMap { g[$0] }, dv = ks.compactMap { d[$0] }
        let topPosG = (gv.max() ?? 0) > 0 ? ks.first { g[$0] == gv.max() } : nil
        let topNegG = (gv.min() ?? 0) < 0 ? ks.first { g[$0] == gv.min() } : nil
        _ = dv
        // gchange.ts:changesFor — floor from the largest |baseline| over ALL baseline rows; a strike missing from the baseline counts as [0, 0]
        let baseMaxG = baseline.map { b in b.values.map { abs($0.first ?? 0) }.max() ?? 0 } ?? 0
        let baseMaxD = baseline.map { b in b.values.map { abs($0.count > 1 ? $0[1] : 0) }.max() ?? 0 } ?? 0
        let floorG = GammaChange.floorFor(maxAbsBase: baseMaxG), floorD = GammaChange.floorFor(maxAbsBase: baseMaxD)
        let rows = ks.map { k -> GammaStrikeRow in
            let b: [Double]? = baseline == nil ? nil : (baseline![k] ?? [0, 0])
            return GammaStrikeRow(strike: k, badges: tags[k] ?? [], gex: g[k], gexChange: b.flatMap { GammaChange.calc(now: g[k], base: $0.first, floor: floorG) },
                                  da: d[k], daChange: b.flatMap { GammaChange.calc(now: d[k], base: $0.count > 1 ? $0[1] : nil, floor: floorD) },
                                  touchProbability: GammaMath.touchProb(spot: spot, level: k, iv: iv, t: T),
                                  isNearestToSpot: k == nearest, isTopPositive: k == topPosG, isTopNegative: k == topNegG)
        }
        return (rows, GammaMarkers(spot: spot, flip: flipOverride ?? lv.flip))
    }
}
