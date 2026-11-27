import Foundation

/// One kept reading, for the graphs.
public struct Sample: Codable, Equatable {
    public var t: Date
    public var bars: Int?
    public var rsrp: Int?
    public var battery: Int?
    public var charging: Bool
    /// Bytes a second.
    public var down: Double?
    public var up: Double?
    public var connected: Bool

    public init(t: Date, bars: Int? = nil, rsrp: Int? = nil, battery: Int? = nil, charging: Bool = false,
                down: Double? = nil, up: Double? = nil, connected: Bool = true) {
        self.t = t; self.bars = bars; self.rsrp = rsrp; self.battery = battery; self.charging = charging
        self.down = down; self.up = up; self.connected = connected
    }

    public init(_ reading: ModemReading, at date: Date) {
        self.init(t: date, bars: reading.signalBars, rsrp: reading.rsrp, battery: reading.batteryShown,
                  charging: reading.charging, down: reading.downSpeed, up: reading.upSpeed, connected: reading.connected)
    }
}

/// The readings of the last day, on this Mac only.
public struct History: Codable, Equatable {
    public var samples: [Sample] = []
    public init(samples: [Sample] = []) { self.samples = samples }

    /// At most one reading every so many seconds is kept.
    public static let gap = 15.0
    /// Readings older than this are dropped (24 hours).
    public static let keep = 86_400.0
    /// A stretch without readings longer than this is drawn as a gap, not as a line (the Mac slept or the app was off).
    public static let pause = 120.0

    public mutating func add(_ sample: Sample) {
        if let last = samples.last, sample.t.timeIntervalSince(last.t) < Self.gap - 0.5 { return }
        samples.append(sample)
        let oldest = sample.t.addingTimeInterval(-Self.keep)
        if let first = samples.first, first.t < oldest { samples.removeAll { $0.t < oldest } }
    }

    public func last(_ seconds: Double, now: Date) -> [Sample] {
        let from = now.addingTimeInterval(-seconds)
        return samples.filter { $0.t >= from && $0.t <= now }
    }

    /// The readings cut into unbroken runs, so a graph leaves a gap where nothing was read.
    public static func runs(_ samples: [Sample]) -> [[Sample]] {
        var out: [[Sample]] = []
        for sample in samples {
            if let last = out.last?.last, sample.t.timeIntervalSince(last.t) <= pause { out[out.count - 1].append(sample) }
            else { out.append([sample]) }
        }
        return out
    }
}

/// A place where the SIM card was used: the Mac's own position while it was on the modem.
public struct Place: Codable, Equatable, Identifiable {
    public var id: UUID
    public var name: String
    public var latitude: Double
    public var longitude: Double
    /// The days the modem was used here.
    public var days: [String]
    public var bytes: Int64
    /// The signal strengths read here (dBm), added up, and how many: for the average.
    public var signalSum: Int
    public var signalCount: Int

    public init(id: UUID = UUID(), name: String = "", latitude: Double, longitude: Double, days: [String] = [], bytes: Int64 = 0,
                signalSum: Int = 0, signalCount: Int = 0) {
        self.id = id; self.name = name; self.latitude = latitude; self.longitude = longitude; self.days = days; self.bytes = bytes
        self.signalSum = signalSum; self.signalCount = signalCount
    }

    // Tolerant reading: places saved by 0.1 have no signal yet.
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        latitude = try c.decode(Double.self, forKey: .latitude)
        longitude = try c.decode(Double.self, forKey: .longitude)
        days = try c.decodeIfPresent([String].self, forKey: .days) ?? []
        bytes = try c.decodeIfPresent(Int64.self, forKey: .bytes) ?? 0
        signalSum = try c.decodeIfPresent(Int.self, forKey: .signalSum) ?? 0
        signalCount = try c.decodeIfPresent(Int.self, forKey: .signalCount) ?? 0
    }

    /// The average signal here in dBm; nil before the first reading.
    public var signal: Int? { signalCount > 0 ? Int((Double(signalSum) / Double(signalCount)).rounded()) : nil }

    /// Adds one signal reading.
    public mutating func addSignal(_ rsrp: Int) {
        signalSum += rsrp
        signalCount += 1
    }
}

public enum PlaceRules {
    /// Positions nearer than this (metres) to a known place count as that place.
    public static let radius = 500.0

    /// Metres between two points on the globe.
    public static func distance(_ lat1: Double, _ lon1: Double, _ lat2: Double, _ lon2: Double) -> Double {
        let r = 6_371_000.0, rad = Double.pi / 180
        let dLat = (lat2 - lat1) * rad, dLon = (lon2 - lon1) * rad
        let a = sin(dLat / 2) * sin(dLat / 2) + cos(lat1 * rad) * cos(lat2 * rad) * sin(dLon / 2) * sin(dLon / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    /// The nearest known place within the radius.
    public static func index(latitude: Double, longitude: Double, in places: [Place]) -> Int? {
        places.enumerated()
            .map { ($0.offset, distance(latitude, longitude, $0.element.latitude, $0.element.longitude)) }
            .filter { $0.1 <= radius }
            .min { $0.1 < $1.1 }?.0
    }

    /// Books a day and some bytes on the place at this position; a new place when none is near.
    /// Returns the index of the place.
    @discardableResult
    public static func book(latitude: Double, longitude: Double, day: String, bytes: Int64, in places: inout [Place]) -> Int {
        let at = index(latitude: latitude, longitude: longitude, in: places) ?? {
            places.append(Place(latitude: latitude, longitude: longitude))
            return places.count - 1
        }()
        if !places[at].days.contains(day) { places[at].days.append(day) }
        places[at].bytes += max(0, bytes)
        return at
    }
}
