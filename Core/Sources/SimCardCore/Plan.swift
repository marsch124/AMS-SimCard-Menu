import Foundation

/// A calendar day as a word, "2026-11-27", in the Mac's own time zone.
public enum DayKey {
    public static func of(_ date: Date, _ calendar: Calendar = .current) -> String {
        let p = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", p.year ?? 0, p.month ?? 0, p.day ?? 0)
    }

    public static func date(_ key: String, _ calendar: Calendar = .current) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }
}

/// The prepaid package on the SIM card: so many GB, valid for so many days from the day the card went in.
public struct DataPackage: Codable, Equatable {
    /// 0 = no amount set: the app only counts.
    public var sizeGB: Double
    public var days: Int
    /// The first day of the package.
    public var startDay: String
    /// What the counter already held for that first day when the package began; it belongs to the old card.
    public var countedBefore: Int64
    /// Added to the count by hand ("Already used"), for a card that was in use before the app counted.
    public var extraBytes: Int64

    public init(sizeGB: Double = 0, days: Int = 28, startDay: String, countedBefore: Int64 = 0, extraBytes: Int64 = 0) {
        self.sizeGB = sizeGB; self.days = days; self.startDay = startDay
        self.countedBefore = countedBefore; self.extraBytes = extraBytes
    }

    /// One GB as operators and this modem count it.
    public static let bytesPerGB: Double = 1_073_741_824
    public var sizeBytes: Int64 { Int64(sizeGB * Self.bytesPerGB) }
}

/// Where the package stands today.
public struct PackageState: Equatable {
    public var usedBytes: Int64
    /// nil when no amount is set.
    public var leftBytes: Int64?
    /// Used share, 0 to 1 and above; nil when no amount is set.
    public var share: Double?
    /// 1 on the first day.
    public var dayNumber: Int
    public var days: Int
    /// Whole days after today; 0 on the last day, below 0 when the package is over.
    public var daysLeft: Int
    /// The last day the package is valid.
    public var lastDay: Date?
    /// What can be used each day, today included, so the rest lasts to the last day. nil without an amount or when over.
    public var budgetPerDay: Int64?

    public var over: Bool { daysLeft < 0 }
    public var usedUp: Bool { (share ?? 0) >= 1 }
}

public enum PackageRules {
    public static func state(_ package: DataPackage, counter: UsageCounter, now: Date, calendar: Calendar = .current) -> PackageState {
        let counted = counter.total(from: package.startDay)
        let used = max(0, counted - package.countedBefore) + package.extraBytes
        let today = calendar.startOfDay(for: now)
        let start = DayKey.date(package.startDay, calendar) ?? today
        let passed = calendar.dateComponents([.day], from: start, to: today).day ?? 0
        let dayNumber = max(1, passed + 1)
        let daysLeft = package.days - dayNumber
        let lastDay = calendar.date(byAdding: .day, value: max(package.days - 1, 0), to: start)
        var left: Int64?, share: Double?, budget: Int64?
        if package.sizeGB > 0 {
            left = max(0, package.sizeBytes - used)
            share = Double(used) / Double(package.sizeBytes)
            if daysLeft >= 0 { budget = (left ?? 0) / Int64(daysLeft + 1) }
        }
        return PackageState(usedBytes: used, leftBytes: left, share: share, dayNumber: dayNumber, days: package.days,
                            daysLeft: daysLeft, lastDay: lastDay, budgetPerDay: budget)
    }
}

/// Counts the data used, day by day, from the modem's own running count.
/// The modem keeps counting while the Mac sleeps; the next reading brings the difference, booked on that day.
public struct UsageCounter: Codable, Equatable {
    /// The modem's count at the last reading.
    public var lastSeen: Int64?
    /// Which of the modem's counts is followed: "month" (survives a modem restart) or "session".
    public var source: String?
    /// Bytes counted on each day.
    public var days: [String: Int64]

    public init(lastSeen: Int64? = nil, source: String? = nil, days: [String: Int64] = [:]) {
        self.lastSeen = lastSeen; self.source = source; self.days = days
    }

    /// One step larger than this is taken for a glitch and not counted (200 GB).
    public static let glitch: Int64 = 200 * 1_073_741_824

    /// Takes a reading of the modem's count. Returns the bytes newly counted.
    @discardableResult
    public mutating func take(count: Int64, source newSource: String, at date: Date, calendar: Calendar = .current) -> Int64 {
        defer { lastSeen = count; source = newSource }
        // The first reading, or the other count from now on: counting starts here.
        guard let last = lastSeen, source == newSource else { return 0 }
        // A smaller count: the modem started again from zero, so all of it is new.
        let step = count >= last ? count - last : count
        guard step > 0, step < Self.glitch else { return 0 }
        days[DayKey.of(date, calendar), default: 0] += step
        return step
    }

    /// Everything counted on `day` and after.
    public func total(from day: String) -> Int64 {
        days.reduce(Int64(0)) { $1.key >= day ? $0 + $1.value : $0 }
    }

    public func bytes(on day: String) -> Int64 { days[day] ?? 0 }
}

/// When the app reconnects the mobile internet by itself.
public enum Reconnect {
    /// How long the internet must have been down.
    public static let after = 60.0
    /// The pause between two tries.
    public static let pause = 300.0

    public static func shouldTry(switchOn: Bool, turnedOffByYou: Bool, reachable: Bool, loggedIn: Bool, simReady: Bool,
                                 connected: Bool, changing: Bool, downFor: Double, sinceLastTry: Double?) -> Bool {
        guard switchOn, !turnedOffByYou, reachable, loggedIn, simReady, !connected, !changing else { return false }
        guard downFor >= after else { return false }
        if let sinceLastTry, sinceLastTry < pause { return false }
        return true
    }
}
