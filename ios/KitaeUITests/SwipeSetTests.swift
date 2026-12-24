// Kitae for iPhone
// SPDX-License-Identifier: GPL-3.0-or-later

import XCTest

/// Swiping sets away with real touches, in an empty workout and in a day's, as the two list their
/// exercises differently. Both open with the example data of the debug screens.
final class SwipeSetTests: XCTestCase {
    private static let screens = ["emptyworkout", "workout"]
    @MainActor private var app: XCUIApplication { XCUIApplication() }

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    @MainActor
    func testSwipingFromAFieldDeletesTheSet() {
        for screen in Self.screens {
            let before = open(screen)
            swipeRow(1, from: 0.6, to: 0.1)
            XCTAssertEqual(counts(until: { $0.all == before.all - 1 }).all, before.all - 1, screen)
        }
    }

    @MainActor
    func testSwipingFromTheCheckmarkDeletesTheSet() {
        for screen in Self.screens {
            let before = open(screen)
            swipeRow(1, from: 0.9, to: 0.3)
            XCTAssertEqual(counts(until: { $0.all == before.all - 1 }).all, before.all - 1, screen)
        }
    }

    /// Letting go early puts the row back, without ticking the set off or opening its options.
    @MainActor
    func testAShortSwipeChangesNothing() {
        for screen in Self.screens {
            let before = open(screen)
            swipeRow(1, from: 0.9, to: 0.72, velocity: .slow)
            swipeRow(1, from: 0.3, to: 0.12, velocity: .slow)
            sleep(1)
            let after = counts()
            XCTAssertEqual(after.all, before.all, screen)
            XCTAssertEqual(after.done, before.done, "\(screen): the swipe ticked the set off")
            XCTAssertFalse(app.buttons["Delete set"].exists, "\(screen): the swipe opened the set's options")
        }
    }

    /// Scrolling with a finger on a set leaves the set as easy to swipe as before.
    @MainActor
    func testSwipingASetAfterScrollingFromIt() {
        for screen in Self.screens {
            let before = open(screen)
            // Far enough down to stay clear of the title when it's scrolled up.
            let start = row(4).frame.midY
            drag(from: CGPoint(x: 0.5, y: start), to: CGPoint(x: 0.5, y: start - 100))
            sleep(1)
            let scrolled = row(4).frame.midY
            XCTAssertLessThan(scrolled, start - 40, "\(screen): a drag up from a set didn't scroll")
            swipeRow(4, from: 0.6, to: 0.1)
            XCTAssertEqual(counts(until: { $0.all == before.all - 1 }).all, before.all - 1,
                           "\(screen): the set was at \(start), then \(scrolled) of \(app.frame.height)")
        }
    }

    @MainActor
    func testSwipingASetAfterScrollingThereAndBack() {
        for screen in Self.screens {
            let before = open(screen)
            let start = row(4).frame.midY
            drag(from: CGPoint(x: 0.5, y: start), to: CGPoint(x: 0.5, y: start - 100))
            sleep(1)
            let scrolled = row(4).frame.midY
            drag(from: CGPoint(x: 0.5, y: scrolled), to: CGPoint(x: 0.5, y: scrolled + 100))
            sleep(1)
            let back = row(4).frame.midY
            swipeRow(4, from: 0.6, to: 0.1)
            XCTAssertEqual(counts(until: { $0.all == before.all - 1 }).all, before.all - 1,
                           "\(screen): the set was at \(start), \(scrolled), then \(back) of \(app.frame.height)")
        }
    }

    @MainActor
    func testDeletingASetWhileTypingInIt() {
        for screen in Self.screens {
            let before = open(screen)
            XCTAssertTrue(app.buttons["Finish"].exists, screen)
            let y = row(1).frame.midY
            point(CGPoint(x: 0.3, y: y)).tap()
            XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5), screen)
            swipeRow(1, from: 0.6, to: 0.1)
            XCTAssertEqual(counts(until: { $0.all == before.all - 1 }).all, before.all - 1, screen)
            XCTAssertTrue(app.buttons["Finish"].waitForExistence(timeout: 5), "\(screen): Finish didn't come back")
        }
    }

    @MainActor
    func testDeletingASetFromItsOptions() {
        for screen in Self.screens {
            let before = open(screen)
            row(1).tap()
            let delete = app.buttons["Delete set"]
            XCTAssertTrue(delete.waitForExistence(timeout: 5), screen)
            delete.tap()
            XCTAssertEqual(counts(until: { $0.all == before.all - 1 }).all, before.all - 1, screen)
        }
    }

    // MARK: Helpers

    /// Opens a debug screen and returns its counts, once the workout shows.
    @MainActor
    private func open(_ screen: String) -> (done: Int, all: Int) {
        let app = app
        app.launchArguments = ["-KitaeScreen", screen]
        app.launch()
        XCTAssertTrue(row(1).waitForExistence(timeout: 30), "\(screen) didn't open")
        sleep(1)
        let counts = counts()
        XCTAssertGreaterThan(counts.all, 2, "\(screen): couldn't read the number of sets")
        return counts
    }

    /// The label of one of the sets on screen, from the top, which opens the set's options.
    @MainActor
    private func row(_ index: Int) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label MATCHES 'Set .+ options'")).element(boundBy: index)
    }

    /// The done sets and all sets, from under the workout's title.
    @MainActor
    private func counts() -> (done: Int, all: Int) {
        let title = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label MATCHES '.*[0-9]+/[0-9]+ sets.*'")).firstMatch
        guard title.exists, let found = title.label.firstMatch(of: #/(\d+)/(\d+) sets/#),
              let done = Int(found.1), let all = Int(found.2) else { return (-1, -1) }
        return (done, all)
    }

    /// The counts once they're as expected, or as they are after a few seconds.
    @MainActor
    private func counts(until expected: ((done: Int, all: Int)) -> Bool) -> (done: Int, all: Int) {
        for _ in 0..<8 {
            let now = counts()
            if expected(now) { return now }
            usleep(500_000)
        }
        return counts()
    }

    /// Drags across a set's row, between two fractions of the screen's width.
    @MainActor
    private func swipeRow(_ index: Int, from: CGFloat, to: CGFloat, velocity: XCUIGestureVelocity = .default) {
        let y = row(index).frame.midY
        drag(from: CGPoint(x: from, y: y), to: CGPoint(x: to, y: y), velocity: velocity)
    }

    @MainActor
    private func drag(from: CGPoint, to: CGPoint, velocity: XCUIGestureVelocity = .default) {
        point(from).press(forDuration: 0.05, thenDragTo: point(to), withVelocity: velocity, thenHoldForDuration: 0.1)
    }

    /// A point `x` of the way across the screen and `y` points down.
    @MainActor
    private func point(_ place: CGPoint) -> XCUICoordinate {
        app.coordinate(withNormalizedOffset: CGVector(dx: place.x, dy: 0)).withOffset(CGVector(dx: 0, dy: place.y))
    }
}
