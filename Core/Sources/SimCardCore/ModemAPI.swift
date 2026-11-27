import Foundation

/// A plain description of the modem's own web interface ("goform" firmware, web title
/// "4G Hostless Modem"). It builds the addresses and form bodies and reads the short
/// answers. It never talks to the network: the app's networking code sends what this builds.
///
/// Everything here was read from the modem's page scripts (field names, values, formats).
/// See Docs/MODEM-API.md for the full reference and the list of uncertain points.
public enum ModemAPI {

    // MARK: Reading values

    /// Path and query that asks the modem for a list of status fields at once.
    /// The modem answers with one flat JSON object of strings. The request must carry the
    /// header "Referer: http://<modem>/index.html" or the modem refuses it.
    /// `multiData` is true for normal field lists; a few special names (messages, devices,
    /// USSD) are asked one at a time without it, exactly as the modem's own page does.
    public static func getPath(fields: [String], multiData: Bool = true) -> String {
        var items = [("isTest", "false"), ("cmd", fields.joined(separator: ","))]
        if multiData { items.append(("multi_data", "1")) }
        return getEndpoint + "?" + query(items)
    }

    /// Where reads go.
    public static let getEndpoint = "/goform/goform_get_cmd_process"
    /// Where every change goes (POST, form-encoded).
    public static let setEndpoint = "/goform/goform_set_cmd_process"

    /// How the text message list is asked: one page of the device's own message store,
    /// newest first. `memStore` 1 is the modem's own memory (0 would be the SIM card),
    /// `tags` 10 means "all kinds" (received, sent, drafts).
    public static func smsListPath(page: Int = 0, perPage: Int = 500, memStore: Int = 1,
                                   tags: Int = 10) -> String {
        let items: [(String, String)] = [
            ("isTest", "false"), ("cmd", "sms_data_total"), ("page", String(page)),
            ("data_per_page", String(perPage)), ("mem_store", String(memStore)),
            ("tags", String(tags)), ("order_by", "order by id desc"),
        ]
        return getEndpoint + "?" + query(items)
    }

    /// The field that says what a USSD request is doing right now (see `USSD.Flag`).
    public static let ussdFlagFields = ["ussd_write_flag"]
    /// The special name that returns the USSD answer text once the flag says "answered".
    /// It gives back ussd_data (hex text), ussd_action and ussd_dcs.
    public static let ussdAnswerFields = ["ussd_data_info"]
    public static var ussdFlagPath: String { getPath(fields: ussdFlagFields, multiData: false) }
    public static var ussdAnswerPath: String { getPath(fields: ussdAnswerFields, multiData: false) }

    /// The three ways the modem can list connected devices. The page asks for one name at a time.
    /// "station_list" is the Wi-Fi list, "lan_station_list" adds cabled devices, "hostNameList"
    /// is the list of devices with a name the owner gave them.
    public static let deviceListFields = ["station_list", "lan_station_list", "hostNameList"]
    public static func deviceListPath(_ field: String = "station_list") -> String {
        getPath(fields: [field], multiData: false)
    }

    /// Asks how the last text message action (send, delete) is going.
    /// `smsCmd` is 4 after a send and 6 after a delete. The answer field
    /// sms_cmd_status_result is "3" when done, "2" when it failed, anything else means still working.
    public static func smsStatusPath(smsCmd: Int) -> String {
        let items: [(String, String)] = [("isTest", "false"), ("cmd", "sms_cmd_status_info"),
                                         ("sms_cmd", String(smsCmd))]
        return getEndpoint + "?" + query(items)
    }

    /// Which fields tell whether the password lock is active (wrong tries so far, seconds left).
    public static let loginLockFields = ["psw_fail_num_str", "login_lock_time", "loginfo"]

    // MARK: Changing things

    /// One change the modem accepts: a name and its parameters.
    public struct Command: Equatable {
        public let goformId: String
        public let fields: [String: String]
        public init(goformId: String, fields: [String: String] = [:]) {
            self.goformId = goformId
            self.fields = fields
        }
    }

    /// Form body for a change: isTest=false first, then goformId, then the rest with keys sorted.
    public static func body(_ command: Command) -> String {
        var items: [(String, String)] = [("isTest", "false"), ("goformId", command.goformId)]
        for key in command.fields.keys.sorted() { items.append((key, command.fields[key]!)) }
        return query(items)
    }

    /// Signs in. The modem wants the password as Base64.
    public static func login(password: String) -> Command {
        Command(goformId: "LOGIN", fields: ["password": Data(password.utf8).base64EncodedString()])
    }

    /// Signs out of the modem's web page.
    public static func logout() -> Command { Command(goformId: "LOGOUT") }

    /// Starts the mobile data connection (like the Connect button on the modem page).
    /// Poll ppp_status: "ppp_connecting" then "ppp_connected".
    public static func connect() -> Command { Command(goformId: "CONNECT_NETWORK") }

    /// Stops the mobile data connection. ppp_status goes "ppp_disconnecting" then "ppp_disconnected".
    public static func disconnect() -> Command { Command(goformId: "DISCONNECT_NETWORK") }

    /// Restarts the modem. It is unreachable for a short while.
    public static func restart() -> Command { Command(goformId: "REBOOT_DEVICE") }

    /// Switches the modem off. It cannot be turned on again from here.
    public static func turnOff() -> Command { Command(goformId: "TURN_OFF_DEVICE") }

    /// Switches the Wi-Fi radio on or off (SET_WIFI_INFO with wifiEnabled).
    /// The modem's own page also sends m_ssid_enable (second network on/off) when switching on;
    /// pass `secondNetwork` only if you want to set it as well.
    public static func wifi(on: Bool, secondNetwork: Bool? = nil) -> Command {
        var fields = ["wifiEnabled": on ? "1" : "0"]
        if on, let second = secondNetwork { fields["m_ssid_enable"] = second ? "1" : "0" }
        return Command(goformId: "SET_WIFI_INFO", fields: fields)
    }

    /// Both "connection mode" settings live in one command and the modem page always sends both:
    /// ConnectionMode "auto_dial" (connect by itself) or "manual_dial", and
    /// roam_setting_option "on" or "off" (allow data abroad).
    public static func connectionMode(auto: Bool, roaming: Bool) -> Command {
        Command(goformId: "SET_CONNECTION_MODE",
                fields: ["ConnectionMode": auto ? "auto_dial" : "manual_dial",
                         "roam_setting_option": roaming ? "on" : "off"])
    }

    /// Allow or forbid data roaming, keeping the dial mode you pass (the current one).
    public static func roaming(on: Bool, keepingAutoDial auto: Bool) -> Command {
        connectionMode(auto: auto, roaming: on)
    }

    /// Connect by itself (auto) or only on request, keeping the roaming setting you pass.
    public static func dialMode(auto: Bool, keepingRoaming roaming: Bool) -> Command {
        connectionMode(auto: auto, roaming: roaming)
    }

    /// Which kinds of mobile network the modem may use.
    public enum NetworkType: String, CaseIterable {
        case automatic = "NETWORK_auto"
        case fourGOnly = "Only_LTE"
        case threeGOnly = "Only_WCDMA"
        case twoGOnly = "Only_GSM"
    }

    /// Chooses the allowed network kind (SET_BEARER_PREFERENCE). The page blocks this while connected.
    public static func networkType(_ type: NetworkType) -> Command {
        Command(goformId: "SET_BEARER_PREFERENCE", fields: ["BearerPreference": type.rawValue])
    }

    /// Sends a USSD code such as *#100#.
    public static func ussdSend(code: String) -> Command {
        Command(goformId: "USSD_PROCESS",
                fields: ["USSD_operator": "ussd_send", "USSD_send_number": code])
    }

    /// Answers a USSD menu that asked for a reply.
    public static func ussdReply(text: String) -> Command {
        Command(goformId: "USSD_PROCESS",
                fields: ["USSD_operator": "ussd_reply", "USSD_reply_number": text])
    }

    /// Ends a running USSD conversation. Afterwards ussd_write_flag becomes "13".
    public static func ussdCancel() -> Command {
        Command(goformId: "USSD_PROCESS", fields: ["USSD_operator": "ussd_cancel"])
    }

    /// Sends a text message. The text goes as hex of UTF-16 units (4 digits each),
    /// encode_type is "GSM7_default" when every letter is in the standard GSM alphabet
    /// (this includes å ä ö ñ é ü), otherwise "UNICODE". ID -1 means a new message.
    /// sms_time is the phone's local time as yy;MM;dd;HH;mm;ss;+hours.
    public static func smsSend(to number: String, text: String, at date: Date = Date(),
                               timeZone: TimeZone = .current) -> Command {
        Command(goformId: "SEND_SMS",
                fields: ["Number": number,
                         "sms_time": smsTime(date, timeZone: timeZone),
                         "MessageBody": Messages.encode(text),
                         "ID": "-1",
                         "encode_type": Messages.isGSM7(text) ? "GSM7_default" : "UNICODE"])
    }

    /// Deletes messages by their ids. The modem wants "id;id;".
    public static func smsDelete(ids: [String]) -> Command {
        Command(goformId: "DELETE_SMS", fields: ["msg_id": ids.joined(separator: ";") + ";"])
    }

    /// Marks messages as read (tag 0). The modem wants "id;id;".
    public static func smsMarkRead(ids: [String]) -> Command {
        Command(goformId: "SET_MSG_READ",
                fields: ["msg_id": ids.isEmpty ? "" : ids.joined(separator: ";") + ";", "tag": "0"])
    }

    /// Sets the monthly allowance the modem watches. Off: only the switch is sent.
    /// On, by data: `size` is "<number>_<factor>" in the modem's own form, where factor 1 means MB
    /// and 1024 means GB (for example 5 GB is "5_1024"); here `megabytes` is turned into that form.
    /// On, by time: `hours` of connection per month. `alertPercent` is when the modem warns.
    public enum DataLimit: Equatable {
        case off
        case megabytes(Int, alertPercent: Int)
        case hours(Int, alertPercent: Int)
    }

    public static func dataLimit(_ limit: DataLimit) -> Command {
        switch limit {
        case .off:
            return Command(goformId: "DATA_LIMIT_SETTING", fields: ["data_volume_limit_switch": "0"])
        case let .megabytes(mb, percent):
            let size = (mb % 1024 == 0 && mb > 0) ? "\(mb / 1024)_1024" : "\(mb)_1"
            return Command(goformId: "DATA_LIMIT_SETTING",
                           fields: ["data_volume_limit_switch": "1", "data_volume_limit_unit": "data",
                                    "data_volume_limit_size": size,
                                    "data_volume_alert_percent": String(percent)])
        case let .hours(h, percent):
            return Command(goformId: "DATA_LIMIT_SETTING",
                           fields: ["data_volume_limit_switch": "1", "data_volume_limit_unit": "time",
                                    "data_volume_limit_size": String(h),
                                    "data_volume_alert_percent": String(percent)])
        }
    }

    /// What to set the monthly counter to.
    public enum CounterReset: Equatable {
        case megabytes(Int)
        case time(Int)
    }

    /// Sets (or zeroes) the monthly counters by hand (FLOW_CALIBRATION_MANUAL).
    /// Data values are in MB. The unit of the time value is not certain (see the reference).
    public static func resetCounters(_ reset: CounterReset = .megabytes(0)) -> Command {
        switch reset {
        case let .megabytes(mb):
            return Command(goformId: "FLOW_CALIBRATION_MANUAL",
                           fields: ["calibration_way": "data", "data": String(mb), "time": "0"])
        case let .time(t):
            return Command(goformId: "FLOW_CALIBRATION_MANUAL",
                           fields: ["calibration_way": "time", "data": "0", "time": String(t)])
        }
    }

    // MARK: Reading answers

    /// True when a change was accepted: the answer is {"result":"success"}.
    /// (The scripts also know "failure", "fail", "processing", "noexist", "exist": all not success.)
    public static func succeeded(_ data: Data) -> Bool {
        result(data) == "success"
    }

    /// True when the modem says it is still working on it.
    public static func isProcessing(_ data: Data) -> Bool { result(data) == "processing" }

    /// What a sign-in answered.
    public enum LoginResult: Equatable {
        case ok
        case wrongPassword
        case lockedOrFailed
        case otherUser
    }

    /// Reads the answer to a sign-in. "0" and "4" are signed in, "3" is a wrong password,
    /// "2" means someone else is already signed in, anything else (including "1") is a failure
    /// (after 5 wrong tries the modem locks sign-ins for 300 seconds).
    public static func loginResult(_ data: Data) -> LoginResult {
        switch result(data) {
        case "0", "4": return .ok
        case "3": return .wrongPassword
        case "2": return .otherUser
        default: return .lockedOrFailed
        }
    }

    /// Reads a flat JSON answer into a dictionary of strings (numbers are turned into text).
    public static func flatFields(_ data: Data) -> [String: String] {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return [:] }
        var out: [String: String] = [:]
        for (key, value) in object {
            if let s = value as? String { out[key] = s }
            else if let n = value as? NSNumber { out[key] = n.stringValue }
        }
        return out
    }

    // MARK: Helpers

    private static func result(_ data: Data) -> String? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }
        if let s = object["result"] as? String { return s }
        if let n = object["result"] as? NSNumber { return n.stringValue }
        return nil
    }

    /// The time stamp format of a sent text: yy;MM;dd;HH;mm;ss;+hours.
    static func smsTime(_ date: Date, timeZone: TimeZone) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: date)
        func two(_ v: Int?) -> String { String(format: "%02d", v ?? 0) }
        let hours = Double(timeZone.secondsFromGMT(for: date)) / 3600
        let zone: String
        let whole = hours == hours.rounded()
        let shown = whole ? String(Int(hours)) : String(hours)
        zone = hours > 0 ? "+" + shown : shown
        return [two((c.year ?? 2000) % 100), two(c.month), two(c.day), two(c.hour), two(c.minute),
                two(c.second), zone].joined(separator: ";")
    }

    private static let unreserved = CharacterSet(
        charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")

    static func escape(_ text: String) -> String {
        text.addingPercentEncoding(withAllowedCharacters: unreserved) ?? text
    }

    private static func query(_ items: [(String, String)]) -> String {
        items.map { escape($0.0) + "=" + escape($0.1) }.joined(separator: "&")
    }
}
