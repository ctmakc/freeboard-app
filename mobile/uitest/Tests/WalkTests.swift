import XCTest

/// Start a run, reach day 3 by tapping, kill the app, open it again: the run goes on from the same day.
final class WalkTests: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.innovaconsult.rooftop100")
    var dir = ""

    override func setUp() {
        continueAfterFailure = false
        dir = "/tmp/walk/" + UIDevice.current.name.replacingOccurrences(of: " ", with: "_")
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        XCUIDevice.shared.orientation = .portrait
    }

    override func tearDown() { shot("99-last") }

    func shot(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: "\(dir)/\(name).png"))
    }

    var web: XCUIElement { app.webViews.firstMatch }

    func button(_ format: String) -> XCUIElement? {
        web.buttons.matching(NSPredicate(format: format)).allElementsBoundByIndex.first { $0.exists && $0.isHittable }
    }

    /// The highest "Day N" written on the screen (the header of the dock).
    func day() -> Int {
        web.staticTexts.matching(NSPredicate(format: "label MATCHES 'Day [0-9]+'")).allElementsBoundByIndex
            .compactMap { Int($0.label.dropFirst(4)) }.max() ?? 0
    }

    func testWalk() {
        app.launch()
        XCTAssertTrue(web.waitForExistence(timeout: 30))
        let screen = app.windows.firstMatch.frame
        XCTAssertEqual(web.frame.width, screen.width, accuracy: 1)
        XCTAssertEqual(web.frame.height, screen.height, accuracy: 1)

        let start = web.buttons["Start day 1"]
        XCTAssertTrue(start.waitForExistence(timeout: 60))
        sleep(2)
        shot("01-title")
        start.tap()
        sleep(2)
        shot("02-jobs")

        let end = Date().addingTimeInterval(150)
        while day() < 3 && Date() < end {
            if let b = button("label BEGINSWITH 'Start' OR label BEGINSWITH 'Resume' OR label == 'Continue'") { b.tap() }
            usleep(700_000)
        }
        let reached = day()
        XCTAssertGreaterThanOrEqual(reached, 3)
        shot("03-day3")
        if UIDevice.current.userInterfaceIdiom == .pad {
            XCUIDevice.shared.orientation = .landscapeLeft; sleep(3); shot("04-landscape")
            XCUIDevice.shared.orientation = .portrait; sleep(2)
        }
        let before = day()
        app.terminate()
        sleep(2)
        app.launch()
        let resume = web.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue, day '")).firstMatch
        XCTAssertTrue(resume.waitForExistence(timeout: 60))
        sleep(2)
        shot("05-reopened")
        let saved = Int(resume.label.components(separatedBy: " ").last ?? "") ?? 0
        try? "before kill: day \(before); after reopen: day \(saved)\n".write(toFile: "\(dir)/days.txt", atomically: true, encoding: .utf8)
        XCTAssertGreaterThanOrEqual(saved, before)
        XCTAssertLessThanOrEqual(saved, before + 4) // days keep rolling between the reading and the kill
        resume.tap()
        sleep(3)
        XCTAssertGreaterThanOrEqual(day(), saved)
        shot("06-continued")
    }
}
