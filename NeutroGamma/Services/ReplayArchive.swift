import Foundation
import SwiftData

@Model
final class ReplayRecord {
    var key: String
    var symbol: String
    var capturedAt: Int64
    var payload: Data

    init(key: String, symbol: String, capturedAt: Int64, payload: Data) {
        self.key = key
        self.symbol = symbol
        self.capturedAt = capturedAt
        self.payload = payload
    }
}

struct ReplayBlob: Codable, Equatable {
    var capturedAt: Int64
    var symbol: String
    var spot: Double
    var flip: Double?
    var netGex: Double?
    var netDa: Double?
    var chart: [ChartRow]
}

/// Session tape. Memory is what the slider reads. SwiftData keeps the same frames across a relaunch.
@MainActor
final class ReplayArchive {
    private let container: ModelContainer?
    private var saved: Set<String> = []

    init() {
        do { container = try ModelContainer(for: ReplayRecord.self) }
        catch { container = nil }
    }

    func remember(symbol: String, capturedAt: Millis, spot: Double, flip: Double?, netGex: Double?, netDa: Double?, chart: [ChartRow]) {
        let key = "\(symbol)-\(capturedAt)"
        guard !saved.contains(key), let container else { return }
        let blob = ReplayBlob(capturedAt: capturedAt, symbol: symbol, spot: spot, flip: flip, netGex: netGex, netDa: netDa, chart: chart)
        guard let data = try? JSONEncoder().encode(blob) else { return }
        let ctx = ModelContext(container)
        ctx.insert(ReplayRecord(key: key, symbol: symbol, capturedAt: capturedAt, payload: data))
        try? ctx.save()
        saved.insert(key)
    }
}
