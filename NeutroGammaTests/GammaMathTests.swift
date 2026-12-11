import XCTest
@testable import NeutroGamma

final class GammaMathTests: XCTestCase {
    func testAtmAndGammaLabelsNameTheMeasure() {
        XCTAssertEqual(VolSourceLabel.chainNote("0DTE ATM chain IV"), "0DTE ATM chain IV")
        XCTAssertEqual(VolSourceLabel.implied(0.201388133312921, isZeroDte: false), "20.1% next-day ATM IV")
        XCTAssertEqual(VolSourceLabel.implied(0.05988951863328289, isZeroDte: true), "6.0% 0DTE implied ATM IV")
        XCTAssertNotEqual(VolSourceLabel.chainNote("0DTE ATM chain IV"), VolSourceLabel.implied(0.201388133312921, isZeroDte: false))
        XCTAssertEqual(Fmt.money(-35_840_000), "−$36M")
        XCTAssertEqual(GammaMeasureLabel.heroLine(negative: true, money: "−$36M"), "Negative 0DTE net −$36M")
        XCTAssertNil(LabelRepeat.word(in: "Negative 0DTE net −$36M"))
        XCTAssertEqual(LabelRepeat.word(in: "Negative 0DTE net −$36M net"), "net")
        XCTAssertEqual(GammaMeasureLabel.dagLine("−$36M"), "Delta-adjusted gamma −$36M · 0DTE only")
        let flip = GammaMeasureLabel.flipDistance("positive gamma: 5.68 above the flip (13.1 ATR)")
        XCTAssertEqual(flip, "positive gamma: 5.68 above the flip (13.1 ATR)")
        XCTAssertNil(LabelRepeat.word(in: flip))
        XCTAssertFalse(flip.contains("0DTE net"))
    }

    @MainActor
    func testResetLiveStateDropsThePreviousBook() {
        let defaults = UserDefaults.standard
        let savedDemo = defaults.object(forKey: "demoMode")
        let savedSymbol = defaults.string(forKey: "symbol")
        defer {
            if let savedDemo = savedDemo as? Bool {
                defaults.set(savedDemo, forKey: "demoMode")
            } else {
                defaults.removeObject(forKey: "demoMode")
            }
            if let savedSymbol {
                defaults.set(savedSymbol, forKey: "symbol")
            } else {
                defaults.removeObject(forKey: "symbol")
            }
        }
        let store = TerminalStore()
        store.setDemo(true)
        XCTAssertNotNil(store.cap)
        XCTAssertNotNil(store.tick)
        store.setDemo(false)
        XCTAssertFalse(store.demoMode)
        XCTAssertNil(store.tick)
        XCTAssertNil(store.cap)
        XCTAssertNil(store.hist)
        XCTAssertNil(store.gmap)
        XCTAssertNil(store.bars)
        store.setDemo(true)
        XCTAssertNotNil(store.cap)
        store.setDemo(false)
        store.setSymbol("QQQ")
        XCTAssertEqual(store.symbol, "QQQ")
        XCTAssertNil(store.cap)
        XCTAssertNil(store.gmap)
    }

    func testLiveIngestDropsTheWrongSymbol() {
        XCTAssertFalse(LiveIngest.keepsResponse(requested: "SPY", selected: "QQQ"))
        XCTAssertTrue(LiveIngest.keepsResponse(requested: "QQQ", selected: "QQQ"))
        XCTAssertFalse(LiveIngest.keepsCapture(capSymbol: "SPY", requested: "QQQ"))
        XCTAssertTrue(LiveIngest.keepsCapture(capSymbol: "QQQ", requested: "QQQ"))
        XCTAssertFalse(LiveIngest.keepsHist(histSymbol: "IWM", requested: "QQQ"))
        XCTAssertTrue(LiveIngest.keepsHist(histSymbol: nil, requested: "QQQ"))
        XCTAssertFalse(LiveIngest.keepsGmap(gmapSymbol: "SPY", selected: "QQQ"))
        XCTAssertTrue(LiveIngest.keepsGmap(gmapSymbol: "QQQ", selected: "QQQ"))
    }

    func testLiveFlipKeepsDemoQQQWaitingAndUsesTheCaptureWhenLive() {
        XCTAssertNil(LiveFlipChoice.tilePrimary(demo: true, repriced: nil, capFlip: 641.73))
        XCTAssertEqual(LiveFlipChoice.tilePrimary(demo: true, repriced: 719.03, capFlip: 728.37), 719.03)
        XCTAssertEqual(LiveFlipChoice.tilePrimary(demo: false, repriced: nil, capFlip: 641.73), 641.73)
        XCTAssertEqual(LiveFlipChoice.tilePrimary(demo: false, repriced: 719.03, capFlip: 641.73), 719.03)
        XCTAssertNil(GammaMath.repricedFlip(rows: [], spot: 650, iv: 0.2, years: 10.0 / (365 * 86400)))
    }

    func testMissingFlipCopyNamesTheReason() {
        XCTAssertEqual(FlipTileCopy.missing(cumulative: nil), "No flip in range")
        XCTAssertEqual(FlipTileCopy.missing(cumulative: 641.73), "Waiting for map")
    }

    func testBundledQQQTickFeedsTheLiveMap() throws {
        let tick = try load(TickResponse.self, "api_tick_QQQ")
        let cap = try XCTUnwrap(tick.cap)
        XCTAssertEqual(cap.spot, 649.97, accuracy: 0.001)
        XCTAssertEqual(cap.chart.count, 52)
        XCTAssertEqual(cap.levels?.zeroDte?.callWall?.strike ?? cap.levels?.all?.callWall?.strike, 651)
        XCTAssertGreaterThan(cap.netGex ?? 0, 0)
    }

    func testRegimeDotsMatchBundledNetGamma() throws {
        let metaStore = try load(StoreResponse.self, "data_meta")
        let meta = try XCTUnwrap(try metaStore.payload(MetaPayload.self, key: "meta"))
        for symbol in ["SPY", "QQQ", "IWM"] {
            let net = try XCTUnwrap(RegimeDot.netGex(in: meta, symbol: symbol), symbol)
            let tone = RegimeDot.tone(netGex: net)
            XCTAssertEqual(tone, net < 0 ? .crimson : .teal, "\(symbol) \(net)")
        }
        XCTAssertEqual(RegimeDot.tone(netGex: nil), .grey)
        XCTAssertEqual(RegimeDot.tone(netGex: -759_813_785), .crimson)
        XCTAssertEqual(RegimeDot.tone(netGex: 14_000_000), .teal)
    }

    func testTradeHeaderMatchesTheSelectedRows() {
        XCTAssertEqual(TradeBookHeader.net([64, -25, 32]), 71)
        XCTAssertEqual(TradeBookHeader.wins([64, -25, 32]), 2)
        XCTAssertEqual(TradeBookHeader.net([-224.62, 180, -40]), -84.62, accuracy: 0.001)
        XCTAssertEqual(TradeBookHeader.wins([-224.62, 180, -40]), 1)
    }

    func testLadderBarSignFollowsTheModeValue() {
        XCTAssertTrue(LadderBarSign.isPositive(net: 37.39, deltaAdjusted: -1.98, modeIsDeltaAdjusted: false))
        XCTAssertFalse(LadderBarSign.isPositive(net: 37.39, deltaAdjusted: -1.98, modeIsDeltaAdjusted: true))
        XCTAssertFalse(LadderBarSign.isPositive(net: -5.93, deltaAdjusted: 12.26, modeIsDeltaAdjusted: false))
        XCTAssertTrue(LadderBarSign.isPositive(net: -5.93, deltaAdjusted: 12.26, modeIsDeltaAdjusted: true))
        XCTAssertTrue(LadderBarSign.isPositive(net: nil, deltaAdjusted: nil, modeIsDeltaAdjusted: true))
    }

    func testNetGexAndDagAreSums() {
        let rows = [
            GammaMath.KV(k: 720, v: 1_000_000),
            GammaMath.KV(k: 722, v: -2_500_000),
            GammaMath.KV(k: 724, v: 500_000),
        ]
        XCTAssertEqual(GammaAggregates.netGex(rows), -1_000_000)
        XCTAssertEqual(GammaAggregates.netDag(rows), -1_000_000)
    }

    func testLiveGridNetGexMatchesChartSum() throws {
        let grid = try load(LiveGridResponse.self, "api_live_SPY")
        let sum = GammaAggregates.netGex(grid.chart.map { GammaMath.KV(k: $0.k, v: $0.gex ?? 0) })
        XCTAssertEqual(sum, grid.netGex ?? 0, accuracy: 10_000)
    }

    func testCumFlipInterpolation() {
        let rows = [GammaMath.KV(k: 100, v: -4), GammaMath.KV(k: 110, v: 6)]
        let cross = GammaMath.cumFlip(rows, spot: 105, maxd: 20)
        XCTAssertEqual(cross ?? -1, 100 + (10 * 4 / 6), accuracy: 1e-9)
        XCTAssertNil(GammaMath.cumFlip(rows, spot: 105, maxd: 0.1))
    }

    func testCumFlipMatchesLiveGrid() throws {
        let grid = try load(LiveGridResponse.self, "api_live_SPY")
        let rows = grid.chart.map { GammaMath.KV(k: $0.k, v: $0.gex ?? 0) }
        let flip = GammaMath.cumFlip(rows, spot: grid.spot, maxd: grid.spot * 0.05)
        XCTAssertEqual(flip ?? -1, grid.cumFlip ?? -2, accuracy: 0.02)
    }

    func testWallsUseFivePercentAndCeilingFloorUseThree() {
        let spot = 100.0
        let rows = [
            GammaMath.KV(k: 98, v: -3),
            GammaMath.KV(k: 95.5, v: -8),
            GammaMath.KV(k: 102, v: 5),
            GammaMath.KV(k: 104, v: 9),
        ]
        let walls = GammaAggregates.walls(rows, spot: spot)
        XCTAssertEqual(walls.call ?? 0, 104, accuracy: 0.001)
        XCTAssertEqual(walls.put ?? 0, 95.5, accuracy: 0.001)
        let levels = GammaMath.levelsOf(rows, spot: spot, win: 10)
        XCTAssertEqual(levels.ceiling ?? 0, 102, accuracy: 0.001)
        XCTAssertEqual(levels.floor ?? 0, 98, accuracy: 0.001)
    }

    func testHeroKingIgnoresNodesOutsideFourPercent() {
        let spot = 100.0
        let inside = ChartRow.row(k: 101, gex: -2_000_000)
        let outside = ChartRow.row(k: 106, gex: -50_000_000)
        let king = GammaMath.kingNode([inside, outside], spot: spot, em: 2)
        XCTAssertEqual(king?.strike ?? 0, 101, accuracy: 0.001)
        XCTAssertNil(GammaMath.kingNode([outside], spot: spot, em: 20))
    }

    func testLagUsesServerAndDeviceClocks() throws {
        let tick = try JSONDecoder().decode(Tick.self, from: Data(#"{"ts":4000,"spots":{}}"#.utf8))
        let header = TelemetryHeader.make(tick: tick, serverTs: 10_000, recvAt: 20_000, cap: nil, meta: nil, leader: nil, now: 23_500)
        XCTAssertEqual(header.tickLagSeconds ?? -1, 10)
        XCTAssertEqual(header.lagSeverity, .warn)
    }

    func testDayChangeIgnoresITMPriorClose() {
        let raw = Data(#"{"prior_close_spot":728.08,"spot":722.45}"#.utf8)
        let day = DayChange.resolve(spot: 722.45, quotedChange: 1.31, raw: raw)
        XCTAssertEqual(day.trust, .unverified)
        XCTAssertEqual(day.points ?? 0, 1.31, accuracy: 0.001)
        XCTAssertNotEqual(day.points ?? 0, 722.45 - 728.08, accuracy: 0.01)
    }

    func testDashboardPriorCloseIsNotTheITMField() {
        let day = DayChange.resolve(spot: 722.45, quotedChange: nil, raw: Data(#"{"prior_close_spot":728.08}"#.utf8), dashboardPrior: 721.14)
        XCTAssertEqual(day.trust, .dashboard)
        XCTAssertEqual(day.points ?? 0, 722.45 - 721.14, accuracy: 0.001)
        XCTAssertEqual(day.percent ?? 0, (722.45 - 721.14) / 721.14, accuracy: 0.00001)
        let ref = DayChange.resolve(spot: 722.45, quotedChange: nil, raw: Data(#"{"prior_close_ref":721.14}"#.utf8))
        XCTAssertEqual(ref.trust, .dashboard)
        XCTAssertEqual(StrikeCallout.title(isKing: true, isPutWall: true, codes: "KF"), "KING · PUT WALL · KF")
        XCTAssertEqual(StrikeCallout.title(isKing: true, isPutWall: false, codes: "K"), "K")
    }

    func testDayChangeUsesTradierPrevClose() {
        let raw = Data(#"{"quote":{"prevClose":721.14}}"#.utf8)
        let day = DayChange.resolve(spot: 722.45, quotedChange: nil, raw: raw)
        XCTAssertEqual(day.trust, .tradier)
        XCTAssertEqual(day.points ?? 0, 1.31, accuracy: 0.001)
        XCTAssertEqual(day.percent ?? 0, 1.31 / 721.14, accuracy: 0.00001)
    }

    func testFlipLabelPrefersRepricedAndNamesTheOthers() {
        let quoted = QuotedFlip.resolve(repriced: 728.37, cumulative: nil, chain: 728.18)
        XCTAssertEqual(quoted.primary, 728.37)
        XCTAssertTrue(quoted.primaryIsRepriced)
        XCTAssertEqual(quoted.cumulativeText, "none")
        XCTAssertEqual(QuotedFlip.primaryLabel, "Flip")
        XCTAssertEqual(QuotedFlip.cumulativeLabel, "Cumulative flip")
        XCTAssertEqual(QuotedFlip.chainLabel, "Zero γ (chain)")
        let tagged = QuotedFlip.resolve(repriced: 728.37, cumulative: nil, chain: nil, source: "0DTE re-priced")
        XCTAssertEqual(tagged.sourceTag, "0DTE re-priced")
        let fallback = QuotedFlip.resolve(repriced: nil, cumulative: 719.03, chain: nil, source: "0DTE cumulative")
        XCTAssertNil(fallback.primary)
        XCTAssertNil(fallback.sourceTag)
        XCTAssertEqual(fallback.primaryText, "—")
        XCTAssertEqual(fallback.cumulativeText, Fmt.px(719.03))
        XCTAssertFalse(fallback.primaryIsRepriced)
        let now: Int64 = 1_700_000_000_000
        XCTAssertTrue(ExpectedMove.isFresh(capturedAt: now - 10 * 60 * 1000, now: now))
        XCTAssertFalse(ExpectedMove.isFresh(capturedAt: now - 20 * 60 * 1000, now: now))
        XCTAssertFalse(ExpectedMove.isFresh(capturedAt: nil, now: now))
        let missing = DayChange.resolve(spot: 722.45, quotedChange: 1.31, raw: Data("{}".utf8))
        XCTAssertEqual(missing.trust, .unverified)
        XCTAssertFalse(missing.headline.contains("unverified"))
        XCTAssertEqual(ExpectedMove.chip(7.90), "EM ±$7.90")
        XCTAssertEqual(ExpectedMove.chip(ExpectedMove.exampleStraddle, example: true), "EM ±$7.90 EXAMPLE")
        XCTAssertEqual(ExpectedMove.exampleStraddle, 7.90)
        XCTAssertFalse(ExpectedMove.isValid(0))
        XCTAssertFalse(ExpectedMove.isValid(nil))
    }

    func testHeaderDoesNotRepeatTheSession() {
        let afterHours = HeaderChips.titles(demo: true, market: "AFTER HOURS", phase: "AFTER HOURS", engineOn: false, showBudget: false)
        XCTAssertEqual(afterHours, ["DEMO", "AFTER HOURS", "OFF"])
        XCTAssertEqual(afterHours.filter { $0 == "AFTER HOURS" }.count, 1)
        XCTAssertFalse(IndexBook.contains("NVDA"))
        XCTAssertTrue(IndexBook.contains("QQQ"))
    }

    func testGmapOmitsOptionalFields() throws {
        let json = Data(#"{"symbol":"SPY","spot":722.45}"#.utf8)
        let gmap = try JSONDecoder().decode(GmapResponse.self, from: json)
        XCTAssertNil(gmap.levels?.flip)
        XCTAssertNil(gmap.flipSrc)
        XCTAssertNil(gmap.straddle)
        XCTAssertNil(gmap.capturedAt)
        XCTAssertNil(gmap.ivTouch)
        XCTAssertTrue(gmap.touch.isEmpty)
        let point = try JSONDecoder().decode(TimelinePoint.self, from: Data(#"{"t":1,"flip":null}"#.utf8))
        XCTAssertNil(point.flip)
        XCTAssertNil(point.flipSrc)
    }

    func testOvernightCaptureWithoutMapDecodesEmpty() throws {
        let json = Data(#"{"symbol":"SPY","captured_at":1796782516304,"spot":722.45,"overnight":true,"label":"OVERNIGHT"}"#.utf8)
        let cap = try JSONDecoder().decode(Capture.self, from: json)
        XCTAssertTrue(cap.chart.isEmpty)
        XCTAssertNil(cap.gammaScope)
        XCTAssertEqual(MapAvailability.of(chartCount: cap.chart.count, gammaScope: cap.gammaScope, overnightOn: true), .overnightMissingMap)
    }

    func testBarScale() {
        XCTAssertEqual(BarScale.linear.fraction(absValue: 25, maxAbs: 100), 0.25, accuracy: 1e-9)
        XCTAssertEqual(BarScale.sqrt.fraction(absValue: 25, maxAbs: 100), 0.5, accuracy: 1e-9)
    }

    func testBackoffAndCadence() throws {
        XCTAssertEqual(MarketScheduler.backoff(base: 2, failures: 0), 2)
        XCTAssertEqual(MarketScheduler.backoff(base: 2, failures: 1), 4)
        XCTAssertEqual(MarketScheduler.backoff(base: 2, failures: 2), 8)
        XCTAssertEqual(MarketScheduler.backoff(base: 2, failures: 5), 30)
        let open = try et(year: 2026, month: 12, day: 9, hour: 10, minute: 0)
        let plan = PollPlan.make(date: open, liveTab: true, gammaTab: true, session: .rth)
        XCTAssertEqual(plan.tick, 2)
        let slow = PollPlan.make(date: open, liveTab: false, gammaTab: false, session: .rth)
        XCTAssertGreaterThanOrEqual(slow.tick, 5)
        let saturday = try et(year: 2026, month: 12, day: 12, hour: 11, minute: 0)
        XCTAssertEqual(PollPlan.make(date: saturday, liveTab: true, gammaTab: true, session: .closed).tick, 30)
        XCTAssertTrue(MarketScheduler.isDashWindow(open))
        XCTAssertFalse(MarketScheduler.isDashWindow(try et(year: 2026, month: 12, day: 9, hour: 6, minute: 59)))
    }

    func testSessionPhaseAndStalePill() throws {
        XCTAssertEqual(SessionPhase.resolve(date: try et(year: 2026, month: 12, day: 9, hour: 9, minute: 45), overnightOn: false), .openDrive)
        XCTAssertEqual(SessionPhase.resolve(date: try et(year: 2026, month: 12, day: 9, hour: 11, minute: 0), overnightOn: false), .midday)
        XCTAssertEqual(SessionPhase.resolve(date: try et(year: 2026, month: 12, day: 9, hour: 14, minute: 30), overnightOn: false), .gammaAccel)
        XCTAssertEqual(SessionPhase.resolve(date: try et(year: 2026, month: 12, day: 9, hour: 15, minute: 10), overnightOn: false), .power)
        XCTAssertEqual(SessionPhase.resolve(date: try et(year: 2026, month: 12, day: 9, hour: 16, minute: 5), overnightOn: false), .postClose)
        XCTAssertEqual(SessionPhase.resolve(date: try et(year: 2026, month: 12, day: 9, hour: 21, minute: 30), overnightOn: true), .closed)
        XCTAssertEqual(MarketCalendar.sessionOf(try et(year: 2026, month: 12, day: 25, hour: 12, minute: 0)), .closed)
        XCTAssertFalse(FeedWatchdog.isStale(ageSeconds: 10, session: .rth))
        XCTAssertTrue(FeedWatchdog.isStale(ageSeconds: 16, session: .rth))
        XCTAssertFalse(FeedWatchdog.isStale(ageSeconds: 90, session: .closed))
    }

    func testRoutePolicyIsReadOnly() {
        XCTAssertTrue(RoutePolicy.allows(method: "GET", path: "/api/tick"))
        XCTAssertTrue(RoutePolicy.allows(method: "GET", path: "/api/gmap/SPY"))
        XCTAssertTrue(RoutePolicy.allows(method: "POST", path: "/api/login"))
        XCTAssertTrue(RoutePolicy.allows(method: "POST", path: "/api/logout"))
        XCTAssertFalse(RoutePolicy.allows(method: "GET", path: "/api/strategy/swap"))
        XCTAssertFalse(RoutePolicy.allows(method: "POST", path: "/api/strategy/swap"))
        XCTAssertFalse(RoutePolicy.allows(method: "POST", path: "/api/ingest"))
        XCTAssertFalse(RoutePolicy.allows(method: "POST", path: "/api/failover"))
        XCTAssertFalse(RoutePolicy.allows(method: "POST", path: "/api/tick"))
    }

    func testSpotAndFlipDividers() {
        let strikes = [730.0, 729, 728, 723, 722, 715]
        let items = GammaMarkers(spot: 722.45, flip: 728.37).layout(strikesDescending: strikes, rangePct: 0.05)
        let flipIndex = items.firstIndex { if case .flip = $0 { return true } else { return false } }
        let strike728 = items.firstIndex { if case .strike(728) = $0 { return true } else { return false } }
        let spotIndex = items.firstIndex { if case .spot = $0 { return true } else { return false } }
        let strike722 = items.firstIndex { if case .strike(722) = $0 { return true } else { return false } }
        XCTAssertEqual(flipIndex, (strike728 ?? 0) - 1)
        XCTAssertEqual(spotIndex, (strike722 ?? 0) - 1)
    }

    func testFixturesDecode() throws {
        for name in ["api_tick_SPY", "api_tick_QQQ", "api_tick_SPY_with_hist", "api_tick_empty", "SYNTHETIC_scenario_spec_snapshot_SPY", "SYNTHETIC_api_tick_SPY_overnight", "api_tick_SPY_with_open_position"] {
            _ = try load(TickResponse.self, name)
        }
        _ = try load(GmapResponse.self, "api_gmap_SPY")
        _ = try load(HealthResponse.self, "api_health")
        for name in ["api_leader_leading", "api_leader_no_lock", "api_leader_quota", "api_leader_redis_down"] {
            _ = try load(LeaderStatus.self, name)
        }
        for name in ["data_meta", "data_state_SPY", "data_bars_SPY", "data_signals", "data_playbook", "data_trades_open", "data_trades_closed", "data_ctx", "data_strategy_book"] {
            _ = try load(StoreResponse.self, name)
        }
    }

    func testStateChartsDecode() throws {
        let stateStore = try load(StoreResponse.self, "data_state_SPY")
        let state = try XCTUnwrap(try stateStore.payload(StatePayload.self, key: "state/SPY"))
        XCTAssertEqual(state.timeline?.count, 6)
        XCTAssertEqual(state.heat?.times.count, 6)
        XCTAssertEqual(state.heat?.gex.count, 6)
        let barsStore = try load(StoreResponse.self, "data_bars_SPY")
        let bars = try XCTUnwrap(try barsStore.payload(BarsPayload.self, key: "bars/SPY"))
        XCTAssertGreaterThan(bars.bars.count, 2)
        XCTAssertNotNil(bars.vol?.vwap)
    }

    private func load<T: Decodable>(_ type: T.Type, _ name: String) throws -> T {
        let bundles = [Bundle(for: GammaMathTests.self), Bundle.main]
        for bundle in bundles {
            if let url = bundle.url(forResource: name, withExtension: "json") ?? bundle.url(forResource: name, withExtension: "json", subdirectory: "Fixtures") {
                return try JSONDecoder().decode(T.self, from: Data(contentsOf: url))
            }
        }
        throw NSError(domain: "fixture", code: 1, userInfo: [NSLocalizedDescriptionKey: "Missing \(name).json"])
    }

    private func et(year: Int, month: Int, day: Int, hour: Int, minute: Int) throws -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        let date = calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))
        return try XCTUnwrap(date)
    }
}
