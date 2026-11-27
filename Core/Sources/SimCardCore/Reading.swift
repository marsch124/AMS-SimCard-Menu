import Foundation

/// One reading of the modem: what its own web page knows at one moment, in plain values.
/// The modem answers with a flat list of words; everything it leaves blank stays unknown (nil) here.
public struct ModemReading: Equatable {
    /// The modem accepted the password; without that it keeps most figures blank.
    public var loggedIn = false
    /// Signal bars, 0 to 5.
    public var signalBars: Int?
    /// The network as the modem names it ("LTE", "UMTS" …).
    public var networkType = ""
    public var provider = ""
    public var roaming = false
    /// The mobile internet is up.
    public var connected = false
    /// The modem is busy connecting or disconnecting.
    public var changing = false
    /// The SIM card is in and ready ("modem_init_complete").
    public var simReady = true
    /// The modem's own word for the SIM card's state, for the cases that are not "ready".
    public var simState = ""
    public var batteryPercent: Int?
    /// The coarse battery level some of these modems give instead of a percentage, 0 to 4.
    public var batteryLevel: Int?
    public var charging = false
    /// Bytes since the modem last connected.
    public var sessionBytes: Int64?
    /// The same, down and up apart.
    public var sessionDown: Int64?
    public var sessionUp: Int64?
    /// Bytes a second, right now.
    public var downSpeed: Double?
    public var upSpeed: Double?
    /// The modem's own running count of bytes (it calls it "monthly").
    public var monthBytes: Int64?
    public var devices: Int?
    public var wifiOn: Bool?
    public var wifiName = ""
    /// Signal strength in dBm (4G: RSRP), e.g. -95. Nearer to zero is stronger.
    public var rsrp: Int?
    public var rsrq: Double?
    public var sinr: Double?
    public var cellID = ""
    public var firmware = ""
    /// 0.3: short scrambled codes of the modem's and the SIM card's own numbers; nil while the modem keeps them back.
    public var modemKey: String?
    public var simKey: String?

    public init() {}

    public init(fields f: [String: String]) {
        func int(_ key: String) -> Int? {
            guard let text = f[key]?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
            return Int(text) ?? Double(text).map { Int($0.rounded()) }
        }
        func big(_ key: String) -> Int64? {
            guard let text = f[key]?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
            return Int64(text) ?? Double(text).map { Int64($0) }
        }
        func number(_ key: String) -> Double? {
            guard let text = f[key]?.trimmingCharacters(in: .whitespaces), !text.isEmpty else { return nil }
            return Double(text)
        }
        loggedIn = f["loginfo"] == "ok"
        signalBars = int("signalbar").map { min(max($0, 0), 5) }
        networkType = f["network_type"] ?? ""
        let spn = f["network_provider_spn"] ?? ""
        provider = (f["network_provider"] ?? "").isEmpty ? spn : (f["network_provider"] ?? "")
        let roam = (f["simcard_roam"] ?? "").lowercased()
        roaming = roam == "international" || roam == "roaming" || roam == "1"
        let ppp = f["ppp_status"] ?? ""
        connected = ppp.hasSuffix("_connected") && ppp != "ppp_disconnected"
        changing = ppp == "ppp_connecting" || ppp == "ppp_disconnecting"
        simState = f["modem_main_state"] ?? ""
        simReady = simState.isEmpty || simState == "modem_init_complete"
        batteryPercent = int("battery_vol_percent").map { min(max($0, 0), 100) }
        batteryLevel = int("battery_pers").map { min(max($0, 0), 4) }
        charging = f["battery_charging"] == "1"
        if let down = big("realtime_rx_bytes"), let up = big("realtime_tx_bytes") {
            sessionBytes = down + up
            sessionDown = down
            sessionUp = up
        }
        downSpeed = number("realtime_rx_thrpt")
        upSpeed = number("realtime_tx_thrpt")
        if let down = big("monthly_rx_bytes"), let up = big("monthly_tx_bytes") { monthBytes = down + up }
        devices = int("sta_count")
        if let wifi = f["wifi_cur_state"], !wifi.isEmpty { wifiOn = wifi == "1" }
        wifiName = f["SSID1"] ?? ""
        rsrp = int("lte_rsrp") ?? int("rscp")
        rsrq = number("detail_cell_rsrq")
        sinr = number("detail_cell_sinr")
        cellID = f["detail_cell_id"] ?? ""
        firmware = f["cr_version"] ?? ""
        modemKey = Identity.key(f["imei"])
        simKey = Identity.key(f["ziccid"])
    }

    /// The modem gives only its coarse level (0 to 4 bars), no percentage: his modem does that off the charger
    /// (seen 27 Nov 2026: `battery_pers` "2", `battery_vol_percent` blank).
    public var batteryCoarse: Bool { batteryPercent == nil && batteryLevel != nil }

    /// Low: 20 % or less, or 1 bar or none of 4.
    public var batteryLow: Bool {
        if let batteryPercent { return batteryPercent <= 20 }
        if let batteryLevel { return batteryLevel <= 1 }
        return false
    }

    /// Fine again: 25 % or more, or 2 bars or more.
    public var batteryFine: Bool {
        if let batteryPercent { return batteryPercent >= 25 }
        if let batteryLevel { return batteryLevel >= 2 }
        return true
    }

    /// The battery as one figure from 0 to 100, also when the modem only gives its coarse level (for the graph).
    public var batteryShown: Int? {
        if let batteryPercent { return batteryPercent }
        return batteryLevel.map { $0 * 25 }
    }
}

/// The fields asked for with every reading.
public enum ReadingFields {
    public static let status = [
        "loginfo", "modem_main_state", "signalbar", "network_type", "network_provider", "network_provider_spn",
        "simcard_roam", "ppp_status", "battery_charging", "battery_vol_percent", "battery_pers",
        "realtime_tx_bytes", "realtime_rx_bytes", "realtime_tx_thrpt", "realtime_rx_thrpt", "realtime_time",
        "monthly_tx_bytes", "monthly_rx_bytes", "monthly_time", "sta_count", "wifi_cur_state", "SSID1",
        "lte_rsrp", "rscp", "detail_cell_rsrq", "detail_cell_sinr", "detail_cell_id", "cr_version",
        // 0.3: the modem's and the SIM card's own numbers, to see a new modem or a new card (only a code is kept).
        "imei", "ziccid",
    ]
}
