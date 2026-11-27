import Foundation

/// One row of the modem's device list. The list is a history: one row for each time a device joined, and the
/// rows of the devices that are on the modem now carry the newest time (seen on the real modem, 27 Nov 2026).
public struct DeviceRow: Equatable {
    public var name: String
    public var mac: String
    public var ip: String
    /// What the modem counted for this row, down and up, in bytes.
    public var down: Int64
    public var up: Int64
    /// The modem's time of the row, "2026-11-27 08:21:54".
    public var stamp: String

    public init(name: String, mac: String, ip: String, down: Int64, up: Int64, stamp: String) {
        self.name = name; self.mac = mac; self.ip = ip; self.down = down; self.up = up; self.stamp = stamp
    }

    public var total: Int64 { down + up }
}

public enum DeviceRows {
    /// "123.89 MB", "111.43 KB", "1.2 GB", "512 B", "0" → bytes (1 KB = 1,024 bytes).
    public static func bytes(_ text: String) -> Int64 {
        let parts = text.trimmingCharacters(in: .whitespaces).split(separator: " ")
        guard let first = parts.first, let value = Double(first.replacingOccurrences(of: ",", with: ".")) else { return 0 }
        let unit = parts.count > 1 ? parts[1].uppercased() : "B"
        let factor: Double
        switch unit {
        case "KB", "K": factor = 1024
        case "MB", "M": factor = 1_048_576
        case "GB", "G": factor = 1_073_741_824
        case "TB": factor = 1_099_511_627_776
        default: factor = 1
        }
        return Int64(value * factor)
    }

    public static func parse(_ data: Data) -> [DeviceRow] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let list = (object["station_list"] ?? object["lan_station_list"]) as? [[String: Any]] ?? []
        return list.compactMap { entry in
            func s(_ key: String) -> String {
                if let v = entry[key] as? String { return v }
                if let v = entry[key] as? NSNumber { return v.stringValue }
                return ""
            }
            let mac = s("mac_addr")
            guard !mac.isEmpty else { return nil }
            return DeviceRow(name: s("hostname"), mac: mac.lowercased(), ip: s("ip_addr"),
                             down: bytes(s("rx")), up: bytes(s("tx")), stamp: s("timestamp"))
        }
    }

    /// The rows of the devices on the modem now: those with the newest time (within 90 seconds of it),
    /// one per device. Rows without a time are all taken.
    public static func live(_ rows: [DeviceRow]) -> [DeviceRow] {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
        let times = rows.compactMap { formatter.date(from: $0.stamp) }
        let newest = times.max()
        var out: [DeviceRow] = []
        for row in rows {
            if let newest, let t = formatter.date(from: row.stamp), newest.timeIntervalSince(t) > 90 { continue }
            if let at = out.firstIndex(where: { $0.mac == row.mac }) {
                // The same device twice in the same moment: keep the one that counted more.
                if row.total > out[at].total { out[at] = row }
            } else {
                out.append(row)
            }
        }
        return out
    }
}

/// Counts the data of each device, day by day, from the modem's counts of the devices on it now.
public struct DeviceCounter: Codable, Equatable {
    /// The count seen last for each device (by hardware address).
    public var lastSeen: [String: Int64]
    /// Bytes for each day and device: day → hardware address → bytes.
    public var days: [String: [String: Int64]]
    /// The last name each device had.
    public var names: [String: String]

    public init(lastSeen: [String: Int64] = [:], days: [String: [String: Int64]] = [:], names: [String: String] = [:]) {
        self.lastSeen = lastSeen; self.days = days; self.names = names
    }

    /// Days kept.
    public static let keep = 35

    /// Takes the live rows. A device seen for the first time starts counting from here. A smaller count means
    /// a new connection of that device: all of it is new.
    public mutating func take(_ live: [DeviceRow], at date: Date, calendar: Calendar = .current) {
        let day = DayKey.of(date, calendar)
        for row in live {
            if !row.name.isEmpty { names[row.mac] = row.name }
            defer { lastSeen[row.mac] = row.total }
            guard let last = lastSeen[row.mac] else { continue }
            let step = row.total >= last ? row.total - last : row.total
            guard step > 0, step < UsageCounter.glitch else { continue }
            days[day, default: [:]][row.mac, default: 0] += step
        }
        if days.count > Self.keep, let cut = calendar.date(byAdding: .day, value: -Self.keep, to: date) {
            let oldest = DayKey.of(cut, calendar)
            days = days.filter { $0.key > oldest }
        }
    }

    /// The devices on a day, the one that used most first.
    public func ranking(on day: String) -> [(mac: String, name: String, bytes: Int64)] {
        (days[day] ?? [:]).map { (mac: $0.key, name: names[$0.key] ?? "", bytes: $0.value) }
            .sorted { $0.bytes > $1.bytes }
    }
}
