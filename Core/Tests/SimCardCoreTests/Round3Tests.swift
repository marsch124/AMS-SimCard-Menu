import XCTest
@testable import SimCardCore

/// One small test for each rule of 0.3: the graph's forecast, the scrambled codes, a swap, Vodafone's text
/// after a swap. All figures and numbers are invented.
final class Round3Tests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return c
    }()
    private let gb = Int64(DataPackage.bytesPerGB)

    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    // MARK: The graph

    func testForecastRunsOutBeforeTheLastDay() {
        let package = DataPackage(sizeGB: 100, days: 28, startDay: "2027-03-01")
        let counter = UsageCounter(days: ["2027-03-01": 4 * gb, "2027-03-02": 4 * gb, "2027-03-03": 2 * gb])
        let f = ForecastRule.make(package, counter: counter, now: at(2027, 3, 3), calendar: calendar)
        XCTAssertEqual(f.used, [.init(day: 0, bytes: 0), .init(day: 1, bytes: 4 * gb), .init(day: 2, bytes: 8 * gb), .init(day: 2.5, bytes: 10 * gb)])
        XCTAssertEqual(f.pacePerDay, 4 * gb, "10 GB in two and a half days")
        XCTAssertEqual(f.atEnd, 112 * gb)
        XCTAssertEqual(f.runsOut, at(2027, 3, 26, 0), "90 GB left at 4 GB a day")
        XCTAssertEqual(f.paceEnd, .init(day: 25, bytes: 100 * gb))
        XCTAssertEqual(Words.forecastLine(f, calendar), "At this pace: used up 26 Mar, 2 days early")
    }

    func testForecastThatLastsAndOneWithoutASize() {
        let counter = UsageCounter(days: ["2027-03-01": 4 * gb, "2027-03-02": 4 * gb, "2027-03-03": 2 * gb])
        let lasts = ForecastRule.make(DataPackage(sizeGB: 200, days: 28, startDay: "2027-03-01"), counter: counter,
                                      now: at(2027, 3, 3), calendar: calendar)
        XCTAssertNil(lasts.runsOut)
        XCTAssertEqual(lasts.paceEnd, .init(day: 28, bytes: 112 * gb))
        XCTAssertEqual(Words.forecastLine(lasts, calendar), "At this pace: 88.0 GB left on 28 Mar")
        let noSize = ForecastRule.make(DataPackage(sizeGB: 0, days: 28, startDay: "2027-03-01"), counter: counter,
                                       now: at(2027, 3, 3), calendar: calendar)
        XCTAssertNil(noSize.sizeBytes)
        XCTAssertEqual(Words.forecastLine(noSize, calendar), "At this pace: about 112 GB by 28 Mar")
    }

    func testForecastStartsWhereCountingBeganAndNeedsADay() {
        // Counting began on day 3 at dawn: no line before it, and six hours count as a whole day for the pace.
        let package = DataPackage(sizeGB: 100, days: 28, startDay: "2027-03-01", extraBytes: 5 * gb)
        let counter = UsageCounter(days: ["2027-03-03": gb])
        let f = ForecastRule.make(package, counter: counter, now: at(2027, 3, 3, 6), calendar: calendar)
        XCTAssertEqual(f.used.first, .init(day: 2, bytes: 5 * gb), "starts where counting began, at what was typed in")
        XCTAssertEqual(f.used.last, .init(day: 2.25, bytes: 6 * gb))
        XCTAssertEqual(f.pacePerDay, gb, "typed-in data is not in the pace")
        // A package that is over has no graph.
        let over = ForecastRule.make(DataPackage(sizeGB: 100, days: 28, startDay: "2027-01-01"), counter: counter,
                                     now: at(2027, 3, 3), calendar: calendar)
        XCTAssertTrue(over.used.isEmpty)
        XCTAssertEqual(Words.forecastLine(over, calendar), "")
    }

    // MARK: A new modem, a new SIM card

    func testOnlyAShortCodeOfANumberIsKept() {
        XCTAssertNil(Identity.key(nil)); XCTAssertNil(Identity.key("  ")); XCTAssertNil(Identity.key("000000000000000"))
        let key = Identity.key("490154203237518")
        XCTAssertEqual(key?.count, 12)
        XCTAssertEqual(key, Identity.key(" 490154203237518 "))
        XCTAssertNotEqual(key, Identity.key("490154203237519"))
        XCTAssertFalse(key?.contains("4901") ?? true)
    }

    func testASwapIsFoundOnlyWhenANumberChanges() {
        var seen = SwapRule.Seen()
        XCTAssertTrue(SwapRule.check(&seen, modem: "aaa", sim: "bbb").nothing, "the first sighting is only remembered")
        XCTAssertTrue(SwapRule.check(&seen, modem: nil, sim: nil).nothing, "blank numbers change nothing")
        XCTAssertEqual(seen, SwapRule.Seen(modem: "aaa", sim: "bbb"))
        XCTAssertEqual(SwapRule.check(&seen, modem: "aaa", sim: "ccc"), SwapRule.Found(newModem: false, newSim: true))
        XCTAssertEqual(SwapRule.check(&seen, modem: "ddd", sim: "ccc"), SwapRule.Found(newModem: true, newSim: false))
        XCTAssertTrue(SwapRule.check(&seen, modem: "ddd", sim: "ccc").nothing)
    }

    func testANewCardStartsTodayWithTheLastSizeAndVodafoneKeepsTheSwapDay() {
        let textTaken = at(2027, 2, 6, 11)
        let old = DataPackage(sizeGB: 120, days: 28, startDay: "2027-02-06", textDate: textTaken)
        let fresh = SwapRule.newPackage(after: old, today: "2027-03-01", countedToday: 300 * 1_048_576)
        XCTAssertEqual(fresh.sizeGB, 120); XCTAssertEqual(fresh.days, 28); XCTAssertEqual(fresh.startDay, "2027-03-01")
        XCTAssertEqual(fresh.countedBefore, 300 * 1_048_576, "today's data before the swap stays with the old card")
        XCTAssertEqual(fresh.startedBySwap, true)

        let counter = UsageCounter(days: ["2027-03-01": gb])
        let oldText = TextMessage(id: "1", number: "Vodafone", text: "VF Info: Tienes 120GB y minutos nacionales ilimitados hasta 05/03/2027",
                                  date: textTaken, unread: false, incoming: true)
        // Only the old card's text, already taken: nothing changes.
        XCTAssertEqual(PackageFromTexts.apply([oldText], to: fresh, counter: counter, calendar: calendar).package, fresh)
        // The welcome text says the card began the day before the swap: the swap day stays, the last day is Vodafone's.
        let welcome = TextMessage(id: "2", number: "Vodafone", text: "VF Info: Tienes 100GB y minutos nacionales ilimitados hasta 27/03/2027",
                                  date: at(2027, 3, 1, 9), unread: true, incoming: true)
        let result = PackageFromTexts.apply([welcome, oldText], to: fresh, counter: counter, calendar: calendar)
        XCTAssertNil(result.ended)
        XCTAssertEqual(result.package.startDay, "2027-03-01")
        XCTAssertEqual(result.package.sizeGB, 100)
        XCTAssertEqual(result.package.days, 27, "1 to 27 March")
        XCTAssertEqual(result.package.countedBefore, fresh.countedBefore)
    }
}
