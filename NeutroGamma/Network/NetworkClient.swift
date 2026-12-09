//
//  NetworkClient.swift — recommended Phase 3 transport (Phase 1 proposal, compiles with Models.swift).
//
//  ONE route: the existing Vercel app (cookie auth). The app never holds ITM_API_KEY / TRADIER_API_TOKEN / INGEST_SECRET:
//  those live only in Vercel env + the box/VM. The only secret on the phone is the dashboard password (Keychain) and the
//  30-day session cookie (HTTPCookieStorage). See API_BRIDGE_SPEC.md §Recommendation.
//
import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public enum NeutroError: Error, Equatable {
    case unauthorized                 // 401 -> re-login with the Keychain password, then retry once
    case notModified                  // 304 on /api/data
    case http(Int, String?)           // 4xx/5xx with the route's {error}
    case offline
    case decoding(String)
}

public struct NeutroConfig: Sendable {
    public var baseURL: URL           // https://neutro-gamma.vercel.app
    public init(baseURL: URL) { self.baseURL = baseURL }
}

public protocol NeutroAPI: Sendable {
    func health() async throws -> HealthResponse
    func login(password: String) async throws
    func logout() async throws
    func tick(symbol: String, haveCap: Millis, haveHist: Millis?) async throws -> TickResponse
    func store(keys: [String]) async throws -> StoreResponse?              // nil = 304 not modified (caller keeps previous)
    func gmap(symbol: String) async throws -> GmapResponse
    func liveGrid(symbol: String, since: Millis) async throws -> LiveGridResponse
    func leader() async throws -> LeaderStatus
}

/// Polling cadences copied from the web app (lib/live.ts:8 POLL_MS, lib/useData.ts:55). RTH = market.isRTH (09:30-16:15 ET).
public enum PollPolicy {
    public static let tick: TimeInterval = 2                       // /api/tick inside the dash window (weekdays 07:00-17:00 ET, market.ts:34); foreground only
    public static let tickOffHours: TimeInterval = 30              // live.ts:9 OFF_MS; on failure back off min(base * 2^fails, 30 s) (live.ts:73)
    public static let gmapLive: TimeInterval = 20                  // GammaMap.tsx:213 (300 s outside the dash window)
    public static func store(rthSeconds: TimeInterval, offSeconds: TimeInterval, session: SessionCode) -> TimeInterval { session == .rth ? rthSeconds : offSeconds }
    public static let leader: TimeInterval = 60                    // LeaderChip.tsx POLL_MS (server also caches 30 s, leader/route.ts:11)
    public static let gridFallback: TimeInterval = 0               // /api/live is NOT polled: fetched once when the tick cap is missing
    /// Back off like the web's errorRetryInterval (useData.ts:61: 15 s) and stop when the app is backgrounded (live.ts:38 skips when document.hidden).
    public static let errorRetry: TimeInterval = 15
}

public actor NetworkClient: NeutroAPI {
    private let config: NeutroConfig
    private let session: URLSession
    private var etags: [String: String] = [:]

    public init(config: NeutroConfig, session: URLSession? = nil) {
        self.config = config
        if let session { self.session = session } else {
            let c = URLSessionConfiguration.default
            c.httpCookieStorage = HTTPCookieStorage.shared; c.httpShouldSetCookies = true
            c.requestCachePolicy = .reloadIgnoringLocalCacheData         // server sends Cache-Control: private, no-store
            c.timeoutIntervalForRequest = 8
            self.session = URLSession(configuration: c)
        }
    }

    private func url(_ path: String, _ q: [URLQueryItem] = []) -> URL {
        var c = URLComponents(url: config.baseURL.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !q.isEmpty { c.queryItems = q }
        return c.url!
    }
    private func run(_ req: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let method = req.httpMethod ?? "GET"
        let path = req.url?.path ?? ""
        guard RoutePolicy.allows(method: method, path: path) else {
            throw NeutroError.http(0, "read-only client blocked \(method) \(path)")
        }
        do {
            let (d, r) = try await session.data(for: req)
            guard let h = r as? HTTPURLResponse else { throw NeutroError.http(-1, nil) }
            if h.statusCode == 401 { throw NeutroError.unauthorized }
            if h.statusCode == 304 { throw NeutroError.notModified }
            if !(200..<300).contains(h.statusCode) {
                throw NeutroError.http(h.statusCode, (try? JSONDecoder().decode(OkResponse.self, from: d))?.error)
            }
            return (d, h)
        } catch let e as NeutroError { throw e }
        catch let e as URLError where e.code == .notConnectedToInternet || e.code == .networkConnectionLost || e.code == .timedOut { throw NeutroError.offline }
    }
    private func get<T: Decodable>(_ type: T.Type, _ path: String, _ q: [URLQueryItem] = []) async throws -> T {
        let (d, _) = try await run(URLRequest(url: url(path, q)))
        do { return try JSONDecoder().decode(T.self, from: d) } catch { throw NeutroError.decoding(String(describing: error)) }
    }

    public func health() async throws -> HealthResponse { try await get(HealthResponse.self, "api/health") }
    public func leader() async throws -> LeaderStatus { try await get(LeaderStatus.self, "api/leader") }
    public func gmap(symbol: String) async throws -> GmapResponse { try await get(GmapResponse.self, "api/gmap/\(symbol)") }
    public func liveGrid(symbol: String, since: Millis) async throws -> LiveGridResponse {
        try await get(LiveGridResponse.self, "api/live/\(symbol)", since > 0 ? [URLQueryItem(name: "since", value: String(since))] : [])
    }
    public func tick(symbol: String, haveCap: Millis, haveHist: Millis?) async throws -> TickResponse {
        try await tickPayload(symbol: symbol, haveCap: haveCap, haveHist: haveHist).0
    }

    /// Raw body is kept so the app can look for a Tradier `prevClose` without trusting ITM `prior_close_spot`.
    public func tickPayload(symbol: String, haveCap: Millis, haveHist: Millis?) async throws -> (TickResponse, Data) {
        var q = [URLQueryItem(name: "sym", value: symbol), URLQueryItem(name: "cap", value: String(haveCap))]
        if let h = haveHist { q.append(URLQueryItem(name: "hist", value: String(h))) }
        let (d, _) = try await run(URLRequest(url: url("api/tick", q)))
        do { return (try JSONDecoder().decode(TickResponse.self, from: d), d) } catch { throw NeutroError.decoding(String(describing: error)) }
    }
    public func store(keys: [String]) async throws -> StoreResponse? {
        precondition(keys.count <= 8, "route slices to 8 keys")
        let joined = keys.joined(separator: ",")
        var req = URLRequest(url: url("api/data", [URLQueryItem(name: "keys", value: joined)]))
        if let t = etags[joined] { req.setValue(t, forHTTPHeaderField: "If-None-Match") }
        do {
            let (d, h) = try await run(req)
            if let t = h.value(forHTTPHeaderField: "ETag") { etags[joined] = t }
            do { return try JSONDecoder().decode(StoreResponse.self, from: d) } catch { throw NeutroError.decoding(String(describing: error)) }
        } catch NeutroError.notModified { return nil }
    }
    /// The password is passed in from the Keychain by the caller and is never stored by this type.
    public func login(password: String) async throws {
        var req = URLRequest(url: url("api/login")); req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.httpBody = try JSONEncoder().encode(LoginRequest(password: password))
        _ = try await run(req)                                          // Set-Cookie ng_session is captured by HTTPCookieStorage
    }
    public func logout() async throws {
        var req = URLRequest(url: url("api/logout")); req.httpMethod = "POST"
        _ = try await run(req)
    }
}
