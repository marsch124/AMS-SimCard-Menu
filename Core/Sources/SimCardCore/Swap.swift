import CryptoKit
import Foundation

/// A new modem with the same SIM card, or a new SIM card in the same modem (0.3, his ask 27 Nov 2026).
/// The app keeps only a short scrambled code of the modem's and the card's own numbers, never the numbers.
public enum Identity {
    /// The first 12 characters of the number's SHA-256; nil for a blank or all-zero number (not known yet).
    public static func key(_ raw: String?) -> String? {
        let number = (raw ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !number.isEmpty, number.contains(where: { $0 != "0" }) else { return nil }
        let digest = SHA256.hash(data: Data(number.utf8))
        return digest.map { String(format: "%02x", $0) }.joined().prefix(12).description
    }
}

public enum SwapRule {
    /// The modem and the card the app saw last.
    public struct Seen: Codable, Equatable {
        public var modem: String?
        public var sim: String?
        public init(modem: String? = nil, sim: String? = nil) { self.modem = modem; self.sim = sim }
    }

    public struct Found: Equatable {
        public var newModem = false
        public var newSim = false
        public var nothing: Bool { !newModem && !newSim }
    }

    /// Compares a reading's modem and card with the ones seen last and remembers the reading's.
    /// The first sighting is only remembered; a blank number changes nothing.
    public static func check(_ seen: inout Seen, modem: String?, sim: String?) -> Found {
        var found = Found()
        if let modem {
            if let before = seen.modem, before != modem { found.newModem = true }
            seen.modem = modem
        }
        if let sim {
            if let before = seen.sim, before != sim { found.newSim = true }
            seen.sim = sim
        }
        return found
    }

    /// The package a new card starts with: today, with the last card's size and days (his pick, 27 Nov 2026),
    /// and today's data before the swap left with the old card.
    public static func newPackage(after old: DataPackage, today: String, countedToday: Int64) -> DataPackage {
        // The texts already taken stay taken: an older Vodafone text about the old card never shapes the new one.
        var fresh = DataPackage(sizeGB: old.sizeGB, days: old.days, startDay: today, countedBefore: countedToday, textDate: old.textDate)
        fresh.startedBySwap = true
        return fresh
    }
}
