import Foundation

/// The small graph in the blue card (0.3, his ask 27 Nov 2026): the package's size as a line, the data used so
/// far as a line, the package's last day, and the day the data runs out at the pace so far.
public struct UsageForecast: Equatable {
    public struct Point: Equatable {
        /// Days since the start of the package's first day (0 … days), fractional.
        public var day: Double
        public var bytes: Int64
        public init(day: Double, bytes: Int64) { self.day = day; self.bytes = bytes }
    }

    /// The used line, oldest first: where the app started counting in this package, the end of every day since,
    /// and now. It begins where the app began counting, never earlier: days before that are not known.
    public var used: [Point]
    /// The package's length in days (the graph's width).
    public var days: Int
    /// nil when no package size is set (no size line, no run-out day).
    public var sizeBytes: Int64?
    /// Data a day at the pace so far; nil while the app has counted nothing in this package or the package is over.
    public var pacePerDay: Int64?
    /// Where the pace line ends: at the size (the day it runs out) or at the end of the last day.
    public var paceEnd: Point?
    /// The day the data runs out at the pace so far, when that is before the end of the last day.
    public var runsOut: Date?
    /// Used at the end of the last day at the pace so far (may be above the size).
    public var atEnd: Int64?
    public var lastDay: Date?

    /// The highest figure the graph must show.
    public var top: Int64 {
        max(sizeBytes ?? 0, atEnd ?? 0, used.last?.bytes ?? 0, 1)
    }
}

public enum ForecastRule {
    /// The pace is never worked out over less than this many days, so the first hours of counting do not
    /// make one busy hour look like a whole day's pace.
    public static let shortestSpan = 1.0

    public static func make(_ package: DataPackage, counter: UsageCounter, now: Date,
                            calendar: Calendar = .current) -> UsageForecast {
        let state = PackageRules.state(package, counter: counter, now: now, calendar: calendar)
        let today = calendar.startOfDay(for: now)
        let start = DayKey.date(package.startDay, calendar) ?? today
        let dayLength = 86_400.0
        // Days since the first day began, in days; whole calendar days so a clock change does not shift a day.
        func offset(_ date: Date) -> Double {
            let dayStart = calendar.startOfDay(for: date)
            let whole = Double(calendar.dateComponents([.day], from: start, to: dayStart).day ?? 0)
            return whole + date.timeIntervalSince(dayStart) / dayLength
        }
        let nowDay = min(max(offset(now), 0), Double(package.days))

        // The first day the app counted anything in this package.
        let firstKey = counter.days.keys.filter { $0 >= package.startDay }.min()
        let firstDate = firstKey.flatMap { DayKey.date($0, calendar) } ?? today
        let firstDay = max(offset(firstDate), 0)

        var used: [UsageForecast.Point] = []
        if firstKey != nil, !state.over {
            // The level where counting began: only what was typed in or taken from Vodafone's text.
            used.append(.init(day: firstDay, bytes: package.extraBytes))
            var running: Int64 = 0
            var date = firstDate
            while date < today {
                running += counter.bytes(on: DayKey.of(date, calendar))
                let next = calendar.date(byAdding: .day, value: 1, to: date) ?? date.addingTimeInterval(dayLength)
                used.append(.init(day: offset(next), bytes: package.extraBytes + max(0, running - package.countedBefore)))
                date = next
            }
            used.append(.init(day: nowDay, bytes: state.usedBytes))
        }

        var forecast = UsageForecast(used: used, days: package.days, sizeBytes: package.sizeGB > 0 ? package.sizeBytes : nil,
                                     pacePerDay: nil, paceEnd: nil, runsOut: nil, atEnd: nil, lastDay: state.lastDay)
        guard firstKey != nil, !state.over else { return forecast }

        // The pace: what the app counted (not what was typed in) over the time it has counted, at least a day.
        let counted = max(0, state.usedBytes - package.extraBytes)
        let span = max(nowDay - firstDay, shortestSpan)
        let pace = Int64(Double(counted) / span)
        forecast.pacePerDay = pace

        let endDay = Double(package.days)
        let rest = max(endDay - nowDay, 0)
        let atEnd = state.usedBytes + Int64(Double(pace) * rest)
        forecast.atEnd = atEnd
        forecast.paceEnd = .init(day: endDay, bytes: atEnd)
        if let size = forecast.sizeBytes, state.usedBytes < size, atEnd > size, pace > 0 {
            let daysToGo = Double(size - state.usedBytes) / Double(pace)
            forecast.paceEnd = .init(day: nowDay + daysToGo, bytes: size)
            forecast.runsOut = now.addingTimeInterval(daysToGo * dayLength)
        }
        return forecast
    }
}
