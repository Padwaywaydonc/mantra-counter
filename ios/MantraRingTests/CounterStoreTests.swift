import XCTest
@testable import MantraRing

final class CounterStoreTests: XCTestCase {
    private var defaults: UserDefaults!
    private var today = Date(timeIntervalSince1970: 1_793_600_000)
    private let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    override func setUp() {
        defaults = UserDefaults(suiteName: "CounterStoreTests")
        defaults.removePersistentDomain(forName: "CounterStoreTests")
    }

    private func makeStore() -> CounterStore {
        CounterStore(defaults: defaults, calendar: utc) { [unowned self] in today }
    }

    func testIncrementCountsToday() {
        let store = makeStore()
        store.increment()
        store.increment()
        XCTAssertEqual(store.todayCount, 2)
        XCTAssertEqual(store.days.count, 1)
    }

    func testDecrementNeverGoesBelowZero() {
        let store = makeStore()
        store.decrement()
        XCTAssertEqual(store.todayCount, 0)
    }

    func testNewDayStartsAtZeroAndKeepsHistory() {
        let store = makeStore()
        store.increment()
        today = today.addingTimeInterval(86_400)
        XCTAssertEqual(store.todayCount, 0)
        store.increment()
        XCTAssertEqual(store.days.map(\.count), [1, 1])
    }

    func testPersistsAcrossLaunches() {
        makeStore().increment()
        XCTAssertEqual(makeStore().todayCount, 1)
    }

    func testKeepsAtMost365Days() {
        let store = makeStore()
        for _ in 0..<370 {
            store.increment()
            today = today.addingTimeInterval(86_400)
        }
        XCTAssertEqual(store.days.count, CounterStore.maxDays)
    }

    func testHistoryLabelShowsWeekdayAndDate() {
        let label = HistoryView.label(for: "2026-11-02", today: today, locale: Locale(identifier: "en_GB"))
        XCTAssertTrue(label.contains("Monday") && label.contains("2") && label.contains("November"), label)
        XCTAssertFalse(label.contains("2026"), label)
    }

    func testHistoryLabelAddsYearForOlderYears() {
        let label = HistoryView.label(for: "2025-03-14", today: today, locale: Locale(identifier: "en_GB"))
        XCTAssertTrue(label.contains("2025"), label)
    }

    func testMeditationMinutesAddUpPerDay() {
        let store = makeStore()
        store.addMeditation(minutes: 10)
        store.addMeditation(minutes: 25)
        store.increment()
        XCTAssertEqual(store.todayMeditationMinutes, 35)
        XCTAssertEqual(store.todayCount, 1)
    }

    func testZeroMinutesAreNotRecorded() {
        let store = makeStore()
        store.addMeditation(minutes: 0)
        XCTAssertTrue(store.days.isEmpty)
    }

    func testLoadsDaysSavedBeforeMeditationMinutes() {
        defaults.set(#"[{"day":"2026-11-02","count":42}]"#.data(using: .utf8), forKey: "days")
        let store = makeStore()
        XCTAssertEqual(store.days.first?.count, 42)
        XCTAssertEqual(store.days.first?.meditationMinutes, 0)
    }

    func testProstrationsPerDay() {
        let store = makeStore()
        store.addProstration()
        store.addProstration()
        store.removeProstration()
        XCTAssertEqual(store.todayProstrations, 1)
        store.removeProstration()
        store.removeProstration()
        XCTAssertEqual(store.todayProstrations, 0)
    }

    func testSetTodayCountTakesOverRingTotal() {
        let store = makeStore()
        store.increment()
        store.setTodayCount(352)
        XCTAssertEqual(store.todayCount, 352)
    }

    func testTypedInTotalsReplaceTodaysValues() {
        let store = makeStore()
        store.addProstration()
        store.setTodayProstrations(54)
        store.setTodayMeditation(minutes: 25)
        XCTAssertEqual(store.todayProstrations, 54)
        XCTAssertEqual(store.todayMeditationMinutes, 25)
        store.setTodayProstrations(-3)
        store.setTodayMeditation(minutes: -1)
        XCTAssertEqual(store.todayProstrations, 0)
        XCTAssertEqual(store.todayMeditationMinutes, 0)
    }
}
