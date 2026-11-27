import SimCardCore
import SwiftUI

/// The panel under the mark in the menu bar: the data card, four tiles, four buttons and the ways into the
/// SimCard window. Everything is one click away (his pick 5, 27 Nov 2026).
struct PanelView: View {
    @ObservedObject var model: AppModel
    var openSettings: () -> Void = {}
    var close: () -> Void = {}
    @Environment(\.colorScheme) private var scheme
    /// The button that is asking "are you sure?".
    @State private var asking: Ask?

    enum Ask { case restart, turnOff }

    static let width: CGFloat = 320

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            header
            notice
            dataCard
            tiles
            if let asking { confirm(asking) } else { buttons }
            if model.work != .none {
                Text(model.work.words).font(.caption.weight(.medium)).foregroundStyle(Palette.data.ink(scheme))
                    .accessibilityIdentifier("workLine")
            }
            if let problem = model.problem {
                Text(problem).font(.caption).foregroundStyle(Palette.needsYou.ink(scheme))
                    .fixedSize(horizontal: false, vertical: true).accessibilityIdentifier("problemLine")
            }
            links
            Text(footer).font(.system(size: 10)).foregroundStyle(.secondary).accessibilityIdentifier("footerLine")
        }
        .padding(12)
        .frame(width: Self.width)
        // The panel never takes the keyboard, so no button wears the keyboard's ring.
        .focusEffectDisabled()
        .accessibilityIdentifier("panel")
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 7) {
            AppTile(size: 22)
            Text("AMS SimCard Menu").font(.headline)
            Text(AppInfo.version).font(.caption).foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Button(action: openSettings) {
                MarkView(mark: .gear, size: 17).foregroundStyle(Palette.main.ink(scheme))
                    .frame(width: 26, height: 24).contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .help("Settings")
            .accessibilityLabel("Settings")
            .accessibilityIdentifier("settingsButton")
        }
    }

    /// What needs you, or why the mark is grey; nothing while all is well.
    @ViewBuilder private var notice: some View {
        switch model.mark {
        case .fine: EmptyView()
        case .off(let why):
            VStack(alignment: .leading, spacing: 2) {
                Text(why).font(.callout.weight(.semibold))
                if !model.reachable {
                    Text("Is it switched on, and on this Mac by cable or by its Wi-Fi?").font(.caption).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityIdentifier("offNote")
        case .needsYou(let reasons):
            VStack(alignment: .leading, spacing: 4) {
                ForEach(reasons, id: \.self) { reason in
                    Text(reason).font(.callout.weight(.semibold)).foregroundStyle(Palette.needsYou.ink(scheme))
                        .fixedSize(horizontal: false, vertical: true)
                }
                if !model.passwordSet || model.wrongPassword {
                    AppButton(title: "Open Settings", hue: Palette.needsYou, id: "noticeSettings", action: openSettings)
                }
            }
            .padding(8).frame(maxWidth: .infinity, alignment: .leading)
            .background(Palette.needsYou.pale(scheme), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            .accessibilityIdentifier("needsYouNote")
        }
    }

    // MARK: The data card

    private var dataCard: some View {
        let state = model.packageState
        let fill = state.over ? Palette.danger.card(scheme) : Palette.data.card(scheme)
        return VStack(alignment: .leading, spacing: 4) {
            Text(model.sizeSet ? "Data left" : "Data used").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.9))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(Words.data(model.sizeSet ? (state.leftBytes ?? 0) : state.usedBytes))
                    .font(.system(size: 28, weight: .semibold, design: .rounded)).foregroundStyle(.white)
                    .accessibilityIdentifier("dataFigure")
                if model.sizeSet {
                    Text("of \(Words.size(model.package.sizeGB))").font(.callout).foregroundStyle(.white.opacity(0.9))
                }
            }
            if let share = state.share {
                GeometryReader { box in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.28))
                        Capsule().fill(Color.white).frame(width: max(5, box.size.width * min(max(1 - share, 0), 1)))
                    }
                }
                .frame(height: 5)
                .accessibilityIdentifier("dataBar")
            }
            Text(Words.packageLine(state)).font(.caption.weight(.medium)).foregroundStyle(.white)
                .accessibilityIdentifier("packageLine")
            if !model.sizeSet {
                Text("No package size set. Set it under New card.").font(.caption).foregroundStyle(.white.opacity(0.9))
            }
        }
        .padding(.horizontal, 12).padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(fill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("dataCard")
    }

    // MARK: Four tiles

    private var tiles: some View {
        let r = model.reachable ? model.reading : nil
        let battery = r.flatMap(Words.battery)
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                tile("Signal", mark: .signal, hue: Palette.signal,
                     value: r.map { $0.connected || $0.signalBars != nil ? "\(Words.network($0.networkType)) \u{00B7} \(Words.bars($0.signalBars))" : "\u{2013}" } ?? "\u{2013}",
                     small: r.map { [$0.provider, $0.roaming ? "roaming" : ""].filter { !$0.isEmpty }.joined(separator: " \u{00B7} ") } ?? "",
                     id: "tileSignal") { model.showWindow(.spot) }
                tile("Battery", mark: .battery, hue: Palette.battery,
                     value: battery ?? (r?.charging == true ? "Charging" : "\u{2013}"),
                     small: battery != nil ? (r?.charging == true ? "charging" : "") : (r != nil ? "the modem gives no level" : ""),
                     id: "tileBattery") { model.showWindow(.graphs) }
            }
            HStack(spacing: 6) {
                tile("Speed down", mark: .speed, hue: Palette.speed,
                     value: Words.speed(r?.connected == true ? r?.downSpeed : nil),
                     small: r?.connected == true && r?.upSpeed != nil ? "up \(Words.speed(r?.upSpeed))" : "",
                     id: "tileSpeed") { model.showWindow(.graphs) }
                tile("Devices", mark: .devices, hue: Palette.devices,
                     // The list, once read, and the count say the same: one number for one thing.
                     value: (model.devicesReadAt != nil ? model.devices.count : r?.devices).map { "\($0) connected" } ?? "\u{2013}",
                     small: r?.wifiOn == false ? "Wi-Fi is off" : "",
                     id: "tileDevices") { model.showWindow(.devices) }
            }
        }
    }

    private func tile(_ name: String, mark: Mark, hue: Hue, value: String, small: String, id: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: { close(); action() }) {
            VStack(alignment: .leading, spacing: 1) {
                HStack(spacing: 4) {
                    MarkView(mark: mark, size: 13, stroke: 2.1)
                    Text(name).font(.caption.weight(.semibold))
                }
                .foregroundStyle(hue.ink(scheme))
                Text(value).font(.callout.weight(.semibold)).foregroundStyle(.primary).lineLimit(1).minimumScaleFactor(0.8)
                Text(small.isEmpty ? " " : small).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(.horizontal, 9).padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(hue.pale(scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .help(id == "tileDevices" ? "Opens the list of devices" : (id == "tileSignal" ? "Opens Best spot: the signal every second" : "Opens the graphs"))
        .accessibilityIdentifier(id)
    }

    // MARK: Four buttons

    private var buttons: some View {
        let r = model.reachable ? model.reading : nil
        let usable = r?.loggedIn == true && model.work == .none
        let internetOn = r?.connected == true
        let wifiOn = r?.wifiOn != false
        // While the modem does not answer, or keeps the Wi-Fi's state to itself, the buttons claim nothing.
        let internetKnown = r != nil, wifiKnown = r?.wifiOn != nil
        return VStack(spacing: 6) {
            HStack(spacing: 6) {
                bigButton(!internetKnown ? "Internet" : (internetOn ? "Internet is on" : "Internet is off"),
                          !internetKnown ? "not known" : (internetOn ? "click to switch it off" : "click to switch it on"),
                          mark: .globe, hue: Palette.data, full: internetKnown && internetOn, id: "internetButton") { model.setInternet(on: !internetOn) }
                bigButton(!wifiKnown ? "Wi-Fi" : (wifiOn ? "Wi-Fi is on" : "Wi-Fi is off"),
                          !wifiKnown ? "not known" : (wifiOn ? "click to switch it off" : "click to switch it on"),
                          mark: .wifi, hue: Palette.devices, full: wifiKnown && wifiOn, id: "wifiButton") { model.setWifi(on: !wifiOn) }
            }
            HStack(spacing: 6) {
                bigButton("Restart modem", "takes about a minute", mark: .restart, hue: Palette.data, full: false, id: "restartButton") { asking = .restart }
                bigButton("Turn modem off", "on again by its button", mark: .power, hue: Palette.danger, full: false, id: "turnOffButton") { asking = .turnOff }
            }
        }
        .opacity(usable ? 1 : 0.45)
        .allowsHitTesting(usable)
    }

    private func bigButton(_ title: String, _ small: String, mark: Mark, hue: Hue, full: Bool, id: String,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 7) {
                MarkView(mark: mark, size: 17, stroke: 2.0)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title).font(.callout.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.85)
                    Text(small).font(.system(size: 10)).opacity(0.9).lineLimit(1).minimumScaleFactor(0.85)
                }
                Spacer(minLength: 0)
            }
            .foregroundStyle(full ? Color.white : hue.ink(scheme))
            .padding(.horizontal, 9).frame(height: 38)
            .frame(maxWidth: .infinity)
            .background(full ? hue.card(scheme) : hue.pale(scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }

    private func confirm(_ ask: Ask) -> some View {
        let restart = ask == .restart
        return VStack(alignment: .leading, spacing: 6) {
            Text(restart ? "Restart the modem?" : "Turn the modem off?").font(.callout.weight(.semibold))
            Text(restart ? "The internet is away for about a minute, for every device on the modem."
                         : "The internet stops for every device. You can only turn the modem on again with its own button.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 6) {
                Spacer(minLength: 0)
                AppButton(title: "Cancel", hue: Palette.data, full: false, id: "confirmCancel") { asking = nil }
                    .keyboardShortcut(.cancelAction)
                AppButton(title: restart ? "Restart" : "Turn off", hue: restart ? Palette.data : Palette.danger, id: "confirmDo") {
                    asking = nil
                    if restart { model.restart() } else { model.turnOff() }
                }
            }
        }
        .padding(9).frame(maxWidth: .infinity, alignment: .leading)
        .background((restart ? Palette.data : Palette.danger).pale(scheme), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityIdentifier("confirmBox")
    }

    // MARK: The ways into the window

    private var links: some View {
        VStack(spacing: 5) {
            HStack(spacing: 5) {
                link(model.unread > 0 ? "Messages \(model.unread)" : "Messages", .message, Palette.messages, .messages)
                link("Balance code", .code, Palette.messages, .code)
                link("New card", .newCard, Palette.data, .newCard)
            }
            HStack(spacing: 5) {
                link("Graphs", .graphs, Palette.data, .graphs)
                link("Map", .map, Palette.places, .map)
                link("Devices", .devices, Palette.devices, .devices)
            }
        }
    }

    private func link(_ title: String, _ mark: Mark, _ hue: Hue, _ section: Section) -> some View {
        Button(action: { close(); model.showWindow(section) }) {
            HStack(spacing: 4) {
                MarkView(mark: mark, size: 13, stroke: 2.1)
                Text(title).font(.caption.weight(.semibold)).lineLimit(1).minimumScaleFactor(0.85)
            }
            .foregroundStyle(hue.ink(scheme))
            .frame(maxWidth: .infinity).frame(height: 24)
            .background(hue.pale(scheme), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier("link-\(section.id)")
    }

    private var footer: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        let read = model.readAt.map { "Read \(formatter.string(from: $0))" } ?? "Not read yet"
        return "\(read) \u{00B7} modem \(model.modemAddress)"
    }
}
