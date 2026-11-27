import Foundation

/// One text message as the modem keeps it.
public struct TextMessage: Equatable, Identifiable {
    public var id: String
    public var number: String
    public var text: String
    public var date: Date?
    /// Received and not read yet (modem tag 1).
    public var unread: Bool
    /// Received (tags 0 and 1). Sent messages (2, 3) and drafts (4) are not incoming.
    public var incoming: Bool
    /// The modem's own tag: "0" read, "1" unread, "2" sent, "3" sent (probably failed), "4" draft.
    public var tag: String
    /// False while a long message that comes in several parts has not fully arrived.
    public var isComplete: Bool

    public var isDraft: Bool { tag == "4" }

    public init(id: String, number: String, text: String, date: Date?, unread: Bool,
                incoming: Bool, tag: String = "0", isComplete: Bool = true) {
        self.id = id; self.number = number; self.text = text; self.date = date
        self.unread = unread; self.incoming = incoming; self.tag = tag; self.isComplete = isComplete
    }
}

public enum Messages {

    /// Reads the answer to ModemAPI.smsListPath: {"messages":[{id, number, content, date, tag,
    /// draft_group_id, received_all_concat_sms}, ...]}. The text content is hex of UTF-16 units.
    /// The modem already joins the parts of long messages (its sorted database), so nothing is
    /// joined here. Newest first (by date, then by id).
    public static func parse(_ data: Data) -> [TextMessage] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let list = object["messages"] as? [[String: Any]] else { return [] }
        let messages: [TextMessage] = list.compactMap { entry in
            func string(_ key: String) -> String? {
                if let s = entry[key] as? String { return s }
                if let n = entry[key] as? NSNumber { return n.stringValue }
                return nil
            }
            guard let id = string("id") else { return nil }
            let tag = string("tag") ?? "0"
            return TextMessage(id: id, number: string("number") ?? "",
                               text: decode(string("content") ?? ""),
                               date: string("date").flatMap { parseDate($0) },
                               unread: tag == "1", incoming: tag == "0" || tag == "1", tag: tag,
                               isComplete: string("received_all_concat_sms") != "0")
        }
        return messages.sorted { a, b in
            switch (a.date, b.date) {
            case let (x?, y?) where x != y: return x > y
            default: return (Int(a.id) ?? 0) > (Int(b.id) ?? 0)
            }
        }
    }

    /// The modem's date: "yy,MM,dd,HH,mm,ss,+tz" (also with ";"). The zone is whole hours
    /// (for example "+2") and is optional; without it the Mac's own zone is used.
    public static func parseDate(_ text: String) -> Date? {
        let parts = text.split(whereSeparator: { $0 == "," || $0 == ";" }).map(String.init)
        guard parts.count >= 6 else { return nil }
        let numbers = parts.prefix(6).compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
        guard numbers.count == 6 else { return nil }
        var zone = TimeZone.current
        if parts.count >= 7, let hours = Double(parts[6].replacingOccurrences(of: "+", with: "")),
           let z = TimeZone(secondsFromGMT: Int(hours * 3600)) { zone = z }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = zone
        var c = DateComponents()
        c.year = 2000 + numbers[0]; c.month = numbers[1]; c.day = numbers[2]
        c.hour = numbers[3]; c.minute = numbers[4]; c.second = numbers[5]
        return calendar.date(from: c)
    }

    /// Hex text (4 digits per UTF-16 unit) to normal text. Tab and NUL are dropped, as the
    /// modem's page does. A last group of 1 to 3 digits is read as a number too.
    public static func decode(_ hex: String) -> String {
        var units: [UInt16] = []
        var digits = Array(hex.utf8)
        digits.removeAll { !(($0 >= 48 && $0 <= 57) || ($0 >= 65 && $0 <= 70) || ($0 >= 97 && $0 <= 102)) }
        var i = 0
        while i < digits.count {
            let chunk = digits[i..<min(i + 4, digits.count)]
            if let value = UInt16(String(decoding: chunk, as: UTF8.self), radix: 16),
               value != 0x0009, value != 0x0000 { units.append(value) }
            i += 4
        }
        return String(decoding: units, as: UTF16.self)
    }

    /// Normal text to hex (4 uppercase digits per UTF-16 unit; letters outside the basic plane,
    /// such as emoji, become two units).
    public static func encode(_ text: String) -> String {
        text.utf16.map { String(format: "%04X", $0) }.joined()
    }

    /// True when every letter is in the standard GSM 7-bit alphabet (the modem then sends the
    /// text in the cheaper encoding). Based on the table in the modem's page.
    public static func isGSM7(_ text: String) -> Bool {
        text.unicodeScalars.allSatisfy { gsm7.contains($0.value) }
    }

    private static let gsm7: Set<UInt32> = {
        var set = Set<UInt32>([0x0A, 0x0C, 0x0D])
        set.formUnion(0x20...0x5F)
        set.formUnion(0x61...0x7E)
        set.formUnion([0xA0, 0xA1, 0xA3, 0xA4, 0xA5, 0xA7, 0xBF, 0xC4, 0xC5, 0xC6, 0xC7, 0xC9, 0xD1,
                       0xD6, 0xD8, 0xDC, 0xDF, 0xE0, 0xE4, 0xE5, 0xE6, 0xE8, 0xE9, 0xEC, 0xF1, 0xF2,
                       0xF6, 0xF8, 0xF9, 0xFC, 0x393, 0x394, 0x398, 0x39B, 0x39E, 0x3A0, 0x3A3,
                       0x3A6, 0x3A8, 0x3A9, 0x20AC])
        return set
    }()
}

/// Rules for USSD (codes like *#100# that the network answers with a short text).
public enum USSD {

    /// What the modem says about the request (field ussd_write_flag).
    public enum Flag: Equatable {
        case waiting          // "15": sent, network has not answered yet; ask again after a second
        case answered         // "16": an answer is ready
        case cancelled        // "13": the conversation was ended
        case noService       // "1"
        case timedOut         // "3", "4" or "unknown"
        case retry            // "10"
        case unsupported      // "99" or "41"
        case networkEnded     // "2"
        case failed(String)   // anything else

        public var isFinished: Bool { self != .waiting }
        public var isFailure: Bool {
            switch self {
            case .waiting, .answered, .cancelled: return false
            default: return true
            }
        }
    }

    public static func flag(_ fields: [String: String]) -> Flag {
        let raw = fields["ussd_write_flag"] ?? ""
        switch raw {
        case "15": return .waiting
        case "16": return .answered
        case "13": return .cancelled
        case "1": return .noService
        case "3", "4", "unknown": return .timedOut
        case "10": return .retry
        case "99", "41": return .unsupported
        case "2": return .networkEnded
        default: return .failed(raw)
        }
    }

    /// The answer text from ussd_data_info (ussd_data is hex of UTF-16 units). Nil when empty.
    public static func parseAnswer(_ fields: [String: String]) -> String? {
        guard let hex = fields["ussd_data"], !hex.isEmpty else { return nil }
        let text = Messages.decode(hex)
        return text.isEmpty ? nil : text
    }

    /// True when the network wants an answer from the user (ussd_action "1" is the 3GPP value
    /// "further action required"; "0" means done, "2" means the network ended it).
    public static func needsReply(_ fields: [String: String]) -> Bool {
        fields["ussd_action"] == "1"
    }
}

/// A device connected to the modem.
public struct ConnectedDevice: Equatable, Identifiable {
    public var name: String
    public var mac: String
    public var ip: String
    public var id: String { mac }
    public init(name: String, mac: String, ip: String) {
        self.name = name; self.mac = mac; self.ip = ip
    }

    /// Reads station_list / lan_station_list answers: a list of {mac_addr, hostname, ip_addr}.
    /// An empty hostname becomes "Unknown". Also reads hostNameList / devices with mac and hostname.
    public static func parse(_ data: Data) -> [ConnectedDevice] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [] }
        let list = (object["lan_station_list"] ?? object["station_list"]) as? [[String: Any]]
            ?? (object["hostNameList"] ?? object["devices"]) as? [[String: Any]] ?? []
        let all: [ConnectedDevice] = list.compactMap { entry in
            func s(_ keys: String...) -> String {
                for k in keys { if let v = entry[k] as? String, !v.isEmpty { return v } }
                return ""
            }
            let mac = s("mac_addr", "mac")
            guard !mac.isEmpty else { return nil }
            // An empty name stays empty: the page says "No name".
            return ConnectedDevice(name: s("hostname", "hostName"), mac: mac, ip: s("ip_addr", "ip"))
        }
        // One device can be listed twice, once for each of its addresses (seen on the real modem, 27 Nov 2026):
        // it is one device, shown once, with its plain address (the one with dots) when it has one.
        var out: [ConnectedDevice] = []
        for device in all {
            let key = device.mac.lowercased()
            if let index = out.firstIndex(where: { $0.mac.lowercased() == key }) {
                if !out[index].ip.contains("."), device.ip.contains(".") { out[index].ip = device.ip }
                if out[index].name.isEmpty { out[index].name = device.name }
            } else {
                out.append(device)
            }
        }
        return out
    }
}
