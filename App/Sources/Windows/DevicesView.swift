import SwiftUI
import SimCardCore

/// The Devices page: what is connected to the modem right now.
struct DevicesView: View {
    @ObservedObject var model: AppModel
    var scrolls = true

    @State private var shown: Set<String> = []
    @Environment(\.colorScheme) private var scheme

    private let hue = Palette.devices

    var body: some View {
        Group {
            if scrolls {
                ScrollView { page.padding(.trailing, 6) }
            } else {
                Color.clear.frame(maxHeight: .infinity).overlay(alignment: .top) {
                    page.fixedSize(horizontal: false, vertical: true)
                }.clipped()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(hue.ink(scheme).opacity(scheme == .dark ? 0.08 : 0.05))
        .onAppear { model.loadDevices() }
    }

    private var loggedIn: Bool { model.reading?.loggedIn == true }

    /// The same number as the list below it; before the list is read, the modem's own count.
    private var count: Int {
        model.devicesReadAt != nil || !model.devices.isEmpty ? model.devices.count : (model.reading?.devices ?? 0)
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 10) {
            head
            today
            if !loggedIn {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Type the modem\u{2019}s password in Settings to see the devices.").font(.callout)
                    AppButton(title: "Open Settings", hue: hue, id: "devicesOpenSettings") { model.showSettings() }
                }
            } else {
                AppButton(title: "Read again", hue: hue, full: false, id: "devicesReadAgain") { model.loadDevices() }
                if model.devices.isEmpty {
                    Text("No devices are connected to the modem.")
                        .font(.callout).foregroundStyle(.secondary)
                        .accessibilityIdentifier("devicesEmpty")
                } else {
                    VStack(spacing: 6) {
                        ForEach(model.devices) { row($0) }
                    }
                }
                Text("The modem lists the devices on its Wi-Fi. This Mac, if it is connected by the cable, may or may not be in the list.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var head: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Text("Connected devices").font(.headline)
            Text("\(count)").font(.headline)
                .padding(.horizontal, 8).padding(.vertical, 1)
                .background(Color.white.opacity(0.22), in: Capsule())
                .accessibilityIdentifier("devicesCount")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hue.card(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    // MARK: Data today

    private var today: some View {
        let ranking = model.deviceRanking
        let biggest = max(ranking.map(\.bytes).max() ?? 1, 1)
        return VStack(alignment: .leading, spacing: 6) {
            Text("Data today").font(.headline).foregroundStyle(hue.ink(scheme))
            if ranking.isEmpty {
                Text("Counting starts now; the figures grow as the devices use data.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("devicesTodayEmpty")
            } else {
                ForEach(Array(ranking.enumerated()), id: \.offset) { _, item in
                    let named = !item.name.isEmpty && item.name != "Unknown"
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(named ? item.name : "No name").font(.callout.weight(.semibold))
                                .foregroundStyle(named ? Color.primary : Color.secondary)
                            Text(Words.data(item.bytes)).font(.callout)
                        }
                        GeometryReader { g in
                            Capsule().fill(hue.card(scheme))
                                .frame(width: max(4, g.size.width * Double(item.bytes) / Double(biggest)))
                        }
                        .frame(height: 5)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("deviceToday-\(item.mac)")
                }
                Text("Counted by the modem for each device since the app first saw it; the first day may be short.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hue.pale(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("devicesToday")
    }

    private func row(_ d: ConnectedDevice) -> some View {
        let named = !d.name.isEmpty && d.name != "Unknown"
        return VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                MarkView(mark: .devices, size: 14).foregroundStyle(hue.ink(scheme))
                Text(named ? d.name : "No name").font(.callout.weight(.semibold))
                    .foregroundStyle(named ? Color.primary : Color.secondary)
                Text(d.ip).font(.caption).foregroundStyle(.secondary)
            }
            if shown.contains(d.id) {
                HStack(spacing: 8) {
                    Text("Hardware address \(d.mac)").font(.caption).foregroundStyle(.secondary).textSelection(.enabled)
                    smallButton("Hide", id: "deviceHide-\(d.id)") { shown.remove(d.id) }
                }
            } else {
                smallButton("Show hardware address", id: "deviceShow-\(d.id)") { shown.insert(d.id) }
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(scheme == .dark ? Color.white.opacity(0.07) : Color.white, in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .accessibilityIdentifier("device-\(d.id)")
    }

    private func smallButton(_ title: String, id: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(hue.ink(scheme))
                .padding(.horizontal, 8).padding(.vertical, 2)
                .background(hue.pale(scheme), in: RoundedRectangle(cornerRadius: 5, style: .continuous))
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id)
    }
}
