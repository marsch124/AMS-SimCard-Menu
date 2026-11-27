import XCTest
@testable import SimCardCore

/// One small test for each rule of 0.2. All texts and figures are invented, in the operator's own forms.
final class Round2Tests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Madrid")!
        return c
    }()
    private let gb = Int64(DataPackage.bytesPerGB)

    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    private func text(_ id: String, _ words: String, _ date: Date, from: String = "Vodafone") -> TextMessage {
        TextMessage(id: id, number: from, text: words, date: date, unread: true, incoming: true)
    }

    // MARK: Reading the operator's texts

    func testOperatorTextsAreRead() {
        XCTAssertEqual(OperatorTexts.read("VF Info: Tienes 120GB y minutos nacionales ilimitados hasta 05/03/2027 +Inf m.example"),
                       .package(sizeGB: 120, lastDay: "2027-03-05"))
        XCTAssertEqual(OperatorTexts.read("VF Info: Has consumido el 90% de GB de tu tarifa."), .used(percent: 90))
        XCTAssertEqual(OperatorTexts.read("VF Info: Has consumido 100% de GB de tu tarifa. Ahora navegas a menor velocidad."), .used(percent: 100))
        XCTAssertEqual(OperatorTexts.read("VFInfo:Has realizado una recarga de 12.50 E el 04/02/2027 a las 10:46,si tiene ventajas"),
                       .topUp(euros: 12.5, day: "2027-02-04"))
        XCTAssertEqual(OperatorTexts.read("VF Info: Tu tarifa se renovara el 06/03/2027 00:00 Ten listos 12E de saldo"),
                       .renews(day: "2027-03-06", euros: 12))
        XCTAssertEqual(OperatorTexts.read("VF Info Tarifa : Tu tarifa de prepago es Sample Prepago M y tu numero de movil 600000000."),
                       .plan(name: "Sample Prepago M"))
        XCTAssertNil(OperatorTexts.read("VF Publi: Descarga la App y disfruta"))
        XCTAssertTrue(OperatorTexts.isOperator("Vodafone.")); XCTAssertFalse(OperatorTexts.isOperator("+34600000000"))
    }

    func testANewPackageTextStartsANewCardAndKeepsTheOldOne() {
        let old = DataPackage(sizeGB: 50, days: 28, startDay: "2027-01-10")
        let counter = UsageCounter(days: ["2027-01-20": 20 * gb, "2027-02-08": gb])
        let messages = [
            text("1", "VFInfo:Has realizado una recarga de 5.00 E el 05/02/2027 a las 07:39", at(2027, 2, 5, 7)),
            text("2", "VFInfo:Has realizado una recarga de 10.00 E el 06/02/2027 a las 10:46", at(2027, 2, 6, 10)),
            text("3", "VF Info Tarifa : Tu tarifa de prepago es Sample Prepago L y tu numero de movil 600000000.", at(2027, 2, 6, 10)),
            text("4", "VF Info: Tienes 120GB y minutos nacionales ilimitados hasta 05/03/2027", at(2027, 2, 6, 11)),
        ]
        let result = PackageFromTexts.apply(messages, to: old, counter: counter, calendar: calendar)
        XCTAssertEqual(result.package.startDay, "2027-02-06", "28 days ending on 5 March")
        XCTAssertEqual(result.package.sizeGB, 120)
        XCTAssertEqual(result.package.cost, 15, "the two top-ups just before the first day")
        XCTAssertEqual(result.package.plan, "Sample Prepago L")
        XCTAssertEqual(result.ended?.startDay, "2027-01-10")
        XCTAssertEqual(result.ended?.usedBytes, 21 * gb)
        XCTAssertFalse(result.said.isEmpty)
        // Taken once: the same texts again change nothing.
        let again = PackageFromTexts.apply(messages, to: result.package, counter: counter, calendar: calendar)
        XCTAssertNil(again.ended)
        XCTAssertEqual(again.package, result.package)
    }

    func testTheAppsOwnFirstDayIsReplacedNotKeptAsACard() {
        let guess = DataPackage(startDay: "2027-02-10")
        let counter = UsageCounter(days: ["2027-02-10": 3 * gb])
        let texts = [text("4", "VF Info: Tienes 120GB y minutos nacionales ilimitados hasta 05/03/2027", at(2027, 2, 6, 11))]
        let result = PackageFromTexts.apply(texts, to: guess, counter: counter, calendar: calendar)
        XCTAssertNil(result.ended)
        XCTAssertEqual(result.package.startDay, "2027-02-06")
        XCTAssertEqual(PackageRules.state(result.package, counter: counter, now: at(2027, 2, 10), calendar: calendar).usedBytes, 3 * gb)
    }

    func testAUsedTextOnlyRaisesTheCount() {
        let package = DataPackage(sizeGB: 100, days: 28, startDay: "2027-02-06", textDate: at(2027, 2, 6))
        let counter = UsageCounter(days: ["2027-02-20": 30 * gb])
        let said = [text("9", "VF Info: Has consumido el 90% de GB de tu tarifa.", at(2027, 2, 25))]
        let raised = PackageFromTexts.apply(said, to: package, counter: counter, calendar: calendar).package
        XCTAssertEqual(PackageRules.state(raised, counter: counter, now: at(2027, 2, 25), calendar: calendar).usedBytes, 90 * gb)
        let bigCount = UsageCounter(days: ["2027-02-20": 95 * gb])
        let kept = PackageFromTexts.apply(said, to: package, counter: bigCount, calendar: calendar).package
        XCTAssertEqual(kept.extraBytes, 0, "never lower than the app's own count")
    }

    func testAUsedTextFromAnOlderCardIsLeftOut() {
        let package = DataPackage(sizeGB: 100, days: 28, startDay: "2027-02-06", textDate: at(2027, 2, 6))
        let said = [text("9", "VF Info: Has consumido el 90% de GB de tu tarifa.", at(2027, 2, 1))]
        XCTAssertEqual(PackageFromTexts.apply(said, to: package, counter: UsageCounter(), calendar: calendar).package.extraBytes, 0)
    }

    func testPrice() {
        XCTAssertEqual(Price.perGB(cost: 15, sizeGB: 300)!, 0.05, accuracy: 0.0001)
        XCTAssertEqual(Price.perMonth(cost: 14, days: 28)!, 15.2, accuracy: 0.001)
        XCTAssertNil(Price.perGB(cost: nil, sizeGB: 300))
        XCTAssertEqual(Price.words(15), "15.00 \u{20AC}")
    }

    // MARK: Hours, today, week

    func testTheCounterAlsoCountsHours() {
        var counter = UsageCounter(lastSeen: 0, source: "month")
        counter.take(count: gb, source: "month", at: at(2027, 3, 1, 14), calendar: calendar)
        XCTAssertEqual(counter.bytes(inHour: "2027-03-01 14"), gb)
    }

    func testTooMuchToday() {
        let state = PackageState(usedBytes: 0, leftBytes: 25 * gb, share: 0.5, dayNumber: 19, days: 28, daysLeft: 9,
                                 lastDay: nil, budgetPerDay: nil)
        XCTAssertEqual(TodayRule.budget(state, usedToday: 5 * gb), 3 * gb, "(25 + 5) GB over 10 days")
        XCTAssertTrue(TodayRule.over(state, usedToday: 5 * gb))
        XCTAssertFalse(TodayRule.over(state, usedToday: 2 * gb))
        var memory = NoticeMemory()
        let counter = UsageCounter(days: ["2027-03-01": 5 * gb])
        let notices = NoticeRules.checkDay(package: state, counter: counter, now: at(2027, 3, 1), switches: NoticeSwitches(),
                                           memory: &memory, calendar: calendar)
        XCTAssertEqual(notices.count, 1)
        XCTAssertEqual(NoticeRules.checkDay(package: state, counter: counter, now: at(2027, 3, 1, 20), switches: NoticeSwitches(),
                                            memory: &memory, calendar: calendar), [], "once a day")
    }

    func testWeekOnSundayEvening() {
        let counter = UsageCounter(days: ["2027-02-25": 2 * gb, "2027-02-26": 5 * gb, "2027-02-28": gb])
        XCTAssertFalse(WeekRule.due(now: at(2027, 2, 28, 18), toldWeek: nil, calendar: calendar))
        XCTAssertTrue(WeekRule.due(now: at(2027, 2, 28, 19), toldWeek: nil, calendar: calendar))
        let summary = WeekRule.summary(counter, now: at(2027, 2, 28, 19), calendar: calendar)
        XCTAssertEqual(summary.total, 8 * gb)
        XCTAssertEqual(summary.busiest?.day, "2027-02-26")
        XCTAssertFalse(WeekRule.due(now: at(2027, 2, 28, 21), toldWeek: WeekRule.key(at(2027, 2, 28), calendar), calendar: calendar))
    }

    // MARK: A modem that hangs

    func testStuckWhenThingsGoOutAndNothingComesBack() {
        let start = at(2027, 3, 1)
        let stuck = (0...12).map { HangRule.Point(t: start.addingTimeInterval(Double($0) * 15), down: 1000 + Int64($0) * 100, up: 5000 + Int64($0) * 4000, connected: true) }
        XCTAssertTrue(HangRule.stuck(stuck, now: start.addingTimeInterval(180)))
        let quiet = (0...12).map { HangRule.Point(t: start.addingTimeInterval(Double($0) * 15), down: 1000, up: 5000, connected: true) }
        XCTAssertFalse(HangRule.stuck(quiet, now: start.addingTimeInterval(180)), "nothing used is not stuck")
        let fine = (0...12).map { HangRule.Point(t: start.addingTimeInterval(Double($0) * 15), down: Int64($0) * 90_000, up: Int64($0) * 4000, connected: true) }
        XCTAssertFalse(HangRule.stuck(fine, now: start.addingTimeInterval(180)))
        XCTAssertFalse(HangRule.stuck(Array(stuck.prefix(5)), now: start.addingTimeInterval(60)), "too short to tell")
        XCTAssertTrue(HangRule.shouldRestart(switchOn: true, stuck: true, sinceLastRestart: nil))
        XCTAssertFalse(HangRule.shouldRestart(switchOn: true, stuck: true, sinceLastRestart: 600))
        XCTAssertFalse(HangRule.shouldRestart(switchOn: false, stuck: true, sinceLastRestart: nil))
    }

    // MARK: Devices

    func testDeviceRowsTheirWordsAndTheLiveOnes() {
        XCTAssertEqual(DeviceRows.bytes("123.89 MB"), Int64(123.89 * 1_048_576))
        XCTAssertEqual(DeviceRows.bytes("111.43 KB"), Int64(111.43 * 1024))
        XCTAssertEqual(DeviceRows.bytes("1.5 GB"), Int64(1.5 * 1_073_741_824))
        XCTAssertEqual(DeviceRows.bytes(""), 0)
        let json = """
        {"station_list":[
         {"hostname":"Blue phone","mac_addr":"02:00:00:00:00:04","ip_addr":"192.168.188.104","rx":"300.00 MB","tx":"20.00 MB","timestamp":"2027-03-01 10:00:05"},
         {"hostname":"Kitchen iPad","mac_addr":"02:00:00:00:00:03","ip_addr":"192.168.188.103","rx":"10.00 MB","tx":"1.00 MB","timestamp":"2027-03-01 10:00:05"},
         {"hostname":"Kitchen iPad","mac_addr":"02:00:00:00:00:03","ip_addr":"192.168.188.103","rx":"4.00 MB","tx":"2.00 MB","timestamp":"2027-03-01 08:12:00"}]}
        """
        let rows = DeviceRows.parse(Data(json.utf8))
        XCTAssertEqual(rows.count, 3)
        let live = DeviceRows.live(rows)
        XCTAssertEqual(live.map(\.name), ["Blue phone", "Kitchen iPad"])
        XCTAssertEqual(live[1].total, 11 * 1_048_576, "the newest row of the iPad, not the old one")
    }

    func testDeviceCounterCountsEachDevicePerDay() {
        var counter = DeviceCounter()
        let a = DeviceRow(name: "Blue phone", mac: "02:00:00:00:00:04", ip: "", down: 100, up: 0, stamp: "")
        counter.take([a], at: at(2027, 3, 1, 10), calendar: calendar)
        XCTAssertEqual(counter.ranking(on: "2027-03-01").count, 0, "the first look only starts the count")
        var b = a; b.down = 600
        counter.take([b], at: at(2027, 3, 1, 11), calendar: calendar)
        var c = a; c.down = 50
        counter.take([c], at: at(2027, 3, 1, 12), calendar: calendar)
        let ranking = counter.ranking(on: "2027-03-01")
        XCTAssertEqual(ranking.first?.bytes, 550, "500 more, then a new connection of 50")
        XCTAssertEqual(ranking.first?.name, "Blue phone")
    }

    // MARK: Places, PARAGON, Deck Mate, speed

    func testSignalAtAPlace() {
        var place = Place(latitude: 0, longitude: 0)
        XCTAssertNil(place.signal)
        place.addSignal(-100); place.addSignal(-111)
        XCTAssertEqual(place.signal, -106)
    }

    func testParagonTaskTwoDaysBeforeOnceACard() {
        let state = PackageState(usedBytes: 0, leftBytes: nil, share: nil, dayNumber: 26, days: 28, daysLeft: 2, lastDay: at(2027, 3, 5), budgetPerDay: nil)
        XCTAssertTrue(ParagonTask.due(state, startDay: "2027-02-06", told: nil, switchOn: true))
        XCTAssertFalse(ParagonTask.due(state, startDay: "2027-02-06", told: "2027-02-06", switchOn: true))
        XCTAssertFalse(ParagonTask.due(state, startDay: "2027-02-06", told: nil, switchOn: false))
        var early = state; early.daysLeft = 3
        XCTAssertFalse(ParagonTask.due(early, startDay: "2027-02-06", told: nil, switchOn: true))
        XCTAssertEqual(ParagonTask.text(lastDay: at(2027, 3, 5), operatorName: "Vodafone"), "Buy a new Vodafone SIM card (this one ends Fri 5 Mar)")
        let line = ParagonTask.WaitingLine(text: "Buy", createdAt: at(2027, 3, 3))
        let data = try! ParagonTask.data(line)
        XCTAssertEqual(data.last, 0x0A)
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try decoder.decode(ParagonTask.WaitingLine.self, from: data.dropLast()), line)
    }

    func testTolerantReadingOfOlderFiles() throws {
        let old = #"{"batteryTold":false,"dataTold":80,"lostTold":false,"seenMessages":["1"],"messagesSeeded":true}"#
        let memory = try JSONDecoder().decode(NoticeMemory.self, from: Data(old.utf8))
        XCTAssertEqual(memory.dataTold, 80); XCTAssertNil(memory.todayTold)
        let switches = try JSONDecoder().decode(NoticeSwitches.self, from: Data(#"{"battery":false}"#.utf8))
        XCTAssertFalse(switches.battery); XCTAssertTrue(switches.week)
        let counter = try JSONDecoder().decode(UsageCounter.self, from: Data(#"{"days":{"2027-03-01":5}}"#.utf8))
        XCTAssertEqual(counter.bytes(on: "2027-03-01"), 5); XCTAssertTrue(counter.hours.isEmpty)
    }

    func testSpeedFigure() {
        XCTAssertEqual(SpeedFigure.bitsPerSecond(bytes: 2_500_000, seconds: 10), 2_000_000)
    }
}
