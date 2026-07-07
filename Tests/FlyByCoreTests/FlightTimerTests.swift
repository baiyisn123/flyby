import XCTest
@testable import FlyByCore

final class FlightTimerTests: XCTestCase {
    private let t0 = Date(timeIntervalSinceReferenceDate: 0)

    // MARK: Settings

    func testSettingsClampNonPositiveDurationsToOneMinute() {
        let settings = FlightTimerSettings(focusMinutes: 0, breakMinutes: -5)
        XCTAssertEqual(settings.focusMinutes, 1)
        XCTAssertEqual(settings.breakMinutes, 1)
    }

    // MARK: start / remaining / stop

    func testFreshStateIsIdleAndNotRunning() {
        let state = FlightTimerState()
        XCTAssertEqual(state.phase, .idle)
        XCTAssertFalse(state.isRunning)
        XCTAssertEqual(state.remaining(at: t0), 0)
    }

    func testStartBeginsFocusCountdownForGivenDuration() {
        var state = FlightTimerState()
        state.start(focusMinutes: 5, now: t0)
        XCTAssertEqual(state.phase, .focus)
        XCTAssertTrue(state.isRunning)
        XCTAssertEqual(state.remaining(at: t0), 5 * 60)
    }

    func testStartUsesConfiguredFocusMinutesWhenNotOverridden() {
        var state = FlightTimerState(settings: FlightTimerSettings(focusMinutes: 25))
        state.start(now: t0)
        XCTAssertEqual(state.remaining(at: t0), 25 * 60)
    }

    func testStartClampsNonPositiveOverrideToOneMinute() {
        var state = FlightTimerState()
        state.start(focusMinutes: 0, now: t0)
        XCTAssertEqual(state.remaining(at: t0), 60)
    }

    func testRemainingNeverGoesNegativePastDeadline() {
        var state = FlightTimerState()
        state.start(focusMinutes: 1, now: t0)
        XCTAssertEqual(state.remaining(at: t0.addingTimeInterval(120)), 0)
    }

    func testStopResetsToIdle() {
        var state = FlightTimerState()
        state.start(focusMinutes: 5, now: t0)
        state.stop()
        XCTAssertEqual(state.phase, .idle)
        XCTAssertFalse(state.isRunning)
        XCTAssertEqual(state.remaining(at: t0), 0)
    }

    // MARK: advance — guards

    func testAdvanceWhenIdleReturnsNil() {
        var state = FlightTimerState()
        XCTAssertNil(state.advance(to: t0))
    }

    func testAdvanceBeforeDeadlineReturnsNilAndKeepsPhase() {
        var state = FlightTimerState()
        state.start(focusMinutes: 5, now: t0)
        XCTAssertNil(state.advance(to: t0.addingTimeInterval(299)))
        XCTAssertEqual(state.phase, .focus)
    }

    // MARK: advance — one-shot timer

    func testOneShotTimerCompletesToIdle() {
        var state = FlightTimerState()
        state.start(focusMinutes: 5, now: t0)
        let completion = state.advance(to: t0.addingTimeInterval(5 * 60))
        XCTAssertEqual(completion?.messageKey, "timer.done")
        XCTAssertEqual(state.phase, .idle)
        XCTAssertFalse(state.isRunning)
    }

    func testCompletedOneShotTimerStaysIdleOnFurtherTicks() {
        var state = FlightTimerState()
        state.start(focusMinutes: 5, now: t0)
        _ = state.advance(to: t0.addingTimeInterval(5 * 60))
        XCTAssertNil(state.advance(to: t0.addingTimeInterval(10 * 60)))
    }

    // MARK: advance — pomodoro cycle

    func testPomodoroCyclesFocusBreakFocus() {
        var state = FlightTimerState(
            settings: FlightTimerSettings(focusMinutes: 25, breakMinutes: 5, pomodoro: true)
        )
        state.start(now: t0)

        // Focus block ends -> break begins.
        let focusEnd = t0.addingTimeInterval(25 * 60)
        XCTAssertEqual(state.advance(to: focusEnd)?.messageKey, "timer.focus.done")
        XCTAssertEqual(state.phase, .rest)
        XCTAssertEqual(state.remaining(at: focusEnd), 5 * 60)

        // Break ends -> focus resumes.
        let breakEnd = focusEnd.addingTimeInterval(5 * 60)
        XCTAssertEqual(state.advance(to: breakEnd)?.messageKey, "timer.rest.done")
        XCTAssertEqual(state.phase, .focus)
        XCTAssertEqual(state.remaining(at: breakEnd), 25 * 60)

        // Pomodoro never returns to idle on its own.
        XCTAssertTrue(state.isRunning)
    }

    // MARK: catalog coverage — emitted keys must resolve (no raw key on the banner)

    func testEveryTimerCompletionKeyResolvesInBothLanguages() {
        for key in ["timer.done", "timer.focus.done", "timer.rest.done"] {
            XCTAssertNotEqual(LocalizationCatalog.text(key, for: .chinese), key, "missing zh copy for \(key)")
            XCTAssertNotEqual(LocalizationCatalog.text(key, for: .english), key, "missing en copy for \(key)")
        }
    }

    // MARK: advance — custom label eligibility (ADR-001)

    func testOneShotFocusCompletionAllowsCustomLabel() {
        var state = FlightTimerState()
        state.start(focusMinutes: 5, now: t0)
        let completion = state.advance(to: t0.addingTimeInterval(5 * 60))
        XCTAssertEqual(completion?.allowsCustomLabel, true)
    }

    func testPomodoroFocusAllowsCustomLabelButBreakDoesNot() {
        var state = FlightTimerState(
            settings: FlightTimerSettings(focusMinutes: 25, breakMinutes: 5, pomodoro: true)
        )
        state.start(now: t0)
        let focusEnd = t0.addingTimeInterval(25 * 60)
        XCTAssertEqual(state.advance(to: focusEnd)?.allowsCustomLabel, true)
        let breakEnd = focusEnd.addingTimeInterval(5 * 60)
        XCTAssertEqual(state.advance(to: breakEnd)?.allowsCustomLabel, false)
    }

    func testSettingsCarryCustomLabel() {
        XCTAssertEqual(FlightTimerSettings(customLabel: "学习 3 小时").customLabel, "学习 3 小时")
        XCTAssertNil(FlightTimerSettings().customLabel)
    }
}
