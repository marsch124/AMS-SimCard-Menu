import XCTest
@testable import SimCardCore

/// One small test for each rule. All values are invented.
final class RulesTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return c
    }()

    private func day(_ y: Int, _ m: Int, _ d: Int, hour: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: hour))!
    }

    private let gb = Int64(DataPackage.bytesPerGB)

    // MARK: Reading

    func testReadingTakesTheModemsWords() {
        let r = ModemReading(fields: [
            "loginfo": "ok", "signalbar": "3", "network_type": "LTE", "ppp_status": "ppp_connected",
            "battery_vol_percent": "78", "battery_charging": "1", "realtime_rx_bytes": "1000", "realtime_tx_bytes": "500",
            "monthly_rx_bytes": "9000", "monthly_tx_bytes": "1000", "sta_count": "3", "wifi_cur_state": "1", "lte_rsrp": "-97",
        ])
        XCTAssertTrue(r.loggedIn); XCTAssertTrue(r.connected); XCTAssertTrue(r.charging)
        XCTAssertEqual(r.signalBars, 3); XCTAssertEqual(r.batteryShown, 78)
        XCTAssertEqual(r.sessionBytes, 1500); XCTAssertEqual(r.monthBytes, 10000)
        XCTAssertEqual(r.devices, 3); XCTAssertEqual(r.wifiOn, true); XCTAssertEqual(r.rsrp, -97)
    }

    func testBlankFieldsStayUnknown() {
        let r = ModemReading(fields: ["loginfo": "", "signalbar": "2", "ppp_status": "ppp_disconnected",
                                      "battery_vol_percent": "", "battery_pers": "", "wifi_cur_state": ""])
        XCTAssertFalse(r.loggedIn); XCTAssertFalse(r.connected)
        XCTAssertNil(r.batteryShown); XCTAssertNil(r.monthBytes); XCTAssertNil(r.wifiOn)
    }

    func testCoarseBatteryLevelBecomesAPercentage() {
        XCTAssertEqual(ModemReading(fields: ["battery_pers": "3"]).batteryShown, 75)
    }

    func testOtherConnectedWordsCountAsConnected() {
        XCTAssertTrue(ModemReading(fields: ["ppp_status": "ipv4_ipv6_connected"]).connected)
        XCTAssertTrue(ModemReading(fields: ["ppp_status": "ppp_connecting"]).changing)
    }

    // MARK: The count

    func testCounterBooksTheDifferenceOnTheDay() {
        var counter = UsageCounter()
        XCTAssertEqual(counter.take(count: 5 * gb, source: "month", at: day(2027, 3, 1), calendar: calendar), 0, "the first reading only starts the count")
        XCTAssertEqual(counter.take(count: 7 * gb, source: "month", at: day(2027, 3, 1), calendar: calendar), 2 * gb)
        XCTAssertEqual(counter.take(count: 8 * gb, source: "month", at: day(2027, 3, 2), calendar: calendar), gb)
        XCTAssertEqual(counter.bytes(on: "2027-03-01"), 2 * gb)
        XCTAssertEqual(counter.total(from: "2027-03-02"), gb)
    }

    func testCounterGoesOnWhenTheModemStartsFromZero() {
        var counter = UsageCounter(lastSeen: 9 * gb, source: "month")
        XCTAssertEqual(counter.take(count: gb / 2, source: "month", at: day(2027, 3, 3), calendar: calendar), gb / 2)
    }

    func testCounterStartsAfreshOnAnotherCountAndSkipsGlitches() {
        var counter = UsageCounter(lastSeen: 9 * gb, source: "month")
        XCTAssertEqual(counter.take(count: gb, source: "session", at: day(2027, 3, 3), calendar: calendar), 0)
        XCTAssertEqual(counter.take(count: 400 * gb, source: "session", at: day(2027, 3, 3), calendar: calendar), 0)
    }

    // MARK: The package

    func testPackageStateOnDaySixteen() {
        let package = DataPackage(sizeGB: 100, days: 28, startDay: "2027-02-25")
        let counter = UsageCounter(days: ["2027-02-24": 9 * gb, "2027-02-25": 30 * gb, "2027-03-10": 28 * gb])
        let state = PackageRules.state(package, counter: counter, now: day(2027, 3, 12), calendar: calendar)
        XCTAssertEqual(state.dayNumber, 16); XCTAssertEqual(state.daysLeft, 12)
        XCTAssertEqual(state.usedBytes, 58 * gb, "days before the first day do not count")
        XCTAssertEqual(state.leftBytes, 42 * gb)
        XCTAssertEqual(state.budgetPerDay, 42 * gb / 13, "today counts as one of the days left")
        XCTAssertEqual(DayKey.of(state.lastDay!, calendar), "2027-03-24")
        XCTAssertFalse(state.over)
    }

    func testPackageLeavesOutWhatTheOldCardUsedOnTheFirstDay() {
        let package = DataPackage(sizeGB: 50, days: 28, startDay: "2027-03-12", countedBefore: 3 * gb, extraBytes: gb)
        let counter = UsageCounter(days: ["2027-03-12": 5 * gb])
        let state = PackageRules.state(package, counter: counter, now: day(2027, 3, 12), calendar: calendar)
        XCTAssertEqual(state.usedBytes, 3 * gb, "5 counted − 3 of the old card + 1 typed in")
        XCTAssertEqual(state.dayNumber, 1)
    }

    func testPackageLastDayAndOver() {
        let package = DataPackage(sizeGB: 10, days: 28, startDay: "2027-03-01")
        let last = PackageRules.state(package, counter: UsageCounter(), now: day(2027, 3, 28), calendar: calendar)
        XCTAssertEqual(last.daysLeft, 0); XCTAssertFalse(last.over)
        let after = PackageRules.state(package, counter: UsageCounter(), now: day(2027, 3, 29), calendar: calendar)
        XCTAssertTrue(after.over); XCTAssertNil(after.budgetPerDay)
    }

    func testPackageWithoutASizeOnlyCounts() {
        let state = PackageRules.state(DataPackage(startDay: "2027-03-01"), counter: UsageCounter(days: ["2027-03-02": gb]),
                                       now: day(2027, 3, 3), calendar: calendar)
        XCTAssertNil(state.leftBytes); XCTAssertNil(state.share); XCTAssertEqual(state.usedBytes, gb)
    }

    // MARK: Notices

    private func state(share: Double, daysLeft: Int = 12) -> PackageState {
        PackageState(usedBytes: Int64(share * 100) * gb, leftBytes: Int64((1 - share) * 100) * gb, share: share,
                     dayNumber: 28 - daysLeft, days: 28, daysLeft: daysLeft, lastDay: nil, budgetPerDay: nil)
    }

    private func check(_ reading: ModemReading? = nil, up: Bool = true, byYou: Bool = false, package: PackageState? = nil,
                       messages: [TextMessage]? = nil, at: Date, switches: NoticeSwitches = NoticeSwitches(),
                       _ memory: inout NoticeMemory) -> [Notice] {
        NoticeRules.check(reading: reading, up: up, turnedOffByYou: byYou, package: package, messages: messages, now: at,
                          switches: switches, memory: &memory)
    }

    func testBatteryNoticeOnceUntilItIsFineAgain() {
        var memory = NoticeMemory()
        let low = ModemReading(fields: ["battery_vol_percent": "19", "battery_charging": "0"])
        XCTAssertEqual(check(low, at: day(2027, 3, 1), &memory), [.batteryLow(words: "19 %")])
        XCTAssertEqual(check(low, at: day(2027, 3, 1), &memory), [])
        _ = check(ModemReading(fields: ["battery_vol_percent": "19", "battery_charging": "1"]), at: day(2027, 3, 1), &memory)
        XCTAssertEqual(check(low, at: day(2027, 3, 1), &memory), [.batteryLow(words: "19 %")], "ready again after charging")
    }

    func testACoarseBatteryIsShownAsBarsAndOneBarIsLow() {
        let two = ModemReading(fields: ["battery_pers": "2", "battery_charging": "0"])
        XCTAssertEqual(Words.battery(two), "2 of 4 bars"); XCTAssertTrue(two.batteryCoarse); XCTAssertFalse(two.batteryLow)
        var memory = NoticeMemory()
        let one = ModemReading(fields: ["battery_pers": "1", "battery_charging": "0"])
        XCTAssertEqual(check(one, at: day(2027, 3, 1), &memory), [.batteryLow(words: "1 of 4 bars")])
    }

    func testDataNoticesAtEightyAndAtAHundred() {
        var memory = NoticeMemory()
        XCTAssertEqual(check(package: state(share: 0.79), at: day(2027, 3, 1), &memory), [])
        XCTAssertEqual(check(package: state(share: 0.81), at: day(2027, 3, 1), &memory), [.dataNearlyUsed(percent: 81)])
        XCTAssertEqual(check(package: state(share: 0.9), at: day(2027, 3, 1), &memory), [])
        XCTAssertEqual(check(package: state(share: 1.0), at: day(2027, 3, 1), &memory), [.dataUsedUp])
        XCTAssertEqual(check(package: state(share: 1.1), at: day(2027, 3, 1), &memory), [])
    }

    func testInternetLostAfterAMinuteAndBack() {
        var memory = NoticeMemory()
        let start = day(2027, 3, 1)
        XCTAssertEqual(check(up: false, at: start, &memory), [])
        XCTAssertEqual(check(up: false, at: start.addingTimeInterval(59), &memory), [])
        XCTAssertEqual(check(up: false, at: start.addingTimeInterval(61), &memory), [.internetLost])
        XCTAssertEqual(check(up: false, at: start.addingTimeInterval(120), &memory), [])
        XCTAssertEqual(check(up: true, at: start.addingTimeInterval(200), &memory), [.internetBack(downSeconds: 200)])
    }

    func testNoLostNoticeWhenYouSwitchedItOffOrItCameBackSoon() {
        var memory = NoticeMemory()
        let start = day(2027, 3, 1)
        XCTAssertEqual(check(up: false, byYou: true, at: start, &memory), [])
        XCTAssertEqual(check(up: false, byYou: true, at: start.addingTimeInterval(600), &memory), [])
        _ = check(up: false, at: start.addingTimeInterval(700), &memory)
        XCTAssertEqual(check(up: true, at: start.addingTimeInterval(730), &memory), [], "back within the minute: nothing told")
    }

    func testNewMessageNoticeButNotForTheOnesAlreadyThere() {
        var memory = NoticeMemory()
        let old = TextMessage(id: "1", number: "22000", text: "Welcome", date: nil, unread: true, incoming: true)
        XCTAssertEqual(check(messages: [old], at: day(2027, 3, 1), &memory), [], "the first look only remembers")
        let fresh = TextMessage(id: "2", number: "+34 600 000 000", text: "Hola", date: nil, unread: true, incoming: true)
        XCTAssertEqual(check(messages: [fresh, old], at: day(2027, 3, 1), &memory), [.newMessage(from: "+34 600 000 000", text: "Hola")])
        XCTAssertEqual(check(messages: [fresh, old], at: day(2027, 3, 1), &memory), [])
    }

    func testCardEndsNoticeThreeDaysBeforeAndOnTheLastDay() {
        var memory = NoticeMemory()
        XCTAssertEqual(check(package: state(share: 0.1, daysLeft: 4), at: day(2027, 3, 1), &memory), [])
        XCTAssertEqual(check(package: state(share: 0.1, daysLeft: 3), at: day(2027, 3, 1), &memory), [.cardEnds(daysLeft: 3)])
        XCTAssertEqual(check(package: state(share: 0.1, daysLeft: 2), at: day(2027, 3, 1), &memory), [])
        XCTAssertEqual(check(package: state(share: 0.1, daysLeft: 0), at: day(2027, 3, 1), &memory), [.cardEnds(daysLeft: 0)])
        XCTAssertEqual(check(package: state(share: 0.1, daysLeft: 0), at: day(2027, 3, 1), &memory), [])
    }

    func testASwitchedOffNoticeIsNotToldButRemembered() {
        var memory = NoticeMemory()
        var switches = NoticeSwitches()
        switches.data = false
        XCTAssertEqual(check(package: state(share: 0.85), at: day(2027, 3, 1), switches: switches, &memory), [])
        XCTAssertEqual(memory.dataTold, 80)
    }

    // MARK: The mark

    func testMarkBlueAmberGrey() {
        let up = ModemReading(fields: ["ppp_status": "ppp_connected", "battery_vol_percent": "80"])
        XCTAssertEqual(Attention.state(reachable: true, passwordSet: true, wrongPassword: false, reading: up, package: state(share: 0.2)), .fine)
        XCTAssertEqual(Attention.state(reachable: false, passwordSet: true, wrongPassword: false, reading: up, package: nil),
                       .off("The modem does not answer"))
        let down = ModemReading(fields: ["ppp_status": "ppp_disconnected"])
        XCTAssertEqual(Attention.state(reachable: true, passwordSet: true, wrongPassword: false, reading: down, package: nil),
                       .off("Mobile internet is off"))
        if case .needsYou(let reasons) = Attention.state(reachable: true, passwordSet: false, wrongPassword: false, reading: up,
                                                         package: state(share: 0.85, daysLeft: 2)) {
            XCTAssertEqual(reasons.count, 3)
        } else { XCTFail("amber expected") }
    }

    // MARK: Reconnect

    func testReconnectOnlyAfterAMinuteAndNotTooOften() {
        func should(on: Bool = true, byYou: Bool = false, connected: Bool = false, downFor: Double, since: Double? = nil) -> Bool {
            Reconnect.shouldTry(switchOn: on, turnedOffByYou: byYou, reachable: true, loggedIn: true, simReady: true,
                                connected: connected, changing: false, downFor: downFor, sinceLastTry: since)
        }
        XCTAssertFalse(should(downFor: 30))
        XCTAssertTrue(should(downFor: 61))
        XCTAssertFalse(should(downFor: 200, since: 120))
        XCTAssertTrue(should(downFor: 400, since: 301))
        XCTAssertFalse(should(byYou: true, downFor: 400))
        XCTAssertFalse(should(on: false, downFor: 400))
        XCTAssertFalse(should(connected: true, downFor: 400))
    }

    // MARK: History and places

    func testHistoryKeepsOneReadingEveryFifteenSecondsForADay() {
        var history = History()
        let start = day(2027, 3, 1)
        history.add(Sample(t: start))
        history.add(Sample(t: start.addingTimeInterval(5)))
        history.add(Sample(t: start.addingTimeInterval(15)))
        XCTAssertEqual(history.samples.count, 2)
        history.add(Sample(t: start.addingTimeInterval(86_500)))
        XCTAssertEqual(history.samples.count, 1, "readings older than a day go")
    }

    func testHistoryRunsBreakAtAPause() {
        let start = day(2027, 3, 1)
        let samples = [0, 15, 30, 400, 415].map { Sample(t: start.addingTimeInterval($0)) }
        XCTAssertEqual(History.runs(samples).map(\.count), [3, 2])
    }

    func testPlacesWithinFiveHundredMetresAreOnePlace() {
        var places: [Place] = []
        PlaceRules.book(latitude: 43.4623, longitude: -3.8100, day: "2027-03-01", bytes: gb, in: &places)
        PlaceRules.book(latitude: 43.4630, longitude: -3.8105, day: "2027-03-02", bytes: gb, in: &places)
        PlaceRules.book(latitude: 43.4630, longitude: -3.8105, day: "2027-03-02", bytes: gb, in: &places)
        PlaceRules.book(latitude: 43.4290, longitude: -3.8420, day: "2027-03-03", bytes: gb, in: &places)
        XCTAssertEqual(places.count, 2)
        XCTAssertEqual(places[0].days, ["2027-03-01", "2027-03-02"])
        XCTAssertEqual(places[0].bytes, 3 * gb)
    }

    // MARK: Devices

    func testOneDeviceWithTwoAddressesIsShownOnce() {
        let json = """
        {"station_list":[{"hostname":"Blue phone","mac_addr":"02:00:00:00:00:04","ip_addr":"fe80::1"},
         {"hostname":"Kitchen iPad","mac_addr":"02:00:00:00:00:03","ip_addr":"192.168.188.103"},
         {"hostname":"Blue phone","mac_addr":"02:00:00:00:00:04","ip_addr":"192.168.188.104"},
         {"hostname":"","mac_addr":"02:00:00:00:00:05","ip_addr":"192.168.188.105"}]}
        """
        let devices = ConnectedDevice.parse(Data(json.utf8))
        XCTAssertEqual(devices.map(\.name), ["Blue phone", "Kitchen iPad", ""])
        XCTAssertEqual(devices[0].ip, "192.168.188.104", "the address with dots is kept")
    }

    // MARK: Words

    func testWords() {
        XCTAssertEqual(Words.data(891_289_600), "850 MB")
        XCTAssertEqual(Words.data(Int64(41.2 * DataPackage.bytesPerGB)), "41.2 GB")
        XCTAssertEqual(Words.data(128 * gb), "128 GB")
        XCTAssertEqual(Words.size(100), "100 GB"); XCTAssertEqual(Words.size(37.5), "37.5 GB")
        XCTAssertEqual(Words.speed(262_500), "2.1 Mbit/s"); XCTAssertEqual(Words.speed(50_000), "400 kbit/s")
        XCTAssertEqual(Words.speed(nil), "\u{2013}")
        XCTAssertEqual(Words.network("LTE"), "4G"); XCTAssertEqual(Words.network("HSPA+"), "3G")
        XCTAssertEqual(Words.network(""), "No network")
        XCTAssertEqual(Words.bars(1), "1 bar"); XCTAssertEqual(Words.bars(3), "3 bars")
        XCTAssertEqual(Words.span(45), "45 s"); XCTAssertEqual(Words.span(4800), "1 h 20 min")
        XCTAssertEqual(Words.signalWord(rsrp: -97), "good"); XCTAssertEqual(Words.signalWord(rsrp: -120), "very weak")
    }

    func testHoverSaysChargingWithoutALevel() {
        let reading = ModemReading(fields: ["ppp_status": "ppp_connected", "battery_charging": "1", "signalbar": "2", "network_type": "LTE"])
        XCTAssertTrue(Words.hover(mark: .fine, reading: reading, package: nil, sizeSet: false).contains("Modem charging"))
    }

    func testPackageLine() {
        XCTAssertEqual(Words.packageLine(PackageState(usedBytes: 0, leftBytes: 13 * gb, share: 0.5, dayNumber: 16, days: 28,
                                                      daysLeft: 12, lastDay: nil, budgetPerDay: gb)), "Day 16 of 28 \u{00B7} 1.0 GB a day")
        XCTAssertEqual(Words.packageLine(PackageState(usedBytes: 0, leftBytes: 0, share: 1, dayNumber: 30, days: 28,
                                                      daysLeft: -2, lastDay: nil, budgetPerDay: nil)), "The 28 days are over")
    }

    // MARK: The keeper and the menu bar place (rules shared with the other menu bar apps)

    func testKeeperAndPlace() {
        XCTAssertTrue(Keeper.handsOver(wanted: true, openedByKeeper: false, plain: false, inApplications: true))
        XCTAssertFalse(Keeper.handsOver(wanted: true, openedByKeeper: true, plain: false, inApplications: true))
        XCTAssertTrue(BarPlace.needsRepair(saved: 5000, visible: false, unseenSeconds: 11))
        XCTAssertFalse(BarPlace.needsRepair(saved: 236, visible: false, unseenSeconds: 60))
        let me = OneCopy.Copy(started: 10, pid: 5)
        XCTAssertEqual(OneCopy.earlier(than: me, among: [OneCopy.Copy(started: 9, pid: 7), OneCopy.Copy(started: 11, pid: 2)]).count, 1)
    }
}
