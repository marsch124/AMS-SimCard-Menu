import AppKit
import Combine
import Foundation
import SimCardCore
import UserNotifications

/// Where the app keeps its own things on this Mac.
enum Places {
    /// For checks: another folder (and another settings name), so a check never touches the real count.
    static var checkFolder: URL?
    static var folder: URL {
        checkFolder ?? FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/AMS SimCard Menu")
    }
    static var stateFile: URL { folder.appendingPathComponent("state.json") }
    static var historyFile: URL { folder.appendingPathComponent("history.json") }
}

/// The pages of the SimCard window.
enum Section: String, CaseIterable, Identifiable {
    case graphs = "Graphs", map = "Map", messages = "Messages", code = "Balance code", newCard = "New card", devices = "Devices",
         spot = "Best spot"
    var id: String { rawValue }
}

/// Everything the app keeps between starts, in one file.
struct Kept: Codable {
    var package: DataPackage
    var counter = UsageCounter()
    var places: [Place] = []
    var memory = NoticeMemory()
    var turnedOffByYou = false
    var pastCards: [PastCard] = []
    var deviceCounter = DeviceCounter()
    /// What the operator's texts changed last, in words, with when.
    var textNotes: [String] = []
    /// 0.3: the modem and the SIM card seen last (short codes only), and the note about a swap.
    var seen = SwapRule.Seen()
    var swapNote: SwapNote?

    init(package: DataPackage) { self.package = package }

    // Tolerant reading: a file from an older version, with parts missing, still opens.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        package = (try? c.decode(DataPackage.self, forKey: .package)) ?? DataPackage(startDay: DayKey.of(Date()))
        counter = (try? c.decode(UsageCounter.self, forKey: .counter)) ?? UsageCounter()
        places = (try? c.decode([Place].self, forKey: .places)) ?? []
        memory = (try? c.decode(NoticeMemory.self, forKey: .memory)) ?? NoticeMemory()
        turnedOffByYou = (try? c.decode(Bool.self, forKey: .turnedOffByYou)) ?? false
        pastCards = (try? c.decode([PastCard].self, forKey: .pastCards)) ?? []
        deviceCounter = (try? c.decode(DeviceCounter.self, forKey: .deviceCounter)) ?? DeviceCounter()
        textNotes = (try? c.decode([String].self, forKey: .textNotes)) ?? []
        seen = (try? c.decode(SwapRule.Seen.self, forKey: .seen)) ?? SwapRule.Seen()
        swapNote = try? c.decode(SwapNote.self, forKey: .swapNote)
    }
}

/// 0.3: a new SIM card or a different modem was found (or said by hand); shown in the panel until "OK".
struct SwapNote: Codable, Equatable {
    enum Kind: String, Codable { case sim, modem }
    var kind: Kind
    var at: Date
    /// The size the new package started with (a new card only).
    var sizeGB: Double = 0
    var byHand = false

    var title: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        let time = formatter.string(from: at)
        switch kind {
        case .sim: return byHand ? "New SIM card at \(time)" : "New SIM card found at \(time)"
        case .modem: return byHand ? "New modem at \(time)" : "Different modem found at \(time)"
        }
    }

    var body: String {
        switch kind {
        case .sim:
            return sizeGB > 0 ? "A new package started today: \(Words.size(sizeGB)), as the last card."
                              : "A new package started today. Set its size with Change."
        case .modem: return "The count goes on; nothing is counted twice."
        }
    }
}

/// What the app is busy doing on the modem, in words for the panel.
enum Work: Equatable {
    case none, connecting, disconnecting, wifi, restarting, turningOff, loggingIn

    var words: String {
        switch self {
        case .none: return ""
        case .connecting: return "Connecting\u{2026}"
        case .disconnecting: return "Disconnecting\u{2026}"
        case .wifi: return "Switching Wi-Fi\u{2026}"
        case .restarting: return "Restarting the modem\u{2026}"
        case .turningOff: return "Turning the modem off\u{2026}"
        case .loggingIn: return "Logging in\u{2026}"
        }
    }
}

/// The app's one model: reads the modem, counts the data, keeps the history, tells the notices and does what the
/// buttons ask. Everything happens on the main thread; the talking to the modem waits in the background.
final class AppModel: ObservableObject {
    // What the modem says.
    @Published var reading: ModemReading?
    /// The modem answered the last reading.
    @Published var reachable = false
    @Published var readAt: Date?
    @Published var work: Work = .none
    /// One plain line when something the app tried did not work; nil when all is well.
    @Published var problem: String?

    // The password.
    @Published var passwordSet = false
    @Published var wrongPassword = false

    // The count and the package.
    @Published var package: DataPackage
    @Published var counter = UsageCounter()
    @Published var history = History()
    @Published var places: [Place] = []
    @Published var turnedOffByYou = false
    var memory = NoticeMemory()

    // Text messages, balance codes, devices.
    @Published var messages: [TextMessage] = []
    @Published var messagesReadAt: Date?
    @Published var messagesBusy = false
    @Published var devices: [ConnectedDevice] = []
    @Published var devicesReadAt: Date?
    @Published var codeAnswer: String?
    @Published var codeBusy = false
    @Published var codeNeedsReply = false
    @Published var codeProblem: String?

    // 0.2
    @Published var pastCards: [PastCard] = []
    @Published var deviceCounter = DeviceCounter()
    /// What the operator's texts changed, newest first, in words ("27 Nov 09:40 · …").
    @Published var textNotes: [String] = []
    /// English words of the operator's Spanish messages, by message id (filled by the Messages page).
    @Published var translations: [String: String] = [:]
    /// Best spot: the readings of the last minute, one a second, while the page is open.
    @Published var spotSamples: [Sample] = []
    @Published var speed: SpeedResult?
    @Published var speedBusy = false
    @Published var speedProblem: String?
    var hangPoints: [HangRule.Point] = []
    var lastHangRestart: Date?
    // 0.3
    var seen = SwapRule.Seen()
    @Published var swapNote: SwapNote?
    /// The New card page opens its "Change this package" form when this is set.
    @Published var askChange = false
    @Published var findBusy = false
    /// What "Find the modem" found, in words.
    @Published var findWords: String?

    // The modem's own settings, read when Settings opens.
    @Published var roamingAllowed: Bool?
    @Published var networkChoice: ModemAPI.NetworkType?
    /// The modem connects by itself after it starts (its own setting; the app keeps it as it is).
    var autoDial: Bool?

    // Your settings. A model with invented values (pictures) never writes them: `live` guards every one.
    @Published var modemAddress: String {
        didSet {
            guard live else { return }
            store.set(modemAddress, forKey: "modemAddress")
            if Self.checkHost == nil { client.host = modemAddress }
        }
    }
    @Published var switches: NoticeSwitches { didSet { if live { saveSwitches() } } }
    @Published var reconnectOn: Bool { didSet { if live { store.set(reconnectOn, forKey: "reconnectOn") } } }
    /// 0.2: restart the modem by itself when it hangs (off at first).
    @Published var restartWhenStuck: Bool { didSet { if live { store.set(restartWhenStuck, forKey: "restartWhenStuck") } } }
    /// 0.2: a task in PARAGON's Inbox two days before the card ends (on at first, his pick).
    @Published var paragonOn: Bool { didSet { if live { store.set(paragonOn, forKey: "paragonOn") } } }
    @Published var placesOn: Bool {
        didSet {
            guard live else { return }
            store.set(placesOn, forKey: "placesOn")
            placeKeeper?.set(on: placesOn)
        }
    }

    /// The panel or the window is open: the app reads more often.
    var panelOpen = false { didSet { if panelOpen != oldValue { retime(); if panelOpen { readNow() } } } }
    var windowOpen = false { didSet { if windowOpen != oldValue { retime() } } }
    /// The Best spot page is showing: the signal is read every second.
    var spotOpen = false { didSet { if spotOpen != oldValue { spotTimer(spotOpen) } } }
    private var spotTicker: Timer?

    /// Set by the app: open the SimCard window on a page, open Settings.
    var showWindow: (Section) -> Void = { _ in }
    var showSettings: () -> Void = {}

    let live: Bool
    let client: ModemClient
    private let store = UserDefaults.standard
    private var timer: Timer?
    private var reading_ = false
    private var lastMessagesLook: Date?
    private var lastReconnectTry: Date?
    private var lastSave = Date()
    private var workSince: Date?
    private var placeKeeper: PlaceKeeper?
    /// The place the Mac is at, as an index into `places`.
    private var hereIndex: Int?
    /// For pictures: the day the screens pretend it is.
    var now: () -> Date = { Date() }

    /// For checks: a pretend modem instead of the real one, for this run only.
    static var checkHost: String?

    static let fastEvery = 5.0
    static let slowEvery = 15.0
    static let messagesEvery = 60.0

    init(live: Bool = true) {
        self.live = live
        store.register(defaults: ["modemAddress": "192.168.188.1", "reconnectOn": true, "placesOn": false,
                                  "restartWhenStuck": false, "paragonOn": true])
        modemAddress = store.string(forKey: "modemAddress") ?? "192.168.188.1"
        reconnectOn = store.bool(forKey: "reconnectOn")
        placesOn = store.bool(forKey: "placesOn")
        restartWhenStuck = store.bool(forKey: "restartWhenStuck")
        paragonOn = store.bool(forKey: "paragonOn")
        switches = (store.data(forKey: "noticeSwitches")).flatMap { try? JSONDecoder().decode(NoticeSwitches.self, from: $0) } ?? NoticeSwitches()
        package = DataPackage(startDay: DayKey.of(Date()))
        client = ModemClient(host: Self.checkHost ?? store.string(forKey: "modemAddress") ?? "192.168.188.1")
        guard live else { return }
        load()
        passwordSet = Keychain.read() != nil
        placeKeeper = PlaceKeeper { [weak self] latitude, longitude in self?.arrived(latitude: latitude, longitude: longitude) }
        placeKeeper?.set(on: placesOn)
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(woke),
                                                          name: NSWorkspace.didWakeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(quitting),
                                               name: NSApplication.willTerminateNotification, object: nil)
        retime()
        readNow()
    }

    // MARK: Figures the screens show

    var packageState: PackageState { PackageRules.state(package, counter: counter, now: now()) }
    var sizeSet: Bool { package.sizeGB > 0 }
    /// The graph in the blue card: used so far, the size, the last day and when the data runs out at this pace.
    var forecast: UsageForecast { ForecastRule.make(package, counter: counter, now: now()) }
    var unread: Int { messages.filter { $0.incoming && $0.unread }.count }
    var mark: MarkState {
        Attention.state(reachable: reachable, passwordSet: passwordSet, wrongPassword: wrongPassword, reading: reading,
                        package: packageState, usedToday: counter.bytes(on: DayKey.of(now())))
    }
    var usedToday: Int64 { counter.bytes(on: DayKey.of(now())) }
    /// What could be used today when the day began; nil without a package size.
    var todayBudget: Int64? { TodayRule.budget(packageState, usedToday: usedToday) }
    /// Today's data of each device, most first.
    var deviceRanking: [(mac: String, name: String, bytes: Int64)] { deviceCounter.ranking(on: DayKey.of(now())) }
    /// The last 24 hours, one figure for each hour, oldest first.
    var hourFigures: [(hour: Date, bytes: Int64)] {
        let calendar = Calendar.current
        guard let top = calendar.dateInterval(of: .hour, for: now())?.start else { return [] }
        return (0..<24).reversed().compactMap { back in
            calendar.date(byAdding: .hour, value: -back, to: top).map { ($0, counter.bytes(inHour: UsageCounter.hourKey($0, calendar))) }
        }
    }
    var hoverWords: String { Words.hover(mark: mark, reading: reading, package: packageState, sizeSet: sizeSet) }
    /// The place the Mac is at now, when places are noted.
    var here: Place? { hereIndex.flatMap { places.indices.contains($0) ? places[$0] : nil } }
    /// The days of this package with what was counted on each, oldest first.
    var packageDays: [(day: String, bytes: Int64)] {
        let calendar = Calendar.current
        guard let start = DayKey.date(package.startDay, calendar) else { return [] }
        return (0..<max(package.days, 1)).compactMap { offset in
            calendar.date(byAdding: .day, value: offset, to: start).map { date in
                let key = DayKey.of(date, calendar)
                var bytes = counter.bytes(on: key)
                if offset == 0 { bytes = max(0, bytes - package.countedBefore) + package.extraBytes }
                return (key, bytes)
            }
        }
    }

    // MARK: Reading

    @objc private func woke() { DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.readNow() } }
    @objc private func quitting() { save(history: true) }

    private func retime() {
        guard live else { return }
        timer?.invalidate()
        let every = panelOpen || windowOpen ? Self.fastEvery : Self.slowEvery
        let fresh = Timer(timeInterval: every, repeats: true) { [weak self] _ in self?.readNow() }
        fresh.tolerance = 1
        RunLoop.main.add(fresh, forMode: .common)
        timer = fresh
    }

    func readNow() {
        guard live, !reading_ else { return }
        reading_ = true
        Task { @MainActor in
            await self.readOnce()
            self.reading_ = false
        }
    }

    @MainActor
    private func readOnce() async {
        var fields = await client.read(ReadingFields.status)
        // Not logged in (any more): log in with the kept password, once, and read again.
        if let got = fields, got["loginfo"] != "ok", passwordSet, !wrongPassword, let password = Keychain.read() {
            let result = await client.login(password: password)
            switch result {
            case .ok: fields = await client.read(ReadingFields.status)
            case .wrongPassword:
                // Never tried again by itself: five wrong tries lock the modem's login for five minutes.
                wrongPassword = true
                Diary.note("The modem did not accept the password; not trying again until it is changed")
            default: break
            }
        }
        take(fields)
    }

    @MainActor
    private func take(_ fields: [String: String]?) {
        let moment = Date()
        let wasReachable = reachable
        reachable = fields != nil
        if reachable != wasReachable { Diary.note(reachable ? "The modem answers" : "The modem does not answer") }
        if let fields {
            let fresh = ModemReading(fields: fields)
            // 0.3: a different modem or a new SIM card, before anything is counted from this reading.
            let found = SwapRule.check(&seen, modem: fresh.modemKey, sim: fresh.simKey)
            if found.newModem { newModem(at: moment, byHand: false) }
            if found.newSim { newSim(at: moment, byHand: false) }
            reading = fresh
            readAt = moment
            if let count = fresh.monthBytes ?? fresh.sessionBytes {
                let step = counter.take(count: count, source: fresh.monthBytes != nil ? "month" : "session", at: moment)
                if step > 0, placesOn, let hereIndex, places.indices.contains(hereIndex) {
                    PlaceRules.book(latitude: places[hereIndex].latitude, longitude: places[hereIndex].longitude,
                                    day: DayKey.of(moment), bytes: step, in: &places)
                }
            }
            history.add(Sample(fresh, at: moment))
            if placesOn, let rsrp = fresh.rsrp, let hereIndex, places.indices.contains(hereIndex) {
                places[hereIndex].addSignal(rsrp)
            }
            if let down = fresh.sessionDown, let up = fresh.sessionUp {
                hangPoints.append(HangRule.Point(t: moment, down: down, up: up, connected: fresh.connected))
                hangPoints.removeAll { moment.timeIntervalSince($0.t) > HangRule.window + 30 }
            }
            settleWork(fresh)
            if fresh.loggedIn, lastMessagesLook.map({ moment.timeIntervalSince($0) >= Self.messagesEvery }) ?? true {
                lastMessagesLook = moment
                loadMessages(quiet: true)
                loadDevices()
            }
        } else if work == .restarting || work == .turningOff {
            // Silence is what a restart looks like.
        }
        endStaleWork(moment)
        tell(at: moment)
        reconnectIfNeeded(at: moment)
        restartIfStuck(at: moment)
        paragonIfDue(at: moment)
        writeNowFile(at: moment)
        if moment.timeIntervalSince(lastSave) >= 300 { save(history: true) } else { save(history: false) }
    }

    /// A button's work is over once the modem shows what was asked for.
    private func settleWork(_ fresh: ModemReading) {
        switch work {
        case .connecting where fresh.connected, .disconnecting where !fresh.connected && !fresh.changing:
            work = .none
        case .restarting where (workSince.map { Date().timeIntervalSince($0) > 20 } ?? true):
            work = .none
            Diary.note("The modem is back after the restart")
        default: break
        }
    }

    private func endStaleWork(_ moment: Date) {
        guard work != .none, let since = workSince else { return }
        let limit: Double = work == .restarting ? 180 : (work == .turningOff ? 30 : 45)
        if moment.timeIntervalSince(since) > limit {
            if work == .restarting { problem = "The modem has not come back after the restart." }
            work = .none
        }
    }

    private func begin(_ what: Work) { work = what; workSince = Date(); problem = nil }

    // MARK: Notices and reconnecting

    private func tell(at moment: Date) {
        let quietWork = work == .restarting || work == .turningOff
        let up = reachable && (reading?.connected ?? false)
        let notices = NoticeRules.check(reading: reading, up: up || quietWork, turnedOffByYou: turnedOffByYou,
                                        package: packageState, messages: nil, now: moment, switches: switches, memory: &memory)
        notices.forEach(post)
        NoticeRules.checkDay(package: packageState, counter: counter, now: moment, switches: switches, memory: &memory).forEach(post)
    }

    // MARK: 0.2 — a modem that hangs, PARAGON, Deck Mate

    private func restartIfStuck(at moment: Date) {
        guard work == .none, reading?.loggedIn == true else { return }
        let stuck = HangRule.stuck(hangPoints, now: moment)
        guard HangRule.shouldRestart(switchOn: restartWhenStuck, stuck: stuck,
                                     sinceLastRestart: lastHangRestart.map { moment.timeIntervalSince($0) }) else { return }
        lastHangRestart = moment
        hangPoints = []
        Diary.note("The modem looked stuck for 3 minutes (things went out, nothing came back); restarting it")
        post(.restartedStuck)
        restart()
    }

    /// PARAGON's own waiting list; for checks another file (`--paragon-outbox <path>`).
    static var paragonOutbox: URL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Library/Group Containers/group.com.schabbauer.amspara/capture-outbox.jsonl")

    private func paragonIfDue(at moment: Date) {
        let state = packageState
        guard ParagonTask.due(state, startDay: package.startDay, told: memory.paragonTold, switchOn: paragonOn) else { return }
        let url = Self.paragonOutbox
        let folder = url.deletingLastPathComponent()
        // Only when PARAGON is on this Mac: its shared folder is there. Nothing is made for it.
        guard FileManager.default.fileExists(atPath: folder.path) else { return }
        memory.paragonTold = package.startDay
        let text = ParagonTask.text(lastDay: state.lastDay, operatorName: reading?.provider ?? "")
        guard let line = try? ParagonTask.data(ParagonTask.WaitingLine(text: text, createdAt: moment)) else { return }
        // Only added at the end; never read, changed or emptied.
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(line)
            try? handle.close()
        } else {
            try? line.write(to: url, options: .atomic)
        }
        Diary.note("A task for PARAGON's Inbox: \(text)")
        save(history: false)
    }

    private var lastNow: Data?

    /// `now.json` for AMS Deck Mate's key.
    private func writeNowFile(at moment: Date) {
        let state = packageState
        let tone: String
        switch mark {
        case .fine: tone = "fine"
        case .needsYou: tone = "needsYou"
        case .off: tone = "off"
        }
        let file = NowFile(time: moment, version: AppInfo.version, tone: tone, charging: reachable && reading?.charging == true,
                           dataLeft: state.leftBytes, dataWords: Words.data(state.leftBytes ?? state.usedBytes),
                           daysLeft: state.over ? nil : state.daysLeft, signalBars: reachable ? reading?.signalBars : nil)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(file) else { return }
        try? FileManager.default.createDirectory(at: Places.folder, withIntermediateDirectories: true)
        try? data.write(to: Places.folder.appendingPathComponent("now.json"), options: .atomic)
    }

    // MARK: 0.2 — best spot and the speed test

    private func spotTimer(_ on: Bool) {
        spotTicker?.invalidate()
        spotTicker = nil
        guard on, live else { return }
        let ticker = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.readSpot() }
        RunLoop.main.add(ticker, forMode: .common)
        spotTicker = ticker
    }

    private var spotReading = false

    private func readSpot() {
        guard !spotReading else { return }
        spotReading = true
        Task { @MainActor in
            if let fields = await self.client.read(["signalbar", "lte_rsrp", "rscp", "detail_cell_sinr", "network_type", "ppp_status", "loginfo"]) {
                let fresh = ModemReading(fields: fields)
                self.spotSamples.append(Sample(t: Date(), bars: fresh.signalBars, rsrp: fresh.rsrp, connected: fresh.connected))
                self.spotSamples.removeAll { Date().timeIntervalSince($0.t) > 60 }
            }
            self.spotReading = false
        }
    }

    func runSpeedTest() {
        guard live, !speedBusy else { return }
        speedBusy = true
        speedProblem = nil
        Diary.note("Speed test started")
        Task { @MainActor in
            let result = await SpeedTest.run()
            self.speedBusy = false
            if let result { self.speed = result } else { self.speedProblem = "The speed test did not get through. Is the internet on?" }
            Diary.note("Speed test: " + (result.map { "down \(Words.speed($0.down / 8)), up \(Words.speed($0.up / 8)), \(Words.data($0.bytes))" } ?? "no answer"))
        }
    }

    private func post(_ notice: Notice) {
        let words = NoticeRules.words(notice)
        Diary.note("Told: \(words.title)")
        let content = UNMutableNotificationContent()
        content.title = words.title
        content.body = words.body
        UNUserNotificationCenter.current().add(UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil))
    }

    private func reconnectIfNeeded(at moment: Date) {
        guard let reading, work == .none else { return }
        let downFor = memory.downSince.map { moment.timeIntervalSince($0) } ?? 0
        guard Reconnect.shouldTry(switchOn: reconnectOn, turnedOffByYou: turnedOffByYou, reachable: reachable,
                                  loggedIn: reading.loggedIn, simReady: reading.simReady, connected: reading.connected,
                                  changing: reading.changing, downFor: downFor,
                                  sinceLastTry: lastReconnectTry.map { moment.timeIntervalSince($0) }) else { return }
        lastReconnectTry = moment
        Diary.note("No internet for \(Int(downFor)) s; asking the modem to connect")
        begin(.connecting)
        Task { @MainActor in _ = await self.client.send(ModemAPI.connect()) }
    }

    // MARK: The password

    /// Keeps the password in the Mac's keychain and tries it once.
    func setPassword(_ password: String) {
        guard !password.isEmpty else { return }
        Keychain.save(password)
        passwordSet = true
        wrongPassword = false
        begin(.loggingIn)
        Task { @MainActor in
            let result = await self.client.login(password: password)
            self.work = .none
            switch result {
            case .ok: self.problem = nil; Diary.note("Logged in to the modem")
            case .wrongPassword: self.wrongPassword = true; self.problem = "The modem did not accept this password."
            case .otherUser: self.problem = "Somebody else is logged in to the modem. Try again in a minute."
            default: self.problem = "Logging in did not work. The modem may have locked its login for five minutes."
            }
            self.readNow()
        }
    }

    func forgetPassword() {
        Keychain.delete()
        passwordSet = false
        wrongPassword = false
    }

    // MARK: The four buttons

    /// Sends one order to the modem; says so when it did not take it.
    @MainActor
    private func order(_ command: ModemAPI.Command, _ what: String) async -> Bool {
        guard reading?.loggedIn == true else {
            problem = passwordSet ? "Not logged in to the modem." : "Type the modem's password in Settings first."
            work = .none
            return false
        }
        let done = await client.send(command)
        Diary.note("\(what): \(done ? "the modem took it" : "the modem refused or did not answer")")
        if !done { problem = "\(what) did not work. The modem refused or did not answer."; work = .none }
        return done
    }

    func setInternet(on: Bool) {
        begin(on ? .connecting : .disconnecting)
        turnedOffByYou = !on
        Task { @MainActor in
            _ = await self.order(on ? ModemAPI.connect() : ModemAPI.disconnect(), on ? "Internet on" : "Internet off")
            self.readNow()
        }
    }

    func setWifi(on: Bool) {
        begin(.wifi)
        Task { @MainActor in
            if await self.order(ModemAPI.wifi(on: on), on ? "Wi-Fi on" : "Wi-Fi off") {
                try? await Task.sleep(nanoseconds: 4_000_000_000)
            }
            self.work = .none
            self.readNow()
        }
    }

    func restart() {
        begin(.restarting)
        Task { @MainActor in _ = await self.order(ModemAPI.restart(), "Restart") }
    }

    func turnOff() {
        begin(.turningOff)
        turnedOffByYou = true
        Task { @MainActor in _ = await self.order(ModemAPI.turnOff(), "Turn off") }
    }

    // MARK: The modem's own settings

    func loadModemSettings() {
        guard live else { return }
        Task { @MainActor in
            let got = await self.client.modemSettings()
            self.roamingAllowed = got.roaming
            self.networkChoice = got.network
            self.autoDial = got.autoDial
        }
    }

    func setRoaming(on: Bool) {
        roamingAllowed = on
        Task { @MainActor in
            if await !self.order(ModemAPI.roaming(on: on, keepingAutoDial: self.autoDial ?? true), on ? "Roaming on" : "Roaming off") { self.loadModemSettings() }
        }
    }

    /// The modem only takes a new network choice while the internet is off, so the app switches it off,
    /// sets the choice and switches it on again.
    func setNetwork(_ choice: ModemAPI.NetworkType) {
        guard work == .none else { return }
        networkChoice = choice
        let wasUp = reading?.connected == true
        begin(.connecting)
        Task { @MainActor in
            if wasUp {
                _ = await self.client.send(ModemAPI.disconnect())
                for _ in 0..<12 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if let got = await self.client.read(["ppp_status"]), got["ppp_status"] == "ppp_disconnected" { break }
                }
            }
            let taken = await self.order(ModemAPI.networkType(choice), "Network choice")
            if wasUp { _ = await self.client.send(ModemAPI.connect()); self.begin(.connecting) } else { self.work = .none }
            if !taken { self.loadModemSettings() }
            self.readNow()
        }
    }

    /// In words, whether the Mac lets the app use Location.
    var placeStateWords: String { placeKeeper?.stateWords ?? "" }

    // MARK: Text messages

    func loadMessages(quiet: Bool = false) {
        guard live, reading?.loggedIn == true, !messagesBusy else { return }
        if !quiet { messagesBusy = true }
        Task { @MainActor in
            if let list = await self.client.messages() {
                self.messages = list
                self.messagesReadAt = Date()
                let notices = NoticeRules.check(reading: nil, up: true, turnedOffByYou: true, package: nil, messages: list,
                                                now: Date(), switches: self.switches, memory: &self.memory)
                notices.forEach(self.post)
                self.takeOperatorTexts(list)
            }
            self.messagesBusy = false
        }
    }

    /// What the operator's texts say about the package goes into it (0.2, his pick 1).
    private func takeOperatorTexts(_ list: [TextMessage]) {
        let result = PackageFromTexts.apply(list, to: package, counter: counter)
        guard result.package != package else { return }
        if let ended = result.ended, ended.startDay != result.package.startDay {
            pastCards.removeAll { $0.startDay == ended.startDay }
            pastCards.insert(ended, at: 0)
            memory.dataTold = 0
            memory.cardTold = nil
        }
        package = result.package
        let formatter = DateFormatter()
        formatter.dateFormat = "d MMM HH:mm"
        for line in result.said {
            Diary.note(line)
            textNotes.insert("\(formatter.string(from: Date())) \u{00B7} \(line)", at: 0)
        }
        textNotes = Array(textNotes.prefix(8))
        save(history: false)
    }

    /// Returns through `done` whether the modem took the message.
    func sendMessage(to number: String, text: String, done: @escaping (Bool) -> Void) {
        Task { @MainActor in
            let sent = await self.order(ModemAPI.smsSend(to: number, text: text, at: Date()), "Send text message")
            if sent { try? await Task.sleep(nanoseconds: 2_000_000_000); self.loadMessages() }
            done(sent)
        }
    }

    func deleteMessages(_ ids: [String]) {
        messages.removeAll { ids.contains($0.id) }
        Task { @MainActor in
            _ = await self.order(ModemAPI.smsDelete(ids: ids), "Delete text message")
            self.loadMessages(quiet: true)
        }
    }

    func markRead(_ ids: [String]) {
        guard !ids.isEmpty else { return }
        for index in messages.indices where ids.contains(messages[index].id) { messages[index].unread = false }
        Task { @MainActor in _ = await self.client.send(ModemAPI.smsMarkRead(ids: ids)) }
    }

    // MARK: Balance codes

    func sendCode(_ code: String) {
        guard live, !codeBusy else { return }
        codeBusy = true; codeAnswer = nil; codeProblem = nil; codeNeedsReply = false
        Diary.note("Balance code sent")
        Task { @MainActor in
            let got = await self.client.code(code, reply: false)
            self.codeBusy = false
            self.codeAnswer = got.answer
            self.codeNeedsReply = got.needsReply
            self.codeProblem = got.answer == nil ? "The operator did not answer this code." : nil
        }
    }

    func replyCode(_ text: String) {
        guard !codeBusy else { return }
        codeBusy = true; codeProblem = nil
        Task { @MainActor in
            let got = await self.client.code(text, reply: true)
            self.codeBusy = false
            self.codeAnswer = got.answer ?? self.codeAnswer
            self.codeNeedsReply = got.needsReply
            self.codeProblem = got.answer == nil ? "The operator did not answer." : nil
        }
    }

    func endCode() {
        codeNeedsReply = false
        Task { @MainActor in _ = await self.client.send(ModemAPI.ussdCancel()) }
    }

    // MARK: Devices

    func loadDevices() {
        guard live else { return }
        Task { @MainActor in
            if let rows = await self.client.deviceRows() {
                let live = DeviceRows.live(rows)
                self.deviceCounter.take(live, at: Date())
                self.devices = live.map { ConnectedDevice(name: $0.name, mac: $0.mac, ip: $0.ip) }
                self.devicesReadAt = Date()
            }
        }
    }

    // MARK: The package

    /// A new card went in (or the package is typed in for the first time): counting starts again from this day.
    func startPackage(sizeGB: Double, days: Int, startDay: String, alreadyUsedGB: Double, cost: Double? = nil) {
        let today = DayKey.of(Date())
        fileOldCard(before: startDay)
        package = DataPackage(sizeGB: max(sizeGB, 0), days: min(max(days, 1), 366), startDay: startDay,
                              countedBefore: startDay == today ? counter.bytes(on: today) : 0,
                              extraBytes: Int64(max(alreadyUsedGB, 0) * DataPackage.bytesPerGB),
                              cost: cost.flatMap { $0 > 0 ? $0 : nil }, textDate: package.textDate)
        memory.dataTold = 0
        memory.cardTold = nil
        Diary.note("A package started: \(Words.size(sizeGB)), \(days) days, from \(startDay)")
        save(history: false)
    }

    /// The current card goes into the past cards when a package with another first day begins.
    private func fileOldCard(before startDay: String) {
        if startDay != package.startDay {
            let old = packageState
            let calendar = Calendar.current
            let dayBefore = DayKey.date(startDay).flatMap { calendar.date(byAdding: .day, value: -1, to: $0) }.map { DayKey.of($0) } ?? package.startDay
            let oldLast = old.lastDay.map { DayKey.of($0) } ?? package.startDay
            if old.usedBytes > 0 || package.sizeGB > 0 {
                pastCards.removeAll { $0.startDay == package.startDay }
                pastCards.insert(PastCard(startDay: package.startDay, lastDay: max(package.startDay, min(oldLast, dayBefore)), sizeGB: package.sizeGB,
                                          usedBytes: old.usedBytes, cost: package.cost, plan: package.plan), at: 0)
            }
        }
    }

    // MARK: 0.3 — a new SIM card, a different modem

    /// A new SIM card in the same modem: the old card goes to the past cards and a new package starts today
    /// with the last card's size and days (his pick); today's data before the swap stays with the old card.
    func newSim(at moment: Date = Date(), byHand: Bool) {
        let today = DayKey.of(moment)
        // Already started today by a swap: nothing to do twice.
        if package.startDay == today, package.startedBySwap == true, !byHand { return }
        let old = package
        fileOldCard(before: today)
        package = SwapRule.newPackage(after: old, today: today, countedToday: counter.bytes(on: today))
        memory.dataTold = 0
        memory.cardTold = nil
        memory.todayTold = nil
        swapNote = SwapNote(kind: .sim, at: moment, sizeGB: old.sizeGB, byHand: byHand)
        note(byHand ? "New SIM card (said by hand): a new package of \(Words.size(old.sizeGB)) from today"
                    : "New SIM card found: a new package of \(Words.size(old.sizeGB)) from today, as the last card", at: moment)
        save(history: false)
    }

    /// A different modem with the same card: its own count is the new base, so nothing of its past is counted
    /// and nothing twice. The package stays.
    func newModem(at moment: Date = Date(), byHand: Bool) {
        counter.lastSeen = nil
        deviceCounter.lastSeen = [:]
        hangPoints = []
        // Its text messages are only remembered: no flood of "new message" notices.
        memory.seenMessages = []
        memory.messagesSeeded = false
        swapNote = SwapNote(kind: .modem, at: moment, byHand: byHand)
        note(byHand ? "New modem (said by hand): the count goes on from its own count"
                    : "Different modem found: the count goes on from its own count, nothing counted twice", at: moment)
        save(history: false)
    }

    func dismissSwapNote() {
        swapNote = nil
        save(history: false)
    }

    private func note(_ words: String, at moment: Date) {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "d MMM HH:mm"
        textNotes.insert("\(formatter.string(from: moment)) \u{00B7} \(words)", at: 0)
        textNotes = Array(textNotes.prefix(4))
        Diary.note(words)
    }

    /// Looks for the modem at the routers of this Mac's network connections; takes the first that answers like it.
    func findModem() {
        guard live, !findBusy else { return }
        findBusy = true
        findWords = nil
        Task { @MainActor in
            var places = ModemClient.routers()
            places.removeAll { $0 == self.modemAddress }
            places.insert(self.modemAddress, at: 0)
            var found: String?
            for host in places where await ModemClient(host: host, quick: true).answersLikeTheModem() {
                found = host
                break
            }
            self.findBusy = false
            if let found {
                if found == self.modemAddress {
                    self.findWords = "The modem answers at \(found)."
                } else {
                    self.modemAddress = found
                    self.findWords = "Found at \(found). The address is changed."
                    Diary.note("Find the modem: found at \(found)")
                }
                self.readNow()
            } else {
                self.findWords = "No modem found. Is it on, and on this Mac by cable or by its Wi-Fi?"
            }
        }
    }

    /// Only the amount, the days or the "already used" change; the count goes on.
    func editPackage(sizeGB: Double, days: Int, alreadyUsedGB: Double, cost: Double? = nil) {
        package.cost = cost.flatMap { $0 > 0 ? $0 : nil }
        package.sizeGB = max(sizeGB, 0)
        package.days = min(max(days, 1), 366)
        package.extraBytes = Int64(max(alreadyUsedGB, 0) * DataPackage.bytesPerGB)
        save(history: false)
    }

    /// Changes what a past card cost.
    func setCost(_ euros: Double?, forPastCard startDay: String) {
        guard let index = pastCards.firstIndex(where: { $0.startDay == startDay }) else { return }
        pastCards[index].cost = euros.flatMap { $0 > 0 ? $0 : nil }
        save(history: false)
    }

    // MARK: Places

    private func arrived(latitude: Double, longitude: Double) {
        guard placesOn, reachable else { return }
        let index = PlaceRules.book(latitude: latitude, longitude: longitude, day: DayKey.of(Date()), bytes: 0, in: &places)
        hereIndex = index
        if places[index].name.isEmpty {
            placeKeeper?.name(latitude: latitude, longitude: longitude) { [weak self] name in
                guard let self, self.places.indices.contains(index), self.places[index].name.isEmpty else { return }
                self.places[index].name = name
                self.save(history: false)
            }
        }
    }

    func renamePlace(_ id: UUID, to name: String) {
        guard let index = places.firstIndex(where: { $0.id == id }) else { return }
        places[index].name = name
        save(history: false)
    }

    func forgetPlace(_ id: UUID) {
        let hereID = here?.id
        places.removeAll { $0.id == id }
        hereIndex = hereID.flatMap { kept in places.firstIndex { $0.id == kept } }
        save(history: false)
    }

    // MARK: Keeping

    private func saveSwitches() {
        if let data = try? JSONEncoder().encode(switches) { store.set(data, forKey: "noticeSwitches") }
    }

    private func load() {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        if let data = try? Data(contentsOf: Places.stateFile), let kept = try? decoder.decode(Kept.self, from: data) {
            package = kept.package; counter = kept.counter; places = kept.places
            memory = kept.memory; turnedOffByYou = kept.turnedOffByYou
            pastCards = kept.pastCards; deviceCounter = kept.deviceCounter; textNotes = kept.textNotes
            seen = kept.seen; swapNote = kept.swapNote
        }
        if let data = try? Data(contentsOf: Places.historyFile), let kept = try? decoder.decode(History.self, from: data) {
            history = kept
        }
    }

    private var lastKept: Data?

    func save(history withHistory: Bool) {
        guard live else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        try? FileManager.default.createDirectory(at: Places.folder, withIntermediateDirectories: true)
        var kept = Kept(package: package)
        kept.counter = counter; kept.places = places; kept.memory = memory; kept.turnedOffByYou = turnedOffByYou
        kept.pastCards = pastCards; kept.deviceCounter = deviceCounter; kept.textNotes = textNotes
        kept.seen = seen; kept.swapNote = swapNote
        if let data = try? encoder.encode(kept), data != lastKept {
            lastKept = data
            try? data.write(to: Places.stateFile, options: .atomic)
        }
        if withHistory, let data = try? encoder.encode(history) {
            lastSave = Date()
            try? data.write(to: Places.historyFile, options: .atomic)
        }
    }

    /// For checks: what the app reads right now, in words.
    @MainActor
    static func readout(host: String?) async -> String {
        let client = ModemClient(host: host ?? UserDefaults.standard.string(forKey: "modemAddress") ?? "192.168.188.1")
        guard var fields = await client.read(ReadingFields.status) else { return "The modem at \(client.host) does not answer." }
        if fields["loginfo"] != "ok", let password = Keychain.read() {
            let result = await client.login(password: password)
            fields = await client.read(ReadingFields.status) ?? fields
            if result != .ok { return "Login: \(result)\n" + describe(ModemReading(fields: fields)) }
        }
        return describe(ModemReading(fields: fields))
    }

    static func describe(_ r: ModemReading) -> String {
        """
        logged in: \(r.loggedIn) · SIM ready: \(r.simReady) (\(r.simState))
        internet: \(r.connected ? "up" : "down")\(r.changing ? " (changing)" : "") · \(Words.network(r.networkType)) · \(Words.bars(r.signalBars)) · operator "\(r.provider)" · roaming \(r.roaming)
        battery: \(r.batteryPercent.map { "\($0) %" } ?? "no percentage") · level \(r.batteryLevel.map(String.init) ?? "–") · charging \(r.charging)
        counts: this connection \(r.sessionBytes.map(Words.data) ?? "–") · the modem's running count \(r.monthBytes.map(Words.data) ?? "–")
        speed: down \(Words.speed(r.downSpeed)) · up \(Words.speed(r.upSpeed))
        devices: \(r.devices.map(String.init) ?? "–") · Wi-Fi: \(r.wifiOn.map { $0 ? "on" : "off" } ?? "–")
        signal: \(r.rsrp.map { "\($0) dBm" } ?? "–") \(Words.signalWord(rsrp: r.rsrp)) · quality \(r.rsrq.map { "\($0)" } ?? "–") · noise margin \(r.sinr.map { "\($0)" } ?? "–")
        modem number given: \(r.modemKey != nil) · SIM card number given: \(r.simKey != nil) (only these yes/no are shown)
        """
    }
}
