import Foundation

/// New card day as a task in PARAGON's Inbox. The app only ADDS one line to PARAGON's own waiting list
/// (`capture-outbox.jsonl` in PARAGON's shared folder), the same line PARAGON's Share button writes; PARAGON files
/// it into the Inbox when it next opens. The app never opens or changes a PARAGON note (as AMS Seedboard does it).
public enum ParagonTask {
    /// The task comes this many days before the card's last day.
    public static let daysBefore = 2

    /// One line of PARAGON's waiting list, read there as its `CaptureItem` (id, text, target, asTask, createdAt).
    public struct WaitingLine: Codable, Equatable {
        public enum Target: Codable, Equatable { case inbox, today, note(path: String) }
        public var id: UUID
        public var text: String
        public var target: Target
        public var asTask: Bool
        public var createdAt: Date

        public init(id: UUID = UUID(), text: String, target: Target = .inbox, asTask: Bool = true, createdAt: Date) {
            self.id = id; self.text = text; self.target = target; self.asTask = asTask; self.createdAt = createdAt
        }
    }

    /// It is time for the task: two days (or fewer, if the app was not running) before the last day, once a card.
    public static func due(_ state: PackageState, startDay: String, told: String?, switchOn: Bool) -> Bool {
        switchOn && !state.over && state.daysLeft <= daysBefore && told != startDay
    }

    /// "Buy a new Vodafone SIM card (this one ends Sun 20 Dec)".
    public static func text(lastDay: Date?, operatorName: String) -> String {
        let name = operatorName.isEmpty ? "" : operatorName + " "
        guard let lastDay else { return "Buy a new \(name)SIM card" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_GB")
        formatter.dateFormat = "EEE d MMM"
        return "Buy a new \(name)SIM card (this one ends \(formatter.string(from: lastDay)))"
    }

    /// The line as it goes into the file: JSON, dates as ISO 8601, a line break at the end.
    public static func data(_ line: WaitingLine) throws -> Data {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        var data = try encoder.encode(line)
        data.append(0x0A)
        return data
    }
}

/// What the app tells AMS Deck Mate, written with every reading to `now.json` in the app's own folder.
/// Deck Mate reads it for its SimCard key. Do not rename these fields without changing Deck Mate.
public struct NowFile: Codable, Equatable {
    public var format = 1
    public var time: Date
    public var version: String
    /// "fine", "needsYou" or "off": the colour of the mark.
    public var tone: String
    public var charging: Bool
    /// Data left in bytes (nil without a package size) and as words ("41.2 GB").
    public var dataLeft: Int64?
    public var dataWords: String
    /// Days after today; nil when the package is over.
    public var daysLeft: Int?
    public var signalBars: Int?

    public init(time: Date, version: String, tone: String, charging: Bool, dataLeft: Int64?, dataWords: String,
                daysLeft: Int?, signalBars: Int?) {
        self.time = time; self.version = version; self.tone = tone; self.charging = charging
        self.dataLeft = dataLeft; self.dataWords = dataWords; self.daysLeft = daysLeft; self.signalBars = signalBars
    }
}

/// The speed test's figure.
public enum SpeedFigure {
    /// Bytes in so many seconds as bits a second.
    public static func bitsPerSecond(bytes: Int64, seconds: Double) -> Double {
        seconds > 0 ? Double(bytes) * 8 / seconds : 0
    }
}
