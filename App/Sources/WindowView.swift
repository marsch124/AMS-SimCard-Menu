import SimCardCore
import SwiftUI

extension Section {
    var hue: Hue {
        switch self {
        case .graphs, .newCard: return Palette.data
        case .map: return Palette.places
        case .messages, .code: return Palette.messages
        case .devices: return Palette.devices
        case .spot: return Palette.signal
        }
    }

    var mark: Mark {
        switch self {
        case .graphs: return .graphs
        case .map: return .map
        case .messages: return .message
        case .code: return .code
        case .newCard: return .newCard
        case .devices: return .devices
        case .spot: return .signal
        }
    }
}

/// Which page the SimCard window shows; the app sets it when a link in the panel is clicked.
final class WindowState: ObservableObject {
    @Published var section: Section = .graphs
}

/// The SimCard window: six pages behind a strip of drawn buttons. The page in use is in full colour.
struct WindowView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var state: WindowState
    var close: () -> Void = {}
    /// False only for pictures, where a scrolling area cannot be drawn.
    var scrolls = true
    @Environment(\.colorScheme) private var scheme

    static let size = CGSize(width: 660, height: 580)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            strip
            page
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            HStack(spacing: 8) {
                Text(model.work != .none ? model.work.words : (model.problem ?? ""))
                    .font(.caption).foregroundStyle(model.work != .none ? Palette.data.ink(scheme) : Palette.needsYou.ink(scheme))
                    .lineLimit(2)
                Spacer()
                AppButton(title: "Settings", hue: Palette.main, full: false, mark: .gear, id: "windowSettings") { model.showSettings() }
                AppButton(title: "Done", hue: Palette.main, id: "windowDone", action: close)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(14)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(state.section.hue.ink(scheme).opacity(scheme == .dark ? 0.06 : 0.04))
        .accessibilityIdentifier("simCardWindow")
    }

    private var strip: some View {
        HStack(spacing: 6) {
            ForEach(Section.allCases) { one in
                let selected = one == state.section
                let title = one == .messages && model.unread > 0 ? "\(one.rawValue) \(model.unread)" : one.rawValue
                Button { state.section = one } label: {
                    HStack(spacing: 4) {
                        MarkView(mark: one.mark, size: 14, stroke: 2.1)
                        Text(title).font(.callout.weight(selected ? .semibold : .regular)).lineLimit(1).minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? Color.white : one.hue.ink(scheme))
                    .frame(maxWidth: .infinity)
                    .frame(height: 28)
                    .background(selected ? one.hue.card(scheme) : one.hue.pale(scheme),
                                in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressStyle())
                .accessibilityAddTraits(selected ? .isSelected : [])
                .accessibilityIdentifier("page-\(one.id)")
            }
        }
    }

    @ViewBuilder private var page: some View {
        switch state.section {
        case .graphs: GraphsView(model: model, scrolls: scrolls)
        case .map: PlacesMapView(model: model, scrolls: scrolls)
        case .messages: MessagesView(model: model, scrolls: scrolls)
        case .code: BalanceCodeView(model: model, scrolls: scrolls)
        case .newCard: NewCardView(model: model, scrolls: scrolls)
        case .devices: DevicesView(model: model, scrolls: scrolls)
        case .spot: BestSpotView(model: model, scrolls: scrolls)
        }
    }
}

// MARK: Invented values, for pictures and checks

extension AppModel {
    enum Example { case fine, noPassword, lowBattery, nearlyUsed, offline, unreachable, lastDay, over, noSize, newSim }

    /// A model with invented values that talks to nothing.
    static func sample(_ kind: Example) -> AppModel {
        let model = AppModel(live: false)
        let calendar = Calendar.current
        // The pictures pretend it is noon on 12 March 2027.
        let noon = calendar.date(from: DateComponents(year: 2027, month: 3, day: 12, hour: 12)) ?? Date()
        model.now = { noon }
        var fields: [String: String] = [
            "loginfo": "ok", "modem_main_state": "modem_init_complete", "signalbar": "3", "network_type": "LTE",
            "network_provider": "Sample Mobile", "ppp_status": "ppp_connected", "battery_charging": "1",
            "battery_vol_percent": "78", "realtime_rx_bytes": "734003200", "realtime_tx_bytes": "52428800",
            "realtime_rx_thrpt": "262500", "realtime_tx_thrpt": "50000", "monthly_rx_bytes": "50000000000",
            "monthly_tx_bytes": "5000000000", "sta_count": "3", "wifi_cur_state": "1", "SSID1": "Sample-4G",
            "lte_rsrp": "-97", "detail_cell_rsrq": "-11", "detail_cell_sinr": "9",
        ]
        var startOffset = -15, size = 100.0, usedGB = 58.8
        model.passwordSet = true
        model.reachable = true
        switch kind {
        case .fine: break
        case .noPassword:
            model.passwordSet = false
            fields["loginfo"] = ""; fields["battery_vol_percent"] = ""; fields["realtime_rx_thrpt"] = ""
            fields["realtime_tx_thrpt"] = ""; fields["wifi_cur_state"] = ""
        case .lowBattery: fields["battery_vol_percent"] = "14"; fields["battery_charging"] = "0"
        case .nearlyUsed: usedGB = 87.5
        case .offline: fields["ppp_status"] = "ppp_disconnected"; model.turnedOffByYou = true
        case .unreachable: model.reachable = false
        case .lastDay: startOffset = -27
        case .over: startOffset = -30; usedGB = 96.2
        case .noSize: size = 0
        case .newSim: model.swapNote = SwapNote(kind: .sim, at: noon.addingTimeInterval(-1800), sizeGB: 100)
        }
        model.reading = ModemReading(fields: fields)
        model.readAt = noon
        let start = calendar.date(byAdding: .day, value: startOffset, to: noon) ?? noon
        model.package = DataPackage(sizeGB: size, days: 28, startDay: DayKey.of(start))
        // The days so far share the invented total unevenly, so the bars look like real days.
        let shape: [Double] = [0.9, 1.4, 0.6, 1.1, 1.8, 0.4, 0.7, 1.2, 1.0, 1.6, 0.5, 0.8, 1.3, 1.1, 0.9, 0.7]
        let count = min(-startOffset + 1, 28)
        let total = (0..<count).reduce(0.0) { $0 + shape[$1 % shape.count] }
        for index in 0..<count {
            let day = calendar.date(byAdding: .day, value: index, to: start) ?? start
            model.counter.days[DayKey.of(day)] = Int64(usedGB * DataPackage.bytesPerGB * shape[index % shape.count] / total)
        }
        // A day of readings, one every two minutes, with a pause where the Mac slept.
        var samples: [SimCardCore.Sample] = []
        for step in stride(from: 720, through: 0, by: -1) {
            let t = noon.addingTimeInterval(Double(-step) * 120)
            if (300...345).contains(step) { continue }
            let wave = sin(Double(step) / 23), slow = sin(Double(step) / 140)
            let battery = min(100, max(8, 60 + Int(slow * 32)))
            samples.append(SimCardCore.Sample(t: t, bars: min(5, max(1, 3 + Int((wave * 1.6).rounded()))), rsrp: -99 + Int(wave * 9),
                                              battery: battery, charging: cos(Double(step) / 140) < 0,
                                              down: max(0, 240_000 + wave * 210_000), up: max(0, 45_000 + slow * 30_000)))
        }
        for second in stride(from: 900, through: 0, by: -15) {
            let wave = sin(Double(second) / 70)
            samples.append(SimCardCore.Sample(t: noon.addingTimeInterval(Double(-second)), bars: 3, rsrp: -97, battery: 78, charging: true,
                                              down: max(0, 262_500 + wave * 190_000), up: max(0, 50_000 + wave * 20_000)))
        }
        model.history = History(samples: samples.sorted { $0.t < $1.t })
        let d = { (offset: Int) in DayKey.of(calendar.date(byAdding: .day, value: offset, to: noon) ?? noon) }
        model.places = [
            Place(name: "Harbour flat", latitude: 43.4623, longitude: -3.8100, days: (-15 ... -6).map(d), bytes: Int64(41.2 * DataPackage.bytesPerGB)),
            Place(name: "Library", latitude: 43.4712, longitude: -3.7985, days: [d(-9), d(-4)], bytes: Int64(2.3 * DataPackage.bytesPerGB)),
            Place(name: "Hill house", latitude: 43.4290, longitude: -3.8420, days: (-5 ... 0).map(d), bytes: Int64(15.3 * DataPackage.bytesPerGB)),
        ]
        model.placesOn = true
        model.messages = [
            TextMessage(id: "3", number: "Sample Mobile", text: "You have used 80 % of your data. Your package is valid until 24 March.",
                        date: noon.addingTimeInterval(-5400), unread: true, incoming: true),
            TextMessage(id: "2", number: "+34 600 000 000", text: "Hola! The key is under the blue pot. See you on Friday.",
                        date: noon.addingTimeInterval(-90_000), unread: false, incoming: true),
            TextMessage(id: "1", number: "22000", text: "SALDO", date: noon.addingTimeInterval(-200_000), unread: false, incoming: false),
        ]
        model.messagesReadAt = noon
        model.devices = [
            ConnectedDevice(name: "Kitchen iPad", mac: "02:00:00:00:00:01", ip: "192.168.188.101"),
            ConnectedDevice(name: "Blue phone", mac: "02:00:00:00:00:02", ip: "192.168.188.102"),
            ConnectedDevice(name: "", mac: "02:00:00:00:00:03", ip: "192.168.188.103"),
        ]
        model.devicesReadAt = noon
        model.codeAnswer = "Your balance is 4.20 EUR. Your package: 41.2 GB left, valid until 24.03."
        model.roamingAllowed = false
        model.networkChoice = .automatic
        // 0.2: invented past cards, devices, texts, hours, best spot and a speed test.
        model.package.cost = 15
        model.package.plan = "Sample Prepago L"
        model.package.textDate = start.addingTimeInterval(3600)
        let pastStart = calendar.date(byAdding: .day, value: startOffset - 28, to: noon) ?? noon
        let pastEnd = calendar.date(byAdding: .day, value: startOffset - 1, to: noon) ?? noon
        let olderStart = calendar.date(byAdding: .day, value: startOffset - 56, to: noon) ?? noon
        let olderEnd = calendar.date(byAdding: .day, value: startOffset - 29, to: noon) ?? noon
        model.pastCards = [
            PastCard(startDay: DayKey.of(pastStart), lastDay: DayKey.of(pastEnd), sizeGB: 100, usedBytes: Int64(96.4 * DataPackage.bytesPerGB), cost: 15, plan: "Sample Prepago L"),
            PastCard(startDay: DayKey.of(olderStart), lastDay: DayKey.of(olderEnd), sizeGB: 50, usedBytes: Int64(50 * DataPackage.bytesPerGB), cost: 10, plan: "Sample Prepago M"),
        ]
        let today = DayKey.of(noon)
        model.deviceCounter = DeviceCounter(lastSeen: [:], days: [today: ["02:00:00:00:00:02": Int64(1.9 * DataPackage.bytesPerGB),
                                                                         "02:00:00:00:00:01": Int64(0.6 * DataPackage.bytesPerGB),
                                                                         "02:00:00:00:00:03": 95 * 1_048_576]],
                                            names: ["02:00:00:00:00:01": "Kitchen iPad", "02:00:00:00:00:02": "Blue phone"])
        model.textNotes = ["12 Mar 09:14 \u{00B7} Vodafone's text: a new package of 100 GB until 24 Mar 2027; the count starts again from 25 Feb 2027",
                           "12 Mar 09:14 \u{00B7} Vodafone's texts: top-ups of 15.00 \u{20AC} for this card"]
        model.messages.insert(TextMessage(id: "4", number: "Vodafone", text: "VF Info: Tienes 100GB y minutos nacionales ilimitados hasta 24/03/2027",
                                          date: noon.addingTimeInterval(-1_300_000), unread: false, incoming: true), at: 0)
        model.messages.append(TextMessage(id: "5", number: "Vodafone", text: "VFInfo:Has realizado una recarga de 15.00 E el \(DayKey.of(start).split(separator: "-").reversed().joined(separator: "/")) a las 10:46",
                                          date: start.addingTimeInterval(3000), unread: false, incoming: true))
        model.translations = ["4": "VF Info: You have 100GB and unlimited national minutes until 24/03/2027"]
        let hourShape: [Double] = [0.1, 0.05, 0.02, 0.02, 0.03, 0.05, 0.2, 0.4, 0.6, 0.5, 0.7, 0.9, 0.8, 0.6, 0.5, 0.4, 0.6, 0.9, 1.2, 1.4, 1.1, 0.8, 0.5, 0.3]
        for (index, share) in hourShape.enumerated() {
            if let hour = calendar.date(byAdding: .hour, value: index - 23, to: noon) {
                model.counter.hours[UsageCounter.hourKey(hour, calendar)] = Int64(share * 300 * 1_048_576)
            }
        }
        model.spotSamples = (0..<60).map { second in
            SimCardCore.Sample(t: noon.addingTimeInterval(Double(second - 59)), bars: 3, rsrp: -104 + Int(Double(second) / 8), connected: true)
        }
        model.speed = SpeedResult(down: 12_400_000, up: 3_100_000, bytes: 21 * 1_048_576, at: noon.addingTimeInterval(-600))
        for index in model.places.indices { model.places[index].signalSum = [-98, -112, -105][index % 3] * 10; model.places[index].signalCount = 10 }
        return model
    }
}
