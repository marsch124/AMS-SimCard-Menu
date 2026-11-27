import Foundation

/// Figures as words, the same everywhere in the app.
public enum Words {
    private static func decimal(_ value: Double, _ digits: Int) -> String {
        String(format: "%.\(digits)f", value)
    }

    /// "850 MB", "4.2 GB", "41.2 GB", "128 GB".
    public static func data(_ bytes: Int64) -> String {
        let mb = Double(max(bytes, 0)) / 1_048_576
        if mb < 1000 { return "\(Int(mb.rounded())) MB" }
        let gb = mb / 1024
        return gb < 100 ? "\(decimal(gb, 1)) GB" : "\(Int(gb.rounded())) GB"
    }

    /// A package size as typed: "100 GB", "37.5 GB".
    public static func size(_ gb: Double) -> String {
        gb == gb.rounded() ? "\(Int(gb)) GB" : "\(decimal(gb, 1)) GB"
    }

    /// A speed from bytes a second: "0 kbit/s", "850 kbit/s", "2.1 Mbit/s", "24 Mbit/s".
    public static func speed(_ bytesPerSecond: Double?) -> String {
        guard let bytesPerSecond else { return "\u{2013}" }
        let kbit = max(bytesPerSecond, 0) * 8 / 1000
        if kbit < 1000 { return "\(Int(kbit.rounded())) kbit/s" }
        let mbit = kbit / 1000
        return mbit < 10 ? "\(decimal(mbit, 1)) Mbit/s" : "\(Int(mbit.rounded())) Mbit/s"
    }

    /// The network as people say it.
    public static func network(_ type: String) -> String {
        let t = type.uppercased()
        if t.isEmpty || t.contains("NO SERVICE") || t.contains("LIMITED") { return "No network" }
        if t.contains("NR") || t.contains("5G") { return "5G" }
        if t.contains("LTE") { return "4G" }
        if t.contains("UMTS") || t.contains("HSPA") || t.contains("HSDPA") || t.contains("HSUPA") || t.contains("WCDMA") { return "3G" }
        if t.contains("GSM") || t.contains("EDGE") || t.contains("GPRS") { return "2G" }
        return type
    }

    /// The battery as the modem gives it: "78 %", or "2 of 4 bars" when it gives only its coarse level.
    public static func battery(_ reading: ModemReading) -> String? {
        if let percent = reading.batteryPercent { return "\(percent) %" }
        if let level = reading.batteryLevel { return "\(level) of 4 bars" }
        return nil
    }

    /// "3 bars", "1 bar".
    public static func bars(_ count: Int?) -> String {
        guard let count else { return "\u{2013}" }
        return count == 1 ? "1 bar" : "\(count) bars"
    }

    /// A stretch of time: "40 s", "3 min", "1 h 20 min".
    public static func span(_ seconds: Int) -> String {
        if seconds < 60 { return "\(max(seconds, 0)) s" }
        let minutes = seconds / 60
        if minutes < 60 { return "\(minutes) min" }
        return minutes % 60 == 0 ? "\(minutes / 60) h" : "\(minutes / 60) h \(minutes % 60) min"
    }

    /// How good a 4G signal strength is, in a word.
    public static func signalWord(rsrp: Int?) -> String {
        guard let rsrp else { return "" }
        switch rsrp {
        case (-90)...: return "strong"
        case (-105)...: return "good"
        case (-115)...: return "weak"
        default: return "very weak"
        }
    }

    /// The package in one line: "Day 16 of 28 · 3.4 GB a day".
    public static func packageLine(_ state: PackageState) -> String {
        if state.over { return "The \(state.days) days are over" }
        var line = "Day \(state.dayNumber) of \(state.days)"
        if let budget = state.budgetPerDay, !state.usedUp { line += " \u{00B7} \(data(budget)) a day" }
        return line
    }

    /// A day as "14 Dec", the same in every language setting.
    public static func shortDay(_ date: Date, _ calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "d MMM"
        return formatter.string(from: date)
    }

    /// The forecast in one line, under the graph in the blue card:
    /// "At this pace: used up 14 Dec, 6 days early", "At this pace: 210 GB left on 20 Dec",
    /// "At this pace: about 120 GB by 20 Dec" (no size set).
    public static func forecastLine(_ forecast: UsageForecast, _ calendar: Calendar = .current) -> String {
        guard let atEnd = forecast.atEnd, let lastDay = forecast.lastDay else { return "" }
        let end = shortDay(lastDay, calendar)
        guard let size = forecast.sizeBytes else { return "At this pace: about \(data(atEnd)) by \(end)" }
        if (forecast.used.last?.bytes ?? 0) >= size { return "The package is used up" }
        if let runsOut = forecast.runsOut {
            let early = calendar.dateComponents([.day], from: calendar.startOfDay(for: runsOut), to: calendar.startOfDay(for: lastDay)).day ?? 0
            let tail = early == 1 ? ", 1 day early" : (early > 1 ? ", \(early) days early" : "")
            return "At this pace: used up \(shortDay(runsOut, calendar))\(tail)"
        }
        return "At this pace: \(data(size - atEnd)) left on \(end)"
    }

    /// What the pointer shows on the mark in the menu bar.
    public static func hover(mark: MarkState, reading: ModemReading?, package: PackageState?, sizeSet: Bool) -> String {
        var lines: [String] = []
        switch mark {
        case .off(let why): lines.append(why)
        case .needsYou(let reasons): lines.append(contentsOf: reasons)
        case .fine: break
        }
        if let reading {
            if reading.connected { lines.append("\(network(reading.networkType)) \u{00B7} \(bars(reading.signalBars))") }
            if let battery = battery(reading) { lines.append("Battery \(battery)" + (reading.charging ? ", charging" : "")) }
            else if reading.charging { lines.append("Modem charging") }
        }
        if let package {
            if sizeSet, let left = package.leftBytes { lines.append("Data left \(data(left))") }
            else { lines.append("Data used \(data(package.usedBytes))") }
            lines.append(packageLine(package))
        }
        return lines.isEmpty ? "AMS SimCard Menu" : lines.joined(separator: "\n")
    }
}
