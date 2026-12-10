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

        for tab in ["tab-live", "tab-gamma", "tab-signals", "tab-trades"] {
            let button = app.buttons[tab]
            XCTAssertTrue(button.waitForExistence(timeout: 8))
            button.tap()
            shot(app, name: tab)
            if tab == "tab-live" {
                app.swipeUp()
                shot(app, name: "tab-live-charts")
                app.swipeUp()
                shot(app, name: "tab-live-path")
            }
            if tab == "tab-live" {
                XCTAssertTrue(app.staticTexts["PRICE"].waitForExistence(timeout: 6))
                XCTAssertFalse(app.staticTexts["Waiting for bars"].exists)
                XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'the box'")).firstMatch.exists)
            }
            if tab == "tab-gamma" {
                let column = app.descendants(matching: .any)["gamma-columns"]
                XCTAssertTrue(column.waitForExistence(timeout: 6))
                let dock = app.buttons["tab-gamma"]
                var topLabel = ""
                for _ in 0..<12 {
                    app.swipeDown()
                    let next = topStrike(app)?.label ?? ""
                    if !next.isEmpty && next == topLabel { break }
                    topLabel = next
                }
                let first = topStrike(app)
                XCTAssertNotNil(first, "No strike row after scrolling to the top")
                if let first {
                    XCTAssertGreaterThanOrEqual(first.frame.minY, column.frame.maxY, "First strike \(first.frame) header \(column.frame) \(first.label)")
                }
                var bottomLabel = ""
                for _ in 0..<12 {
                    app.swipeUp()
                    let next = bottomStrike(app)?.label ?? ""
                    if !next.isEmpty && next == bottomLabel { break }
                    bottomLabel = next
                }
                let last = bottomStrike(app)
                XCTAssertNotNil(last, "No strike row after scrolling to the bottom")
                if let last {
                    XCTAssertLessThanOrEqual(last.frame.maxY, dock.frame.minY, "Last strike \(last.frame) tab bar \(dock.frame) \(last.label)")
                }
            }
            if tab == "tab-trades" {
                XCTAssertTrue(app.buttons["Share CSV"].waitForExistence(timeout: 6))
                XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '723C' OR label CONTAINS '749C'")).firstMatch.exists)
            }
            if tab == "tab-signals" {
                XCTAssertTrue(app.staticTexts["PLAYBOOK BIAS"].waitForExistence(timeout: 5))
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
            if module == "belief" { app.swipeUp() }
            let item = app.buttons["more-\(module)"]
            XCTAssertTrue(item.waitForExistence(timeout: 8))
            item.tap()
            _ = app.staticTexts["screen-\(module)"].waitForExistence(timeout: 4)
            let pageDock = app.buttons["tab-more"].frame.minY
            let title = app.staticTexts["screen-\(module)"]
            if title.exists {
                XCTAssertLessThanOrEqual(title.frame.maxY, pageDock, "\(module) title sits under the tab bar")
            }
            shot(app, name: "more-\(module)")
        }
    }

    func testLiveWalkNeedsDashboardSecret() throws {
        throw XCTSkip("Live screenshots need the NEUTRO_DASHBOARD_PASSWORD repository secret. This run walks the demo tape only. The password is never stored in the app.")
    }

    private func strikeRows(_ app: XCUIApplication) -> [XCUIElement] {
        app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Strike '")).allElementsBoundByIndex.filter { $0.isHittable && $0.frame.height > 8 }
    }

    private func topStrike(_ app: XCUIApplication) -> XCUIElement? {
        strikeRows(app).min { $0.frame.minY < $1.frame.minY }
    }

    private func bottomStrike(_ app: XCUIApplication) -> XCUIElement? {
        strikeRows(app).max { $0.frame.maxY < $1.frame.maxY }
    }

    private func shot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
