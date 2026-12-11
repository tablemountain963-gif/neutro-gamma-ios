import Foundation

enum DemoTape: String, CaseIterable, Identifiable {
    case spec = "Spec 722.45"
    case dec8 = "Dec 8 close"
    case overnight = "Overnight"
    var id: String { rawValue }
}

enum FixtureBook {
    static func data(named name: String, bundle: Bundle = .main) -> Data? {
        let base = name.hasSuffix(".json") ? String(name.dropLast(5)) : name
        if let url = bundle.url(forResource: base, withExtension: "json") ?? bundle.url(forResource: base, withExtension: "json", subdirectory: "Fixtures") {
            return try? Data(contentsOf: url)
        }
        return nil
    }

    static let storeFiles: [String: String] = [
        "meta": "data_meta",
        "state/SPY": "data_state_SPY",
        "bars/SPY": "data_bars_SPY",
        "scan": "SYNTHETIC_data_scan",
        "playbook": "data_playbook",
        "signals": "data_signals",
        "journal": "data_journal",
        "docs": "data_docs",
        "trades_open": "data_trades_open",
        "trades_closed": "data_trades_closed",
        "shadows": "data_shadows",
        "uoa": "data_uoa",
        "research": "data_research",
        "belief": "data_belief",
        "landing_zones": "data_landing_zones",
        "defense": "data_defense",
        "hypotheses": "data_hypotheses",
        "t226_status": "data_t226_status",
        "strategy_book": "data_strategy_book",
        "ctx": "data_ctx",
    ]
}

struct DemoLoad {
    var response: TickResponse?
    var raw: Data?
    var gmap: GmapResponse?
    var bars: BarsPayload?
    var sessionHigh: Double?
    var sessionLow: Double?
    /// Dashboard prior from the fixture (721.14 on the spec tape). Not ITM's prior_close_spot.
    var dashboardPrior: Double?
    var footnote: String
}

enum MockDataService {
    static func load(tape: DemoTape, symbol: String) -> DemoLoad {
        if symbol == "QQQ" {
            let data = FixtureBook.data(named: "api_tick_QQQ")
            return DemoLoad(response: decode(TickResponse.self, data), raw: data, gmap: nil, bars: nil, sessionHigh: nil, sessionLow: nil, dashboardPrior: nil,
                            footnote: "QQQ close fixture. Day change stays unverified unless the payload has Tradier prevClose or the dashboard prior.")
        }
        if symbol == "IWM" {
            return DemoLoad(response: nil, raw: nil, gmap: nil, bars: nil, sessionHigh: nil, sessionLow: nil, dashboardPrior: nil,
                            footnote: "No IWM capture is in the demo fixtures.")
        }
        switch tape {
        case .spec:
            let data = FixtureBook.data(named: "SYNTHETIC_scenario_spec_snapshot_SPY")
            let extras = decode(DemoExtras.self, data)
            let bars = storePayload(BarsPayload.self, file: "data_bars_SPY", key: "bars/SPY")
            return DemoLoad(response: decode(TickResponse.self, data), raw: data, gmap: decode(GmapResponse.self, FixtureBook.data(named: "api_gmap_SPY")), bars: bars,
                            sessionHigh: bars?.vol?.sessionHigh ?? extras?.sessionHigh, sessionLow: bars?.vol?.sessionLow ?? extras?.sessionLow, dashboardPrior: extras?.priorClose,
                            footnote: "The spec clock 9:25:16 PM is 21:15:16 ET. This file is the labelled synthetic overlay, not that overnight capture. Day change uses the dashboard prior 721.14.")
        case .dec8:
            let tick = FixtureBook.data(named: "api_tick_SPY_with_hist")
            let gmap = FixtureBook.data(named: "api_gmap_SPY")
            let bars = storePayload(BarsPayload.self, file: "data_bars_SPY", key: "bars/SPY")
            return DemoLoad(response: decode(TickResponse.self, tick), raw: tick, gmap: decode(GmapResponse.self, gmap), bars: bars,
                            sessionHigh: bars?.vol?.sessionHigh, sessionLow: bars?.vol?.sessionLow, dashboardPrior: nil,
                            footnote: "Dec 8 15:54 ET close. Flip is the Gamma Map re-priced level when this gmap matches the capture.")
        case .overnight:
            let data = FixtureBook.data(named: "SYNTHETIC_api_tick_SPY_overnight")
            return DemoLoad(response: decode(TickResponse.self, data), raw: data, gmap: nil, bars: nil, sessionHigh: nil, sessionLow: nil, dashboardPrior: nil,
                            footnote: "Synthetic overnight wrapper. A stored overnight record with no z / gamma_scope leaves the ladder empty.")
        }
    }

    static func storeValue(key: String) -> JSONValue? {
        guard let file = FixtureBook.storeFiles[key], let data = FixtureBook.data(named: file) else { return nil }
        guard let env = try? JSONDecoder().decode(StoreResponse.self, from: data) else { return nil }
        return env.entries[key]?.data
    }

    private static func storePayload<T: Decodable>(_ type: T.Type, file: String, key: String) -> T? {
        guard let data = FixtureBook.data(named: file),
              let env = try? JSONDecoder().decode(StoreResponse.self, from: data) else { return nil }
        return try? env.payload(type, key: key)
    }

    private static func decode<T: Decodable>(_ type: T.Type, _ data: Data?) -> T? {
        guard let data else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }
}

private struct DemoExtras: Decodable {
    /// Authored dashboard prior on the spec snapshot (721.14). Not the ITM grid field.
    var priorClose: Double?
    var sessionHigh: Double?
    var sessionLow: Double?
    enum CodingKeys: String, CodingKey {
        case priorClose = "prior_close_spot"
        case sessionHigh = "session_high"
        case sessionLow = "session_low"
    }
}
