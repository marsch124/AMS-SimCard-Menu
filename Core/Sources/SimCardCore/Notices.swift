import Foundation

/// Which notices are switched on.
public struct NoticeSwitches: Codable, Equatable {
    public var battery = true
    public var data = true
    public var internet = true
    public var message = true
    public var cardEnds = true
    /// 0.2: today over the daily budget.
    public var today = true
    /// 0.2: the week on Sunday evening.
    public var week = true
    public init() {}

    // Tolerant reading: switches saved by 0.1 lack the newer ones, which start on.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        battery = try c.decodeIfPresent(Bool.self, forKey: .battery) ?? true
        data = try c.decodeIfPresent(Bool.self, forKey: .data) ?? true
        internet = try c.decodeIfPresent(Bool.self, forKey: .internet) ?? true
        message = try c.decodeIfPresent(Bool.self, forKey: .message) ?? true
        cardEnds = try c.decodeIfPresent(Bool.self, forKey: .cardEnds) ?? true
        today = try c.decodeIfPresent(Bool.self, forKey: .today) ?? true
        week = try c.decodeIfPresent(Bool.self, forKey: .week) ?? true
    }
}

/// What the app has already told, so nothing is told twice.
public struct NoticeMemory: Codable, Equatable {
    public var batteryTold = false
    /// 0, 80 or 100: the highest data level told for this package.
    public var dataTold = 0
    public var downSince: Date?
    public var lostTold = false
    /// The fewest days left that were told for this package (3, then 0).
    public var cardTold: Int?
    /// Messages seen so far; the first look only fills this and tells nothing.
    public var seenMessages: [String] = []
    public var messagesSeeded = false
    /// 0.2: the day "too much today" was told, the week the summary was told, the package a PARAGON task was made for.
    public var todayTold: String?
    public var weekTold: String?
    public var paragonTold: String?
    public init() {}

    // Tolerant reading: what 0.1 saved stays, the newer parts start empty.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        batteryTold = try c.decodeIfPresent(Bool.self, forKey: .batteryTold) ?? false
        dataTold = try c.decodeIfPresent(Int.self, forKey: .dataTold) ?? 0
        downSince = try c.decodeIfPresent(Date.self, forKey: .downSince)
        lostTold = try c.decodeIfPresent(Bool.self, forKey: .lostTold) ?? false
        cardTold = try c.decodeIfPresent(Int.self, forKey: .cardTold)
        seenMessages = try c.decodeIfPresent([String].self, forKey: .seenMessages) ?? []
        messagesSeeded = try c.decodeIfPresent(Bool.self, forKey: .messagesSeeded) ?? false
        todayTold = try c.decodeIfPresent(String.self, forKey: .todayTold)
        weekTold = try c.decodeIfPresent(String.self, forKey: .weekTold)
        paragonTold = try c.decodeIfPresent(String.self, forKey: .paragonTold)
    }
}

public enum Notice: Equatable {
    case batteryLow(percent: Int)
    case dataNearlyUsed(percent: Int)
    case dataUsedUp
    case internetLost
    case internetBack(downSeconds: Int)
    case newMessage(from: String, text: String)
    case cardEnds(daysLeft: Int)
    case tooMuchToday(used: Int64, budget: Int64)
    case week(total: Int64, busiestDay: String?, busiestBytes: Int64, daysLeft: Int?)
    case restartedStuck
}

public enum NoticeRules {
    public static let batteryLow = 20
    /// The battery notice is ready again once the battery is back at this level, or charging.
    public static let batteryFine = 25
    public static let nearlyUsed = 0.8
    public static let lostAfter = 60.0
    public static let cardWarnDays = 3

    /// - Parameter up: the mobile internet is up (false also when the modem does not answer).
    /// - Parameter turnedOffByYou: you switched the internet off yourself, so "lost" is not news.
    public static func check(reading: ModemReading?, up: Bool, turnedOffByYou: Bool, package: PackageState?,
                             messages: [TextMessage]?, now: Date, switches: NoticeSwitches,
                             memory: inout NoticeMemory) -> [Notice] {
        var out: [Notice] = []

        if let reading, let percent = reading.batteryShown {
            if reading.charging || percent >= batteryFine { memory.batteryTold = false }
            else if percent <= batteryLow, !memory.batteryTold {
                memory.batteryTold = true
                if switches.battery { out.append(.batteryLow(percent: percent)) }
            }
        }

        if let share = package?.share {
            if share < nearlyUsed { memory.dataTold = 0 }
            else if share >= 1, memory.dataTold < 100 {
                memory.dataTold = 100
                if switches.data { out.append(.dataUsedUp) }
            } else if share >= nearlyUsed, memory.dataTold < 80 {
                memory.dataTold = 80
                if switches.data { out.append(.dataNearlyUsed(percent: Int((share * 100).rounded(.down)))) }
            }
        }

        if up || turnedOffByYou {
            if up, memory.lostTold, let since = memory.downSince, switches.internet {
                out.append(.internetBack(downSeconds: Int(now.timeIntervalSince(since))))
            }
            memory.downSince = nil
            memory.lostTold = false
        } else {
            if memory.downSince == nil { memory.downSince = now }
            if let since = memory.downSince, now.timeIntervalSince(since) >= lostAfter, !memory.lostTold {
                memory.lostTold = true
                if switches.internet { out.append(.internetLost) }
            }
        }

        if let messages {
            let incoming = messages.filter(\.incoming)
            if memory.messagesSeeded {
                let fresh = incoming.filter { $0.unread && !memory.seenMessages.contains($0.id) }
                if switches.message { out.append(contentsOf: fresh.prefix(3).map { .newMessage(from: $0.number, text: $0.text) }) }
            }
            memory.seenMessages = incoming.map(\.id)
            memory.messagesSeeded = true
        }

        if let package, package.daysLeft >= 0 {
            let step = package.daysLeft == 0 ? 0 : (package.daysLeft <= cardWarnDays ? cardWarnDays : nil)
            if let step, memory.cardTold.map({ step < $0 }) ?? true {
                memory.cardTold = step
                if switches.cardEnds { out.append(.cardEnds(daysLeft: package.daysLeft)) }
            }
        }
        return out
    }

    /// 0.2: today against the budget (once a day) and the week (Sunday evening, once a week).
    public static func checkDay(package: PackageState?, counter: UsageCounter, now: Date, switches: NoticeSwitches,
                                memory: inout NoticeMemory, calendar: Calendar = .current) -> [Notice] {
        var out: [Notice] = []
        let today = DayKey.of(now, calendar)
        if let package, memory.todayTold != today {
            let used = counter.bytes(on: today)
            if TodayRule.over(package, usedToday: used), let budget = TodayRule.budget(package, usedToday: used) {
                memory.todayTold = today
                if switches.today { out.append(.tooMuchToday(used: used, budget: budget)) }
            }
        }
        if WeekRule.due(now: now, toldWeek: memory.weekTold, calendar: calendar) {
            memory.weekTold = WeekRule.key(now, calendar)
            let week = WeekRule.summary(counter, now: now, calendar: calendar)
            if switches.week, week.total > 0 {
                out.append(.week(total: week.total, busiestDay: week.busiest?.day, busiestBytes: week.busiest?.bytes ?? 0,
                                  daysLeft: package.flatMap { $0.over ? nil : $0.daysLeft }))
            }
        }
        return out
    }

    /// The words of a notice: a short title and one line.
    public static func words(_ notice: Notice) -> (title: String, body: String) {
        switch notice {
        case .batteryLow(let percent):
            return ("Modem battery low", "The modem's battery is at \(percent) % and it is not charging.")
        case .dataNearlyUsed(let percent):
            return ("Data nearly used", "\(percent) % of your package is used.")
        case .dataUsedUp:
            return ("Data used up", "By the app's count, your package is used up.")
        case .internetLost:
            return ("Mobile internet lost", "The modem has had no internet for a minute.")
        case .internetBack(let seconds):
            return ("Mobile internet is back", "It was away for \(Words.span(seconds)).")
        case .newMessage(let from, let text):
            return ("Text message from \(from)", text)
        case .cardEnds(let daysLeft):
            if daysLeft == 0 { return ("Last day of this SIM card", "The package ends today. Time for the new card.") }
            return ("New SIM card soon", "The package ends in \(daysLeft) \(daysLeft == 1 ? "day" : "days").")
        case .tooMuchToday(let used, let budget):
            return ("Much data today", "\(Words.data(used)) used today. \(Words.data(budget)) a day would last to the end of the card.")
        case .week(let total, let day, let bytes, let daysLeft):
            var line = "\(Words.data(total)) in the last 7 days."
            if let day, let date = DayKey.date(day) {
                let formatter = DateFormatter()
                formatter.locale = Locale(identifier: "en_GB")
                formatter.dateFormat = "EEEE"
                line += " Busiest: \(formatter.string(from: date)), \(Words.data(bytes))."
            }
            if let daysLeft { line += daysLeft == 0 ? " The card ends today." : " The card has \(daysLeft) \(daysLeft == 1 ? "day" : "days") left." }
            return ("Your week of data", line)
        case .restartedStuck:
            return ("Modem restarted", "It said it was connected, but nothing came back for 3 minutes. The app restarted it.")
        }
    }
}

/// What the mark in the menu bar says.
public enum MarkState: Equatable {
    /// Blue: the mobile internet is up and nothing needs you.
    case fine
    /// Amber: something needs you; the reasons, most pressing first.
    case needsYou([String])
    /// Grey: no mobile internet, or the modem does not answer.
    case off(String)
}

public enum Attention {
    public static func state(reachable: Bool, passwordSet: Bool, wrongPassword: Bool, reading: ModemReading?,
                             package: PackageState?, usedToday: Int64? = nil) -> MarkState {
        guard reachable, let reading else { return .off("The modem does not answer") }
        var reasons: [String] = []
        if !passwordSet { reasons.append("Type the modem's password in Settings") }
        else if wrongPassword { reasons.append("The modem did not accept the password") }
        if !reading.simReady { reasons.append("The SIM card is not ready") }
        if let percent = reading.batteryShown, percent <= NoticeRules.batteryLow, !reading.charging {
            reasons.append("Modem battery at \(percent) %")
        }
        if let package {
            if package.over { reasons.append("The package is over: time for a new card") }
            else if package.usedUp { reasons.append("The package is used up") }
            else if let share = package.share, share >= NoticeRules.nearlyUsed {
                reasons.append("\(Int((share * 100).rounded(.down))) % of the package is used")
            }
            if !package.over, !package.usedUp, let usedToday, TodayRule.over(package, usedToday: usedToday),
               let budget = TodayRule.budget(package, usedToday: usedToday) {
                reasons.append("\(Words.data(usedToday)) used today; \(Words.data(budget)) a day would last")
            }
            if !package.over, package.daysLeft <= NoticeRules.cardWarnDays {
                reasons.append(package.daysLeft == 0 ? "Last day of this SIM card" : "The package ends in \(package.daysLeft) \(package.daysLeft == 1 ? "day" : "days")")
            }
        }
        if !reasons.isEmpty { return .needsYou(reasons) }
        return reading.connected ? .fine : .off("Mobile internet is off")
    }
}
