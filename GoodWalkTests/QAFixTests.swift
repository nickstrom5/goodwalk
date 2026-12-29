import XCTest
@testable import GoodWalk

/// Bugs found in the October QA pass, pinned so they stay fixed.
@MainActor
final class QAFixTests: XCTestCase {
    private var defaults: UserDefaults!
    private let suite = "goodwalk.tests.qafixes"

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suite)
        defaults = UserDefaults(suiteName: suite)
    }

    private func twoDogs() -> (AppState, rex: DogProfile, juno: DogProfile) {
        let state = AppState(defaults: defaults, tracker: MockDistanceTracker())
        var rex = DogProfile(); rex.name = "Rex"; rex.goalMinutes = 60
        var juno = DogProfile(); juno.name = "Juno"; juno.goalMinutes = 30
        state.replaceDogs([rex, juno])
        return (state, rex, juno)
    }

    // MARK: - The timer fills the ring of a dog who is on the walk

    func testTheRingIsTheDogOnScreenWhenTheyCameAlong() {
        let (state, rex, juno) = twoDogs()
        state.select(rex.id)
        state.seedActiveWalk(start: Date().addingTimeInterval(-600), dogIDs: [rex.id, juno.id])
        XCTAssertEqual(state.ringDog().id, rex.id)
    }

    func testTheRingMovesToADogOnTheWalkWhenTheOneOnScreenStayedHome() {
        let (state, rex, juno) = twoDogs()
        state.select(rex.id)
        state.seedActiveWalk(start: Date().addingTimeInterval(-600), dogIDs: [juno.id])
        XCTAssertEqual(state.ringDog().id, juno.id)
        XCTAssertEqual(state.ringDog().dailyGoal, 30)
    }

    // MARK: - A day that starts at 01:00 doesn't break the streak

    /// Chile moves its clocks at midnight: on 6 Sep 2026 Santiago goes from 23:59:59 to 01:00.
    func testAStreakRunsThroughAMidnightClockChange() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "America/Santiago")!
        func noon(_ day: Int) -> Date {
            cal.date(from: DateComponents(year: 2026, month: 9, day: day, hour: 12))!
        }
        let walks = (4...7).map { day in
            Walk(start: noon(day), minutes: 30, distanceMeters: 1600, distanceEstimated: true, source: .quickLog)
        }
        let stats = Stats.compute(walks: walks, goalMinutes: 30, today: noon(7), calendar: cal)
        XCTAssertEqual(stats.streak, 4)

        var dog = DogProfile(); dog.addedOn = noon(1)
        let household = Stats.Household.compute(dogs: [dog], walks: walks, today: noon(7), calendar: cal)
        XCTAssertEqual(household.streak, 4)
    }

    // MARK: - Settings and copy

    func testRefreshingForTodayKeepsTheNumbersTheLogGives() {
        let (state, rex, _) = twoDogs()
        state.select(rex.id)
        state.quickLog(minutes: 25, source: .quickLog, dogIDs: [rex.id])
        state.refreshForToday()
        XCTAssertEqual(state.stats.minutesToday, 25)
    }

    // MARK: - December QA

    /// Build 5 kept each walk's time zone in memory but never wrote it down, so the day a walk
    /// was logged on still moved after a flight once the app had been closed.
    func testAWalkKeepsItsTimeZoneAfterARelaunch() {
        let (state, rex, _) = twoDogs()
        state.quickLog(minutes: 25, source: .quickLog, dogIDs: [rex.id])
        XCTAssertNotNil(state.walks[0].timeZoneID)
        let relaunched = AppState(defaults: defaults, tracker: MockDistanceTracker())
        XCTAssertEqual(relaunched.walks[0].timeZoneID, state.walks[0].timeZoneID)
    }

    func testATimerLeftRunningOvernightIsCapped() {
        let (state, _, _) = twoDogs()
        let start = Date().addingTimeInterval(-14 * 3600)
        state.startWalk(source: "test", at: start)
        let walk = state.finishWalk()
        XCTAssertEqual(walk?.minutes, 8 * 60)
        XCTAssertEqual(walk?.distanceMeters ?? 0, WalkPlan.estimatedMeters(forMinutes: 8 * 60), accuracy: 0.1)
    }

    func testAnOrdinaryWalkIsNotCapped() {
        let (state, _, _) = twoDogs()
        let start = Date().addingTimeInterval(-42 * 60)
        state.startWalk(source: "test", at: start)
        XCTAssertEqual(state.finishWalk()?.minutes, 42)
    }

    func testTheWidgetFollowsTheDogAndTheirMinutes() {
        let (state, rex, juno) = twoDogs()
        state.select(rex.id)
        state.quickLog(minutes: 25, source: .quickLog, dogIDs: [rex.id])
        XCTAssertEqual(defaults.string(forKey: AppGroup.Key.dogName), "Rex")
        XCTAssertEqual(defaults.integer(forKey: AppGroup.Key.minutesToday), 25)
        state.select(juno.id)
        XCTAssertEqual(defaults.string(forKey: AppGroup.Key.dogName), "Juno")
        XCTAssertEqual(defaults.integer(forKey: AppGroup.Key.minutesToday), 0)
        XCTAssertEqual(defaults.integer(forKey: AppGroup.Key.goalMinutes), 30)
    }

    func testTheRateLinkIsSet() {
        XCTAssertEqual(Support.reviewURL?.absoluteString,
                       "https://apps.apple.com/app/id6814555254?action=write-review")
    }
}
