import Foundation

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public var symbol: String
    public var spotText: String
    public var regime: String
    public var flipText: String
    public var kingText: String
    public var sessionLabel: String
    public var updatedAt: Date

    public static let empty = WidgetSnapshot(
        symbol: "SPY", spotText: "—", regime: "—", flipText: "—", kingText: "—",
        sessionLabel: "Open Neutro", updatedAt: .distantPast)

    public static let suiteName = "group.com.skeleton.neutrogamma"
    public static let defaultsKey = "neutro.widget.snapshot"

    public static func load() -> WidgetSnapshot {
        let stores = [UserDefaults(suiteName: suiteName), UserDefaults.standard].compactMap { $0 }
        for store in stores {
            if let data = store.data(forKey: defaultsKey),
               let snap = try? JSONDecoder().decode(WidgetSnapshot.self, from: data) {
                return snap
            }
        }
        return .empty
    }

    public func write() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        UserDefaults(suiteName: Self.suiteName)?.set(data, forKey: Self.defaultsKey)
        UserDefaults.standard.set(data, forKey: Self.defaultsKey)
    }
}
