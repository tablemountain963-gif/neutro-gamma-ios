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
        }
        XCTAssertTrue(app.staticTexts["Demo data"].waitForExistence(timeout: 5))

        app.buttons["tab-more"].tap()
        XCTAssertTrue(app.buttons["more-shadows"].waitForExistence(timeout: 8))
        shot(app, name: "more-menu")

        let modules = ["shadows", "uoa", "pnl", "learning", "research", "belief", "review", "book", "context"]
        for module in modules {
            if module != modules[0] {
                app.buttons["tab-more"].tap()
            }
            let item = app.buttons["more-\(module)"]
            XCTAssertTrue(item.waitForExistence(timeout: 8))
            item.tap()
            let opened = app.descendants(matching: .any)["screen-\(module)"]
            if !opened.waitForExistence(timeout: 3) {
                app.staticTexts[item.label].firstMatch.tap()
            }
            XCTAssertTrue(opened.waitForExistence(timeout: 6), "Did not open \(module). Header is \(app.descendants(matching: .any)["header-chips"].label)")
            shot(app, name: "more-\(module)")
        }
    }

    func testLiveWalkNeedsDashboardSecret() throws {
        throw XCTSkip("Live screenshots need the NEUTRO_DASHBOARD_PASSWORD repository secret. This run walks the demo tape only. The password is never stored in the app.")
    }

    private func shot(_ app: XCUIApplication, name: String) {
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
