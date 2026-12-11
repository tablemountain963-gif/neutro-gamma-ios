import Foundation

/// The phone is read-only. Login and logout are the only POSTs.
/// Strategy swap, ingest, and failover are never called.
public enum RoutePolicy {
    public static func allows(method: String, path: String) -> Bool {
        let m = method.uppercased()
        let p = path.lowercased()
        if p.contains("strategy") || p.contains("ingest") || p.contains("failover") { return false }
        if m == "GET" || m == "HEAD" { return true }
        if m == "POST" && (p.contains("/api/login") || p.contains("/api/logout")) { return true }
        return false
    }
}
