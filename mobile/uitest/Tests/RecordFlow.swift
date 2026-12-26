import XCTest

/// The normal user flow for the review recording: home screen, icon, first jobs, an event, menu, close, reopen, one more day.
final class RecordFlow: XCTestCase {
    let app = XCUIApplication(bundleIdentifier: "com.innovaconsult.rooftop100")
    let home = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    var web: XCUIElement { app.webViews.firstMatch }
    var started = 0, events = 0, fast = false

    override func setUp() { continueAfterFailure = true }

    func labels() -> [(String, XCUIElement)] {
        web.buttons.allElementsBoundByIndex.compactMap { $0.exists ? ($0.label, $0) : nil }
    }
    func tap(_ e: XCUIElement) { if e.isHittable { e.tap() } else { e.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() } }
    func has(_ s: String, _ re: String) -> Bool { s.range(of: re, options: .regularExpression) != nil }
    var n = 0
    func note(_ s: String) {
        print("FLOW \(s)"); n += 1
        let a = XCTAttachment(data: XCUIScreen.main.screenshot().image.jpegData(compressionQuality: 0.8) ?? Data(), uniformTypeIdentifier: "public.jpeg")
        a.name = String(format: "%02d", n); a.lifetime = .keepAlways; add(a)
    }
    func day() -> Int {
        web.staticTexts.matching(NSPredicate(format: "label MATCHES 'Day [0-9]+'")).allElementsBoundByIndex
            .compactMap { Int($0.label.dropFirst(4)) }.max() ?? 0
    }

    func openFromHome() {
        XCUIDevice.shared.press(.home); sleep(2)
        let icon = home.icons["Freeboard"].firstMatch
        _ = icon.waitForExistence(timeout: 5)
        for _ in 0..<6 where !(icon.exists && icon.isHittable) { home.swipeLeft(); sleep(1) }
        if icon.exists && icon.isHittable { note("icon tapped"); icon.tap() } else { note("icon not found, activate"); app.activate() }
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 30))
        XCTAssertTrue(web.waitForExistence(timeout: 40))
    }

    /// One look at the screen, one action. Returns false when there was nothing to press.
    func step() -> Bool {
        let all = labels(), names = all.map { $0.0 }
        if let c = all.first(where: { $0.0 == "Continue" }) { sleep(1); note("continue"); tap(c.1); return true }
        if let s = all.first(where: { has($0.0, "^(Start|Resume)( |$)") && !has($0.0, "^Start day") }) {
            let jobs = all.filter { has($0.0, "[0-9]+ days?$") && !has($0.0, "^(Start|Resume|Water|Food)( |$)|from day") && !has($0.0, "^[A-Za-z]+ [0-9]") }
            if jobs.count > 1 { let j = jobs[started % min(jobs.count, 3)]; note("job \(j.0)"); tap(j.1); sleep(2) }
            let go = web.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Start' OR label BEGINSWITH 'Resume'")).firstMatch
            note("day \(day()) start \(s.0)"); tap(go.exists ? go : s.1); started += 1; sleep(1); return true
        }
        if names.contains("Pause") || names.contains("Run the days") {
            if !fast, started >= 2, let x = all.first(where: { $0.0 == "Speed 2" }) { fast = true; note("speed 2"); tap(x.1) }
            return false
        }
        if let o = all.first(where: { !has($0.0, "^[A-Za-z]+ [0-9]") && !has($0.0, "^(Menu|Sound|Close|Speed|Today|Compare|Day 1|Water|Food|Power|Materials|Parts|House|Crew|People)") && $0.0.count > 3 && $0.1.frame.minY > 250 }) {
            sleep(3); note("event answer \(o.0)"); tap(o.1); events += 1; sleep(2); return true
        }
        return false
    }

    func testFlow() {
        defer { let a = XCTAttachment(string: labels().map { $0.0 }.joined(separator: "\n")); a.lifetime = .keepAlways; add(a) }
        openFromHome()
        let start = web.buttons["Start day 1"]
        XCTAssertTrue(start.waitForExistence(timeout: 60))
        sleep(3); start.tap(); sleep(3)
        let end = Date().addingTimeInterval(240)
        while Date() < end && !(started >= 5 && events >= 1) { if !step() { usleep(900_000) } }
        note("jobs \(started) events \(events) day \(day())")
        let menu = web.buttons["Menu"].firstMatch
        if menu.waitForExistence(timeout: 10) { tap(menu); sleep(5) }
        note("privacy \(web.staticTexts.matching(NSPredicate(format: "label CONTAINS 'collects and sends no data'")).count)")
        let close = web.buttons["Close"].firstMatch
        if close.waitForExistence(timeout: 5) { tap(close); sleep(2) }
        let before = day()
        app.terminate(); sleep(2)
        openFromHome()
        let resume = web.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Continue, day '")).firstMatch
        XCTAssertTrue(resume.waitForExistence(timeout: 60))
        note("before close day \(before), after reopen \(resume.label)")
        sleep(3); tap(resume); sleep(2)
        let tail = Date().addingTimeInterval(25)
        while Date() < tail { if !step() { usleep(900_000) } }
        note("last day \(day())")
        XCTAssertGreaterThanOrEqual(started, 4)
    }
}
