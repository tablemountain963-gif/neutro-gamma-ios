import Foundation

extension Capture {
    /// Builds a capture the ladder can render. Missing `gamma_scope` stays nil; an empty chart stays empty.
    init(symbol: String, capturedAt: Millis, spot: Double, netGex: Double?, netDa: Double?, flip: Double?, chart: [ChartRow], levels: CapLevels? = nil, gammaScope: String? = "0dte", overnight: Bool? = nil, label: String? = nil, zExpiry: String? = nil) {
        self.symbol = symbol
        self.capturedAt = capturedAt
        self.spot = spot
        self.netGex = netGex
        self.netDa = netDa
        self.flip = flip
        self.flipSrc = nil
        self.zExpiry = zExpiry
        self.zN = nil
        self.n = chart.count
        self.gammaScope = gammaScope
        self.ctxAll = nil
        self.note = nil
        self.chart = chart
        self.levels = levels
        self.tl = nil
        self.heat = nil
        self.session = nil
        self.targetSession = nil
        self.overnight = overnight
        self.label = label
    }
}

extension ChartRow {
    static func row(k: Double, gex: Double?, da: Double? = nil, coi: Double? = nil, poi: Double? = nil) -> ChartRow {
        ChartRow(k: k, gex: gex, da: da, gex0: gex, da0: da, gex15: nil, da15: nil, coi: coi, poi: poi)
    }
}
