import UIKit
import XCTest

final class WalkScreens: XCTestCase {
    func testEveryTabAndMoreScreen() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-demo"]
        app.launch()

        let header = app.descendants(matching: .any)["header-chips"]
        XCTAssertTrue(header.waitForExistence(timeout: 20))
        let chips = header.label.components(separatedBy: " · ")
        XCTAssertEqual(Set(chips).count, chips.count, "Header repeated a pill: \(header.label)")
        XCTAssertTrue(header.label.contains("Demo data"))
        XCTAssertEqual(chips.filter { $0 == "After hours" || $0 == "Overnight" || $0 == "Open" || $0 == "Closed" || $0 == "Pre-market" }.count, 1)
        XCTAssertTrue(app.staticTexts["NEUTRO"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["wordmark-monogram"].exists)
        XCTAssertFalse(app.staticTexts["VIX —"].exists)
        XCTAssertFalse(app.staticTexts["No leader"].exists)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'critical'")).firstMatch.exists)

        for tab in ["tab-live", "tab-gamma", "tab-signals", "tab-trades"] {
            let button = app.buttons[tab]
            XCTAssertTrue(button.waitForExistence(timeout: 8))
            button.tap()
            if tab == "tab-live" {
                assertHeroFeedPill(app)
                shot(app, name: "tab-live-hero")
                assertRegimeDots(app)
                XCTAssertTrue(app.staticTexts["Negative 0DTE net −$36M"].waitForExistence(timeout: 2))
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Delta-adjusted gamma'")).firstMatch.exists)
                assertNoRepeatedWords(app)
                assertKeyLevelSubtitlesClearTheDock(app)
                assertLevelsClearTheDock(app)
                let spark = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Sparkline from'")).firstMatch
                XCTAssertTrue(spark.waitForExistence(timeout: 4), "Hero sparkline missing")
                XCTAssertFalse(spark.label.contains("0.00"), spark.label)
            }
            if tab == "tab-gamma" {
                let flip = app.descendants(matching: .any).matching(identifier: "kpi-FLIP DISTANCE").firstMatch
                XCTAssertTrue(flip.waitForExistence(timeout: 4))
                XCTAssertEqual(flip.label, "positive gamma: 5.68 above the flip (13.1 ATR)", flip.label)
                XCTAssertFalse(flip.label.contains("…"), flip.label)
                assertTextFits(flip, fontSize: 10)
                assertNoRepeatedWords(app)
                shot(app, name: "tab-gamma-kpis")
                assertGammaCentred(app)
                assertLadderRows(app, mode: "Net gamma")
            }
            shot(app, name: tab)
            if tab == "tab-live" {
                let price = scrollLive(app, until: "PRICE")
                shot(app, name: "tab-live-charts")
                XCTAssertTrue(price.isHittable, "PRICE chart is not on screen")
                let scale = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Price scaled'")).firstMatch
                XCTAssertTrue(scale.waitForExistence(timeout: 4), "Price scale caption missing")
                XCTAssertFalse(scale.label.contains("0.00"), scale.label)
                XCTAssertTrue(scale.label.contains("719"), scale.label)
                XCTAssertFalse(app.staticTexts["Call"].exists, "Price chart still draws a stray Call label")
                _ = scrollLive(app, until: "GEX BY STRIKE")
                assertGexBars(app)
                shot(app, name: "tab-live-gex")
                _ = scrollLive(app, until: "NET GEX")
                shot(app, name: "tab-live-path")
                assertClearsDock(app, endID: "screen-end-live", dockID: "tab-live")
            }
            if tab == "tab-live" {
                XCTAssertTrue(app.staticTexts["PRICE"].waitForExistence(timeout: 6))
                XCTAssertFalse(app.staticTexts["Waiting for bars"].exists)
                XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'the box'")).firstMatch.exists)
                app.buttons["tab-live"].tap()
                selectSymbol(app, "QQQ")
                revealLiveTop(app, marker: "Invesco QQQ Trust")
                XCTAssertTrue(app.staticTexts["649.97"].waitForExistence(timeout: 4))
                XCTAssertTrue(app.staticTexts["CALL WALL"].exists)
                XCTAssertTrue(app.staticTexts["Waiting for map"].exists)
                XCTAssertFalse(app.staticTexts["No flip in range"].exists)
                XCTAssertFalse(app.staticTexts["No capture yet for QQQ"].exists)
                let waiting = app.staticTexts["Waiting for bars"]
                XCTAssertTrue(waiting.waitForExistence(timeout: 4))
                let note = app.descendants(matching: .any)["price-empty-note"]
                XCTAssertTrue(note.waitForExistence(timeout: 4))
                XCTAssertEqual(note.label, "No session bars yet. A new print arrives every 5 minutes.")
                let dock = app.buttons["tab-live"]
                XCTAssertLessThanOrEqual(waiting.frame.maxY, dock.frame.minY - 4, "Waiting for bars \(waiting.frame) sits under \(dock.frame)")
                XCTAssertLessThanOrEqual(note.frame.maxY, dock.frame.minY - 4, "Price note \(note.frame) sits under \(dock.frame)")
                shot(app, name: "tab-qqq")
                selectSymbol(app, "IWM")
                XCTAssertTrue(app.staticTexts["No capture yet for IWM"].waitForExistence(timeout: 4))
                shot(app, name: "tab-iwm")
                selectSymbol(app, "SPY")
                XCTAssertTrue(app.staticTexts["Negative 0DTE net −$36M"].waitForExistence(timeout: 6))
            }
            if tab == "tab-gamma" {
                app.buttons["Delta-adjusted"].tap()
                assertLadderRows(app, mode: "Delta-adjusted")
                shot(app, name: "tab-gamma-da")
                app.buttons["Net gamma"].tap()
                assertLadderRows(app, mode: "Net gamma")
                shot(app, name: "tab-gamma-net")
                scrollLadderToTop(app)
                let columns = app.descendants(matching: .any).matching(identifier: "gamma-columns")
                XCTAssertTrue(columns.firstMatch.waitForExistence(timeout: 6))
                let column = columns.allElementsBoundByIndex.max { $0.frame.height < $1.frame.height } ?? columns.firstMatch
                let strikes = app.descendants(matching: .any).matching(identifier: "ladder-first")
                XCTAssertTrue(strikes.firstMatch.waitForExistence(timeout: 8))
                let first = strikes.allElementsBoundByIndex.first { $0.isHittable } ?? strikes.firstMatch
                XCTAssertGreaterThanOrEqual(first.frame.minY, column.frame.maxY, "First strike \(first.frame) header \(column.frame) \(first.label)")
                XCTAssertTrue(app.staticTexts["DAG · Δ"].exists)
                let atm = app.descendants(matching: .any).matching(identifier: "atm-iv-source").firstMatch
                XCTAssertTrue(atm.label.contains("0DTE ATM chain IV"), atm.label)
                let king = app.descendants(matching: .any).matching(identifier: "ladder-king").allElementsBoundByIndex.first { $0.isHittable }
                if let king {
                    XCTAssertGreaterThanOrEqual(king.frame.minY, column.frame.maxY, "King \(king.frame) is clipped under \(column.frame)")
                }
                let commas = app.staticTexts.matching(NSPredicate(format: "label MATCHES '.*[0-9],[0-9]{3}.*'"))
                XCTAssertEqual(commas.count, 0, commas.firstMatch.label)
            }
            if tab == "tab-trades" {
                XCTAssertTrue(app.buttons["Share CSV"].waitForExistence(timeout: 6))
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '723C'")).firstMatch.exists)
                XCTAssertEqual(app.staticTexts.matching(NSPredicate(format: "label CONTAINS ' / '")).count, 0)
                let segment = app.descendants(matching: .any).matching(identifier: "trade-segment").firstMatch
                XCTAssertTrue(segment.waitForExistence(timeout: 2) || app.buttons["Open"].waitForExistence(timeout: 2))
                XCTAssertTrue(app.buttons["Closed"].exists || app.buttons["Open"].exists)
                XCTAssertTrue(app.descendants(matching: .any)["trade-progress"].waitForExistence(timeout: 2))
                XCTAssertTrue(app.descendants(matching: .any)["trade-demo"].waitForExistence(timeout: 2))
                let peaks = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'peak +'"))
                XCTAssertEqual(peaks.count, 3, "Peak is repeated on an open row")
                let openNet = app.descendants(matching: .any)["trade-net"]
                let openWins = app.descendants(matching: .any)["trade-wins"]
                XCTAssertTrue(openNet.waitForExistence(timeout: 4))
                XCTAssertEqual(openNet.label, "Net +$71", openNet.label)
                XCTAssertEqual(openWins.label, "Wins 2", openWins.label)
                assertTradeLevels(app)
                app.buttons["Closed"].tap()
                let closedRow = app.descendants(matching: .any)["closed-trade"]
                XCTAssertTrue(closedRow.waitForExistence(timeout: 4))
                let legs = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS '749C'")).firstMatch
                XCTAssertTrue(legs.waitForExistence(timeout: 2), "SPY multi-leg close is missing")
                let closedNet = app.descendants(matching: .any)["trade-net"]
                let closedWins = app.descendants(matching: .any)["trade-wins"]
                XCTAssertEqual(closedNet.label, "Net −$85", closedNet.label)
                XCTAssertEqual(closedWins.label, "Wins 1", closedWins.label)
                shot(app, name: "tab-trades-closed")
                assertClearsDock(app, endID: "screen-end-trades", dockID: "tab-trades")
            }
            if tab == "tab-signals" {
                XCTAssertTrue(app.staticTexts["PLAYBOOK BIAS"].waitForExistence(timeout: 5))
                XCTAssertTrue(app.staticTexts["WATCH FEED"].waitForExistence(timeout: 2))
                let feed = app.descendants(matching: .any).matching(identifier: "watch-feed").firstMatch
                XCTAssertTrue(feed.waitForExistence(timeout: 2))
                let note = feed.label.contains("No watch notes for SPY in this session.")
                    || (feed.label.contains("11:06:15") && feed.label.contains("719/723"))
                XCTAssertTrue(note, feed.label)
                XCTAssertNotEqual(feed.label.trimmingCharacters(in: .whitespacesAndNewlines), "11:06:15")
                XCTAssertTrue(app.staticTexts["PAPER · NOT POSTED"].exists)
                XCTAssertTrue(app.staticTexts["LONG"].exists)
                let headline = app.descendants(matching: .any).matching(identifier: "bias-headline").firstMatch
                let rows = app.descendants(matching: .any).matching(identifier: "bias-row").allElementsBoundByIndex
                XCTAssertFalse(rows.contains { $0.label == headline.label && !headline.label.isEmpty }, "Bias headline is repeated as a history row")
            }
        }
        let leaks = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '.md' OR label CONTAINS 'Fut (' OR label CONTAINS[c] 'the box'"))
        XCTAssertEqual(leaks.count, 0, leaks.firstMatch.label)
        XCTAssertTrue(app.staticTexts["Demo data"].waitForExistence(timeout: 5))

        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.staticTexts["More"].waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts["Read-only"].exists)
        var lifts = 0
        let contextRow = app.buttons["more-context"]
        while lifts < 6 && contextRow.exists && contextRow.frame.maxY > app.buttons["tab-more"].frame.minY - 4 {
            app.swipeUp()
            lifts += 1
        }
        XCTAssertTrue(contextRow.isHittable)
        XCTAssertLessThanOrEqual(contextRow.frame.maxY, app.buttons["tab-more"].frame.minY - 4, "Context row sits under the tab bar")
        shot(app, name: "more-menu")

        let modules = ["shadows", "uoa", "pnl", "learning", "research", "belief", "review", "book", "context"]
        for module in modules {
            if module != modules[0] {
                app.buttons["tab-more"].tap()
            }
            let item = app.buttons["more-\(module)"]
            XCTAssertTrue(item.waitForExistence(timeout: 8))
            var lifts = 0
            while lifts < 8 && item.exists && item.frame.maxY > app.buttons["tab-more"].frame.minY - 4 {
                app.swipeUp()
                lifts += 1
            }
            item.tap()
            _ = app.staticTexts["screen-\(module)"].waitForExistence(timeout: 4)
            let pageDock = app.buttons["tab-more"].frame.minY
            let title = app.staticTexts["screen-\(module)"]
            if title.exists {
                XCTAssertLessThanOrEqual(title.frame.maxY, pageDock, "\(module) title sits under the tab bar")
            }
            shot(app, name: "more-\(module)")
            if module == "learning" {
                XCTAssertFalse(app.staticTexts["Cw Roll Up"].exists)
                XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Dag Long'")).firstMatch.exists)
                let pnl = app.staticTexts["P&L"]
                XCTAssertTrue(pnl.waitForExistence(timeout: 4))
                var scrolls = 0
                while scrolls < 10 && pnl.exists && pnl.frame.minY > 200 {
                    app.swipeUp(velocity: .slow)
                    scrolls += 1
                }
                shot(app, name: "more-learning-pnl")
                let dockTop = app.buttons["tab-more"].frame.minY
                let zeros = app.staticTexts.matching(NSPredicate(format: "label CONTAINS '+$0' OR label CONTAINS '−$0' OR label CONTAINS '-$0'"))
                let visible = zeros.allElementsBoundByIndex.filter { $0.frame.maxY > 40 && $0.frame.minY < dockTop }
                XCTAssertEqual(visible.count, 0, visible.map(\.label).joined(separator: " | "))
            }
            if module == "context" {
                XCTAssertTrue(app.staticTexts["MAPPED ZONE"].waitForExistence(timeout: 4))
                XCTAssertTrue(app.staticTexts["IMPLIED MOVE"].exists)
                let iv = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'next-day ATM IV' OR label CONTAINS '0DTE implied ATM IV'")).firstMatch
                XCTAssertTrue(iv.waitForExistence(timeout: 4), "Implied move IV is not labelled apart from the 0DTE chain")
                var scrolls = 0
                while scrolls < 6 && iv.exists && iv.frame.minY > 220 {
                    app.swipeUp(velocity: .slow)
                    scrolls += 1
                }
                shot(app, name: "more-context-iv")
            }
            if module == "uoa" {
                XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '/ /'")).firstMatch.exists)
            }
            assertNoAdjacentDuplicates(app)
            assertClearsDock(app, endID: "screen-end-\(module)", dockID: "tab-more")
        }
    }

    func testAccessibilityExtraLargeWalk() {
        let app = XCUIApplication()
        app.launchArguments = ["-uitest", "-demo", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXL"]
        app.launch()
        XCTAssertTrue(app.staticTexts["NEUTRO"].waitForExistence(timeout: 20))
        XCTAssertTrue(app.staticTexts["Demo data"].exists)
        XCTAssertFalse(app.descendants(matching: .any)["wordmark-monogram"].exists)
        shot(app, name: "axl-live")
        app.buttons["tab-gamma"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["gamma-columns"].waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["DAG · Δ"].exists)
        shot(app, name: "axl-gamma")
        app.buttons["tab-more"].tap()
        let context = app.buttons["more-context"]
        if context.waitForExistence(timeout: 6) {
            context.tap()
            shot(app, name: "axl-context")
        }
        app.buttons["tab-trades"].tap()
        shot(app, name: "axl-trades")
    }

    func testLiveWalkNeedsDashboardSecret() throws {
        throw XCTSkip("Live screenshots need the NEUTRO_DASHBOARD_PASSWORD repository secret. This run walks the demo tape only. The password is never stored in the app.")
    }

    private func assertHeroFeedPill(_ app: XCUIApplication) {
        let pill = app.descendants(matching: .any)["hero-feed-pill"]
        if pill.waitForExistence(timeout: 2) { return }
        let description = app.debugDescription
        let attachment = XCTAttachment(string: description)
        attachment.name = "hero-feed-pill-debug"
        attachment.lifetime = .keepAlways
        add(attachment)
        XCTFail("hero-feed-pill missing\n\(pillContext(description))")
    }

    private func pillContext(_ description: String) -> String {
        let lines = description.components(separatedBy: "\n")
        let hit = lines.firstIndex { line in
            line.contains("Demo data") || line.contains("hero-feed-pill") || line.contains("screen-live")
        }
        guard let hit else {
            return lines.prefix(40).joined(separator: "\n")
        }
        let start = max(0, hit - 12)
        let end = min(lines.count, hit + 16)
        return lines[start..<end].joined(separator: "\n")
    }

    /// The button copies the dot's identifier, so the query also matches "crimson, SPY".
    private func regimeDot(_ app: XCUIApplication, _ symbol: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "identifier == %@ AND label IN %@", "regime-dot-\(symbol)", ["crimson", "teal", "grey"])).firstMatch
    }

    private func assertRegimeDots(_ app: XCUIApplication) {
        for symbol in ["SPY", "QQQ", "IWM"] {
            let dot = regimeDot(app, symbol)
            XCTAssertTrue(dot.waitForExistence(timeout: 4), symbol)
            XCTAssertEqual(dot.label, "crimson", "\(symbol) dot \(dot.label) does not match bundled net gamma")
        }
    }

    private func revealLiveTop(_ app: XCUIApplication, marker: String) {
        let label = app.staticTexts[marker]
        XCTAssertTrue(label.waitForExistence(timeout: 6), marker)
        let scroll = app.scrollViews["live-scroll"].firstMatch
        var pulls = 0
        while pulls < 8 && label.exists && (!label.isHittable || label.frame.minY > 360) {
            scroll.swipeDown()
            pulls += 1
        }
    }

    private func selectSymbol(_ app: XCUIApplication, _ symbol: String) {
        let dot = regimeDot(app, symbol)
        XCTAssertTrue(dot.waitForExistence(timeout: 4), symbol)
        dot.tap()
    }

    private func assertKeyLevelSubtitlesClearTheDock(_ app: XCUIApplication) {
        let dock = app.buttons["tab-live"]
        XCTAssertTrue(dock.waitForExistence(timeout: 4))
        for id in ["level-flip", "level-em"] {
            let subtitle = app.staticTexts[id]
            XCTAssertTrue(subtitle.waitForExistence(timeout: 4), id)
            XCTAssertLessThanOrEqual(subtitle.frame.maxY, dock.frame.minY, "\(id) subtitle \(subtitle.label) \(subtitle.frame) sits under \(dock.frame)")
            assertTextFits(subtitle, fontSize: 11)
        }
    }

    private func assertTextFits(_ element: XCUIElement, fontSize: CGFloat, file: StaticString = #file, line: UInt = #line) {
        let label = element.label
        XCTAssertFalse(label.contains("…") || label.hasSuffix("..."), "Truncated subtitle: \(label)", file: file, line: line)
        let width = element.frame.width
        guard width > 8 else { return }
        let rect = (label as NSString).boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: UIFont.systemFont(ofSize: fontSize)],
            context: nil
        )
        XCTAssertLessThanOrEqual(rect.height, element.frame.height + 6, "\(label) needs \(rect.height) pt in \(element.frame)", file: file, line: line)
    }

    private func assertNoRepeatedWords(_ app: XCUIApplication, file: StaticString = #file, line: UInt = #line) {
        let labels = app.staticTexts.allElementsBoundByIndex.map(\.label) + app.buttons.allElementsBoundByIndex.map(\.label)
        let hits = labels.compactMap { label -> String? in
            guard let word = repeatedWord(in: label) else { return nil }
            return "\(word) in \(label)"
        }
        XCTAssertEqual(hits.count, 0, hits.joined(separator: " | "), file: file, line: line)
    }

    private func repeatedWord(in label: String) -> String? {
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

    private func assertLevelsClearTheDock(_ app: XCUIApplication) {
        let dock = app.buttons["tab-live"]
        let scroll = app.scrollViews["live-scroll"].firstMatch
        XCTAssertTrue(scroll.waitForExistence(timeout: 4))
        for id in ["level-flip", "level-em"] {
            let matches = app.descendants(matching: .any).matching(identifier: id)
            XCTAssertTrue(matches.firstMatch.waitForExistence(timeout: 6), id)
            func shown() -> XCUIElement? {
                let all = matches.allElementsBoundByIndex
                return all.first { $0.exists && $0.isHittable } ?? all.first { $0.exists }
            }
            var tile = shown()
            var nudges = 0
            let limit = dock.frame.minY - 4
            while let current = tile, nudges < 4 {
                let clearOfDock = current.frame.maxY <= limit
                let onScreen = current.isHittable && current.frame.minY >= 160
                if onScreen, clearOfDock { break }
                nudge(scroll, up: current.frame.maxY > limit)
                nudges += 1
                tile = shown()
            }
            XCTAssertNotNil(tile, "\(id) left the accessibility tree after \(nudges) nudges")
            if let tile {
                XCTAssertTrue(tile.isHittable, "\(id) left the screen after \(nudges) nudges \(tile.frame)")
                XCTAssertLessThanOrEqual(tile.frame.maxY, limit, "\(id) \(tile.frame) sits under \(dock.frame) after \(nudges) nudges")
            }
        }
    }

    /// A full swipeUp moves the key-level row from just under the dock to under the header.
    private func nudge(_ scroll: XCUIElement, up: Bool) {
        let start = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.58 : 0.42))
        let end = scroll.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: up ? 0.42 : 0.58))
        start.press(forDuration: 0.05, thenDragTo: end)
    }

    private func assertLadderRows(_ app: XCUIApplication, mode: String) {
        let cells = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'strike-' OR identifier == 'ladder-king'"))
        let visible = cells.allElementsBoundByIndex.filter { $0.isHittable && $0.frame.height > 8 }
        XCTAssertGreaterThanOrEqual(visible.count, 8, "\(mode) shows \(visible.count) ladder rows")
        for cell in visible {
            XCTAssertNotNil(cell.label.range(of: #"net [0-9−-]"#, options: .regularExpression), "\(mode) \(cell.label)")
            XCTAssertFalse(cell.label.contains("net —"), cell.label)
            XCTAssertFalse(cell.label.contains("net 0 ") || cell.label.hasSuffix("net 0"), cell.label)
        }
    }

    private func assertGexBars(_ app: XCUIApplication) {
        let bars = app.descendants(matching: .any).matching(identifier: "gex-bar")
        XCTAssertGreaterThanOrEqual(bars.count, 8, "GEX by strike has \(bars.count) bars")
        for bar in bars.allElementsBoundByIndex {
            XCTAssertNotNil(bar.label.range(of: #"Strike \d"#, options: .regularExpression), bar.label)
        }
    }

    private func assertGammaCentred(_ app: XCUIApplication) {
        let matches = app.descendants(matching: .any).matching(identifier: "ladder-spot")
        XCTAssertTrue(matches.firstMatch.waitForExistence(timeout: 8))
        var shown = matches.firstMatch
        for _ in 0..<20 {
            if let hittable = matches.allElementsBoundByIndex.first(where: \.isHittable) {
                shown = hittable
                break
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        }
        XCTAssertGreaterThan(shown.frame.midY, 180)
        XCTAssertLessThan(shown.frame.midY, app.frame.height * 0.82)
        let king = app.descendants(matching: .any).matching(identifier: "ladder-king").allElementsBoundByIndex.first { $0.isHittable }
        XCTAssertNotNil(king, "King row is not on screen")
        XCTAssertFalse(king?.label.contains("<1%") ?? true, king?.label ?? "")
        let cells = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'strike-' OR identifier == 'ladder-king'"))
        let visible = cells.allElementsBoundByIndex.filter(\.isHittable)
        XCTAssertGreaterThan(visible.count, 2)
        for cell in visible {
            XCTAssertFalse(cell.label.contains("—"), cell.label)
            XCTAssertFalse(cell.label.contains("touch 0"), cell.label)
            XCTAssertFalse(cell.label.contains("net 0") && !cell.label.contains("net 0."), cell.label)
            XCTAssertFalse(cell.label.contains("dag 0") && !cell.label.contains("dag 0."), cell.label)
        }
    }

    private func scrollLadderToTop(_ app: XCUIApplication) {
        let ladder = app.descendants(matching: .any).matching(identifier: "gamma-ladder").firstMatch
        let strikes = app.descendants(matching: .any).matching(identifier: "ladder-first")
        for _ in 0..<12 {
            if let first = strikes.allElementsBoundByIndex.first(where: \.isHittable), first.frame.minY < app.frame.height * 0.7 {
                return
            }
            if ladder.exists { ladder.swipeDown() } else { app.swipeDown() }
        }
    }

    private func assertTradeLevels(_ app: XCUIApplication) {
        let cards = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Stop '")).allElementsBoundByIndex
        let labels = Array(Set(cards.map(\.label)))
        XCTAssertGreaterThanOrEqual(labels.count, 3, cards.map(\.label).joined(separator: " | "))
        var peaks = Set<String>()
        var stops = Set<String>()
        for label in labels {
            let spot = value(in: label, after: "spot")
            let stop = value(in: label, after: "stop")
            let target = value(in: label, after: "target")
            let peak = label.split(separator: " ").last.map(String.init) ?? ""
            XCTAssertNotNil(spot)
            XCTAssertNotNil(stop)
            XCTAssertNotNil(target)
            guard let spot, let stop, let target else { continue }
            XCTAssertLessThanOrEqual(abs(stop - spot) / spot, 0.10, label)
            XCTAssertLessThanOrEqual(abs(target - spot) / spot, 0.10, label)
            XCTAssertLessThan(stop, spot, label)
            XCTAssertGreaterThan(target, spot, label)
            XCTAssertNotEqual(stop, target, label)
            peaks.insert(peak)
            stops.insert(String(stop))
        }
        XCTAssertEqual(peaks.count, labels.count, labels.joined(separator: " | "))
        XCTAssertEqual(stops.count, labels.count, labels.joined(separator: " | "))
        XCTAssertFalse(labels.contains { $0.contains("81.17") || $0.contains("150.54") || $0.contains("145.00") })
    }

    private func value(in label: String, after key: String) -> Double? {
        let folded = label.lowercased()
        guard let range = folded.range(of: key.lowercased() + " ") else { return nil }
        let token = folded[range.upperBound...].split(separator: " ").first.map(String.init) ?? ""
        return Double(token.replacingOccurrences(of: ",", with: ""))
    }

    private func assertNoAdjacentDuplicates(_ app: XCUIApplication) {
        let rows = app.descendants(matching: .any).matching(identifier: "desk-row").allElementsBoundByIndex
            .filter(\.isHittable)
            .sorted { $0.frame.minY < $1.frame.minY }
        var last = ""
        var lastY = -1.0
        for row in rows {
            if abs(row.frame.minY - lastY) < 2 { continue }
            XCTAssertNotEqual(row.label, last, "Adjacent duplicate row \(row.label)")
            last = row.label
            lastY = row.frame.minY
        }
    }

    private func assertClearsDock(_ app: XCUIApplication, endID: String, dockID: String) {
        let end = app.descendants(matching: .any).matching(identifier: endID).firstMatch
        let dock = app.buttons[dockID]
        let titleID = endID.replacingOccurrences(of: "screen-end-", with: "screen-")
        let title = app.descendants(matching: .any).matching(identifier: titleID).firstMatch
        if endID == "screen-end-live", app.staticTexts["SPDR S&P 500 ETF"].waitForExistence(timeout: 2) {
            app.staticTexts["SPDR S&P 500 ETF"].tap()
        } else if title.waitForExistence(timeout: 2), title.isHittable {
            title.tap()
        } else if endID == "screen-end-context", app.staticTexts["Context"].exists {
            app.staticTexts["Context"].firstMatch.tap()
        }
        var swipes = 0
        while swipes < 24 && (!end.exists || end.frame.maxY > dock.frame.minY - 4) {
            app.swipeUp(velocity: .fast)
            swipes += 1
        }
        XCTAssertTrue(end.waitForExistence(timeout: 2), "\(endID) missing. Context \(app.staticTexts["Context"].exists) Book \(app.staticTexts["Book"].exists) More \(app.staticTexts["More"].exists) Reference \(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Reference'")).firstMatch.exists)")
        XCTAssertLessThanOrEqual(end.frame.maxY, dock.frame.minY - 4, "\(endID) \(end.frame) sits under \(dock.frame)")
    }

    @discardableResult
    private func scrollLive(_ app: XCUIApplication, until title: String) -> XCUIElement {
        let target = app.staticTexts[title]
        let anchor = app.staticTexts["SPDR S&P 500 ETF"]
        for _ in 0..<16 {
            if target.exists && target.isHittable { return target }
            if anchor.exists {
                let start = anchor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 10))
                let end = anchor.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 1))
                start.press(forDuration: 0.02, thenDragTo: end)
            } else {
                app.swipeUp(velocity: .fast)
            }
        }
        XCTAssertTrue(target.waitForExistence(timeout: 4), title)
        return target
    }

    private func shot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
