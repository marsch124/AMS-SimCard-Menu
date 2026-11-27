import Foundation

/// What one of the operator's own text messages says, in plain values. Vodafone Spain writes them in Spanish,
/// always in the same few forms (read from the real messages on 27 Nov 2026; the samples in the tests are invented).
public enum OperatorText: Equatable {
    /// "Tienes 330GB y minutos … hasta 20/12/2026": the package's size and its last day.
    case package(sizeGB: Double, lastDay: String)
    /// "Has consumido el 90% de GB de tu tarifa" / "Has consumido 100% de GB …".
    case used(percent: Int)
    /// "Has realizado una recarga de 10.00 E el 23/11/2026 …".
    case topUp(euros: Double, day: String)
    /// "Tu tarifa se renovara el 07/12/2025 00:00 Ten listos 15E de saldo …".
    case renews(day: String, euros: Double?)
    /// "Tu tarifa de prepago es Vodafone Prepago L …".
    case plan(name: String)
}

public enum OperatorTexts {
    /// The operator's own messages come from a name, not a phone number.
    public static func isOperator(_ number: String) -> Bool {
        number.lowercased().hasPrefix("vodafone")
    }

    private static func match(_ pattern: String, _ text: String) -> [String]? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]),
              let found = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)) else { return nil }
        return (1..<found.numberOfRanges).map { index in
            Range(found.range(at: index), in: text).map { String(text[$0]) } ?? ""
        }
    }

    /// "20/12/2026" as a day key "2026-12-20".
    static func day(_ text: String) -> String? {
        let parts = text.split(separator: "/").compactMap { Int($0) }
        guard parts.count == 3, (1...31).contains(parts[0]), (1...12).contains(parts[1]), parts[2] > 2000 else { return nil }
        return String(format: "%04d-%02d-%02d", parts[2], parts[1], parts[0])
    }

    private static func number(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: "."))
    }

    /// What the text says; nil for anything else (advertising, links, other senders' words).
    public static func read(_ text: String) -> OperatorText? {
        let date = #"(\d{1,2}/\d{1,2}/\d{4})"#
        if let m = match(#"tienes\s+(\d+(?:[.,]\d+)?)\s*GB.*?hasta\s+"# + date, text),
           let size = number(m[0]), let last = day(m[1]) {
            return .package(sizeGB: size, lastDay: last)
        }
        if let m = match(#"has consumido\s+(?:el\s+)?(\d{1,3})\s*%"#, text), let percent = Int(m[0]) {
            return .used(percent: min(percent, 100))
        }
        if let m = match(#"recarga de\s+(\d+(?:[.,]\d+)?)\s*(?:E|€|EUR)\b.*?el\s+"# + date, text),
           let euros = number(m[0]), let on = day(m[1]) {
            return .topUp(euros: euros, day: on)
        }
        if let m = match(#"se renovar[aá]\s+el\s+"# + date + #"(?:.*?(\d+(?:[.,]\d+)?)\s*(?:E|€)\b)?"#, text), let on = day(m[0]) {
            return .renews(day: on, euros: m.count > 1 ? number(m[1]) : nil)
        }
        if let m = match(#"tu tarifa de prepago es\s+([^.,]+?)(?:\s+y\s+tu|[.,]|$)"#, text) {
            let name = m[0].trimmingCharacters(in: .whitespaces)
            return name.isEmpty ? nil : .plan(name: name)
        }
        return nil
    }

    /// Everything the operator's messages say, newest first (a message without a date counts as oldest).
    public static func all(_ messages: [TextMessage]) -> [(message: TextMessage, says: OperatorText)] {
        messages.filter { $0.incoming && isOperator($0.number) }
            .compactMap { message in read(message.text).map { (message, $0) } }
            .sorted { ($0.message.date ?? .distantPast) > ($1.message.date ?? .distantPast) }
    }
}

/// A card that is over: kept for the list of past cards.
public struct PastCard: Codable, Equatable, Identifiable {
    public var startDay: String
    public var lastDay: String
    public var sizeGB: Double
    public var usedBytes: Int64
    /// What the card cost, in euros; nil when not known.
    public var cost: Double?
    public var plan: String?
    public var id: String { startDay }

    public init(startDay: String, lastDay: String, sizeGB: Double, usedBytes: Int64, cost: Double? = nil, plan: String? = nil) {
        self.startDay = startDay; self.lastDay = lastDay; self.sizeGB = sizeGB
        self.usedBytes = usedBytes; self.cost = cost; self.plan = plan
    }
}

/// The price of a card in plain figures.
public enum Price {
    /// Euros for one GB; nil without a cost or a size.
    public static func perGB(cost: Double?, sizeGB: Double) -> Double? {
        guard let cost, cost > 0, sizeGB > 0 else { return nil }
        return cost / sizeGB
    }

    /// Euros for a month (30.4 days) when every card lasts `days`.
    public static func perMonth(cost: Double?, days: Int) -> Double? {
        guard let cost, cost > 0, days > 0 else { return nil }
        return cost / Double(days) * 30.4
    }

    /// "15.00 €", "0.05 €".
    public static func words(_ euros: Double) -> String { String(format: "%.2f \u{20AC}", euros) }
}

/// What the operator's texts change in the package. The app's own count stays; the texts only fill in what the
/// count cannot know. A text is used once: the package remembers the newest text it took.
public enum PackageFromTexts {
    public struct Result: Equatable {
        public var package: DataPackage
        /// The card that ended because a newer one began.
        public var ended: PastCard?
        /// In words, for the diary and the New card page; empty when nothing changed.
        public var said: [String]
    }

    /// Days of a Vodafone Spain prepaid package.
    public static let packageDays = 28
    /// A top-up up to this many days before a package's first day counts as that card's price.
    public static let topUpWindow = 3

    /// "2026-12-20" as "20 Dec 2026".
    static func words(_ day: String) -> String {
        guard let date = DayKey.date(day) else { return day }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "d MMM yyyy"
        return formatter.string(from: date)
    }

    public static func apply(_ messages: [TextMessage], to package: DataPackage, counter: UsageCounter,
                             calendar: Calendar = .current) -> Result {
        var result = Result(package: package, ended: nil, said: [])
        let texts = OperatorTexts.all(messages)

        // 1. The newest "Tienes … GB … hasta …" text that is newer than the last one taken.
        if let newest = texts.first(where: { if case .package = $0.says { return true }; return false }),
           case .package(let size, let last) = newest.says,
           let date = newest.message.date, date > (package.textDate ?? .distantPast),
           let lastDate = DayKey.date(last, calendar),
           let startDate = calendar.date(byAdding: .day, value: -(packageDays - 1), to: lastDate) {
            let start = DayKey.of(startDate, calendar)
            var fresh = result.package
            if start > package.startDay, package.sizeGB > 0 || package.textDate != nil {
                // A newer card or a renewal: the old package is over.
                let state = PackageRules.state(package, counter: counter, now: Date(), calendar: calendar)
                let oldLast = state.lastDay.map { DayKey.of($0, calendar) } ?? package.startDay
                result.ended = PastCard(startDay: package.startDay, lastDay: min(oldLast, DayKey.of(calendar.date(byAdding: .day, value: -1, to: startDate) ?? startDate, calendar)),
                                        sizeGB: package.sizeGB, usedBytes: state.usedBytes, cost: package.cost, plan: package.plan)
                fresh = DataPackage(sizeGB: size, days: packageDays, startDay: start)
                result.said.append("Vodafone's text: a new package of \(Words.size(size)) until \(Self.words(last)); the count starts again from \(Self.words(start))")
            } else if start < package.startDay, package.startedBySwap == true {
                // A card the app saw go in (0.3): its first day is the swap day, the data before it was the old card's.
                // Vodafone's text gives the size and the last day.
                let days = (calendar.dateComponents([.day], from: DayKey.date(package.startDay, calendar) ?? startDate, to: lastDate).day ?? (packageDays - 1)) + 1
                fresh.sizeGB = size
                fresh.days = min(max(days, 1), packageDays)
                if size != package.sizeGB || fresh.days != package.days {
                    result.said.append("Vodafone's text: the new card is \(Words.size(size)) until \(Self.words(last))")
                }
            } else if start != package.startDay {
                // The app's own guess (the day it was first started, no size) is replaced: the same card, now known.
                fresh = DataPackage(sizeGB: size, days: packageDays, startDay: start, countedBefore: 0, extraBytes: package.extraBytes,
                                    cost: package.cost, plan: package.plan)
                result.said.append("Vodafone's text: this card is \(Words.size(size)) from \(Self.words(start)) until \(Self.words(last))")
            } else if size != package.sizeGB || package.days != packageDays {
                fresh.sizeGB = size
                fresh.days = packageDays
                result.said.append("Vodafone's text: the package is \(Words.size(size)) until \(Self.words(last))")
            }
            fresh.textDate = date
            fresh.cost = fresh.cost ?? package.cost.flatMap { start == package.startDay ? $0 : nil }
            fresh.plan = fresh.plan ?? package.plan.flatMap { start == package.startDay ? $0 : nil }
            result.package = fresh
        }

        let start = result.package.startDay
        let startDate = DayKey.date(start, calendar) ?? Date()

        // 2. The price: the top-ups from a few days before the first day up to that day, if none was typed.
        //    (A package found the same way as before keeps its cost and plan.)
        if result.package.cost == nil {
            let from = DayKey.of(calendar.date(byAdding: .day, value: -topUpWindow, to: startDate) ?? startDate, calendar)
            let euros = texts.reduce(0.0) { sum, item in
                if case .topUp(let amount, let day) = item.says, day >= from, day <= start { return sum + amount }
                return sum
            }
            if euros > 0 {
                result.package.cost = euros
                result.said.append("Vodafone's texts: top-ups of \(Price.words(euros)) for this card")
            }
        }

        // 3. The plan's name.
        if result.package.plan == nil,
           let named = texts.first(where: { if case .plan = $0.says { return true }; return false }),
           case .plan(let name) = named.says, (named.message.date.map { DayKey.of($0, calendar) } ?? "") >= DayKey.of(calendar.date(byAdding: .day, value: -topUpWindow, to: startDate) ?? startDate, calendar) {
            result.package.plan = name
        }

        // 4. "Has consumido el 90 %": when the app counted less, the rest is added to "already used". Never less.
        if let newest = texts.first(where: { if case .used = $0.says { return true }; return false }),
           case .used(let percent) = newest.says, let date = newest.message.date,
           DayKey.of(date, calendar) >= start, date > (result.package.usedTextDate ?? .distantPast),
           result.package.sizeGB > 0 {
            let said = Int64(Double(percent) / 100 * Double(result.package.sizeBytes))
            let counted = PackageRules.state(result.package, counter: counter, now: date, calendar: calendar).usedBytes
            if said > counted {
                result.package.extraBytes += said - counted
                result.said.append("Vodafone's text: \(percent) % used; the count is raised to match")
            }
            result.package.usedTextDate = date
        }
        return result
    }
}
