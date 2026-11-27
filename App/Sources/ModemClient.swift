import CoreLocation
import Foundation
import Security
import SystemConfiguration
import SimCardCore

/// Talks to the modem's own web page, on the local network only. Nothing here reaches the internet.
final class ModemClient {
    /// The modem's address, "192.168.188.1" (for checks also "127.0.0.1:8188").
    var host: String
    private let session: URLSession

    /// `quick`: a 2-second limit, for "Find the modem".
    init(host: String, quick: Bool = false) {
        self.host = host
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = quick ? 2 : 5
        config.timeoutIntervalForResource = quick ? 2 : 8
        config.waitsForConnectivity = false
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        session = URLSession(configuration: config)
    }

    private func request(_ path: String) -> URLRequest? {
        guard let url = URL(string: "http://\(host)\(path)") else { return nil }
        var request = URLRequest(url: url)
        // The modem only answers a page that says it comes from its own start page.
        request.setValue("http://\(host)/index.html", forHTTPHeaderField: "Referer")
        request.setValue("XMLHttpRequest", forHTTPHeaderField: "X-Requested-With")
        return request
    }

    /// The raw answer to a question; nil when the modem did not answer.
    func get(_ path: String) async -> Data? {
        guard let request = request(path) else { return nil }
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    /// Named values; nil when the modem did not answer.
    func read(_ fields: [String]) async -> [String: String]? {
        guard let data = await get(ModemAPI.getPath(fields: fields)) else { return nil }
        return ModemAPI.flatFields(data)
    }

    /// True when the address answers the modem's status question the way this modem does.
    func answersLikeTheModem() async -> Bool {
        guard let fields = await read(["modem_main_state", "signalbar"]) else { return false }
        return fields["modem_main_state"] != nil
    }

    /// The routers of this Mac's network connections, the main one first ("192.168.188.1", …).
    static func routers() -> [String] {
        guard let store = SCDynamicStoreCreate(nil, "AMS SimCard Menu" as CFString, nil, nil) else { return [] }
        var found: [String] = []
        if let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
           let router = global["Router"] as? String { found.append(router) }
        let keys = SCDynamicStoreCopyKeyList(store, "State:/Network/Service/.*/IPv4" as CFString) as? [String] ?? []
        for key in keys.sorted() {
            if let values = SCDynamicStoreCopyValue(store, key as CFString) as? [String: Any],
               let router = values["Router"] as? String, !found.contains(router) { found.append(router) }
        }
        return found
    }

    /// The raw answer to an order; nil when the modem did not answer.
    func post(_ command: ModemAPI.Command) async -> Data? {
        guard var request = request(ModemAPI.setEndpoint) else { return nil }
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded; charset=UTF-8", forHTTPHeaderField: "Content-Type")
        request.httpBody = ModemAPI.body(command).data(using: .utf8)
        guard let (data, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200 else { return nil }
        return data
    }

    /// True when the modem took the order.
    func send(_ command: ModemAPI.Command) async -> Bool {
        guard let data = await post(command) else { return false }
        return ModemAPI.succeeded(data)
    }

    func login(password: String) async -> ModemAPI.LoginResult {
        guard let data = await post(ModemAPI.login(password: password)) else { return .lockedOrFailed }
        return ModemAPI.loginResult(data)
    }

    func messages() async -> [TextMessage]? {
        guard let data = await get(ModemAPI.smsListPath()) else { return nil }
        return Messages.parse(data)
    }

    func devices() async -> [ConnectedDevice]? {
        guard let data = await get(ModemAPI.deviceListPath()) else { return nil }
        return ConnectedDevice.parse(data)
    }

    /// The device list with each row's data and time (0.2).
    func deviceRows() async -> [DeviceRow]? {
        guard let data = await get(ModemAPI.deviceListPath()) else { return nil }
        return DeviceRows.parse(data)
    }

    /// The modem's own settings the app shows: roaming allowed, connect by itself, which networks.
    func modemSettings() async -> (roaming: Bool?, autoDial: Bool?, network: ModemAPI.NetworkType?) {
        guard let got = await read(["roam_setting_option", "dial_mode", "net_select"]) else { return (nil, nil, nil) }
        let roaming = got["roam_setting_option"].flatMap { $0.isEmpty ? nil : $0 == "on" }
        let auto = got["dial_mode"].flatMap { $0.isEmpty ? nil : $0 == "auto_dial" }
        return (roaming, auto, got["net_select"].flatMap(ModemAPI.NetworkType.init(rawValue:)))
    }

    /// Sends a balance code (or a reply to one) and waits up to 30 seconds for the operator's answer.
    func code(_ text: String, reply: Bool) async -> (answer: String?, needsReply: Bool) {
        guard await send(reply ? ModemAPI.ussdReply(text: text) : ModemAPI.ussdSend(code: text)) else { return (nil, false) }
        for _ in 0..<30 {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            guard let data = await get(ModemAPI.ussdFlagPath) else { continue }
            let flag = USSD.flag(ModemAPI.flatFields(data))
            guard flag.isFinished else { continue }
            guard flag == .answered, let answer = await get(ModemAPI.ussdAnswerPath) else { return (nil, false) }
            let fields = ModemAPI.flatFields(answer)
            return (USSD.parseAnswer(fields), USSD.needsReply(fields))
        }
        return (nil, false)
    }
}

/// The modem's password, kept in the Mac's keychain and nowhere else.
enum Keychain {
    static var service = "com.schabbauer.AMSSimCardMenu.modem"
    private static let account = "modem"
    /// For checks: a password that lives only in this run, so a check never touches the keychain.
    static var checkPassword: String?

    private static var base: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    static func read() -> String? {
        if let checkPassword { return checkPassword }
        var query = base
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    static func save(_ password: String) {
        if checkPassword != nil { checkPassword = password; return }
        let data = Data(password.utf8)
        let status = SecItemUpdate(base as CFDictionary, [kSecValueData as String: data] as CFDictionary)
        if status == errSecItemNotFound {
            var fresh = base
            fresh[kSecValueData as String] = data
            SecItemAdd(fresh as CFDictionary, nil)
        }
    }

    static func delete() {
        if checkPassword != nil { checkPassword = nil; return }
        SecItemDelete(base as CFDictionary)
    }
}

/// Notes where the Mac is while it uses the modem, when you have switched "Note places" on.
/// The position comes from the Mac's own Location service; the name of a place from Apple's maps.
final class PlaceKeeper: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private let found: (Double, Double) -> Void
    private var on = false
    private var timer: Timer?

    init(found: @escaping (Double, Double) -> Void) {
        self.found = found
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func set(on wanted: Bool) {
        on = wanted
        timer?.invalidate()
        guard wanted else { return }
        if manager.authorizationStatus == .notDetermined { manager.requestWhenInUseAuthorization() }
        manager.requestLocation()
        // A Mac does not move often: one look every ten minutes is plenty.
        let fresh = Timer(timeInterval: 600, repeats: true) { [weak self] _ in self?.manager.requestLocation() }
        fresh.tolerance = 30
        RunLoop.main.add(fresh, forMode: .common)
        timer = fresh
    }

    /// In words, for Settings.
    var stateWords: String {
        switch manager.authorizationStatus {
        case .notDetermined: return "The Mac has not asked you yet."
        case .denied, .restricted: return "The Mac does not let the app use Location. Allow it in System Settings, Privacy & Security, Location Services."
        default: return "The Mac lets the app use Location."
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if on, manager.authorizationStatus != .notDetermined { manager.requestLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard on, let last = locations.last, last.horizontalAccuracy >= 0, last.horizontalAccuracy < 2000 else { return }
        found(last.coordinate.latitude, last.coordinate.longitude)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    /// A short name for a position, e.g. the town; asked from Apple's maps, once for each new place.
    func name(latitude: Double, longitude: Double, done: @escaping (String) -> Void) {
        CLGeocoder().reverseGeocodeLocation(CLLocation(latitude: latitude, longitude: longitude)) { marks, _ in
            let mark = marks?.first
            let name = mark?.locality ?? mark?.name ?? mark?.administrativeArea ?? ""
            DispatchQueue.main.async { if !name.isEmpty { done(name) } }
        }
    }
}

/// What the speed test found.
struct SpeedResult: Equatable {
    /// Bits a second.
    var down: Double
    var up: Double
    /// The data the test used.
    var bytes: Int64
    var at: Date
}

/// Measures the real speed: downloads for up to 8 seconds and uploads for up to 4 from Cloudflare's public speed
/// test. Nothing about you is sent; it uses about 10 to 30 MB of the package.
enum SpeedTest {
    static func run() async -> SpeedResult? {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 10
        config.timeoutIntervalForResource = 12
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        guard let downURL = URL(string: "https://speed.cloudflare.com/__down?bytes=25000000"),
              let upURL = URL(string: "https://speed.cloudflare.com/__up") else { return nil }

        // Down: as many bytes as come in 8 seconds.
        var downBytes: Int64 = 0
        let downStart = Date()
        do {
            let (stream, _) = try await session.bytes(from: downURL)
            for try await _ in stream {
                downBytes += 1
                if downBytes % 65_536 == 0, Date().timeIntervalSince(downStart) > 8 { break }
            }
        } catch {
            if downBytes == 0 { return nil }
        }
        let downSeconds = max(Date().timeIntervalSince(downStart), 0.1)

        // Up: 2 MB pieces for up to 4 seconds.
        var upBytes: Int64 = 0
        let upStart = Date()
        let piece = Data(count: 2_000_000)
        while Date().timeIntervalSince(upStart) < 4 {
            var request = URLRequest(url: upURL)
            request.httpMethod = "POST"
            guard (try? await session.upload(for: request, from: piece)) != nil else { break }
            upBytes += Int64(piece.count)
        }
        let upSeconds = max(Date().timeIntervalSince(upStart), 0.1)
        return SpeedResult(down: SpeedFigure.bitsPerSecond(bytes: downBytes, seconds: downSeconds),
                           up: SpeedFigure.bitsPerSecond(bytes: upBytes, seconds: upSeconds),
                           bytes: downBytes + upBytes, at: Date())
    }
}
