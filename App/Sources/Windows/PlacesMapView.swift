import MapKit
import SimCardCore
import SwiftUI

/// The Map page: where the SIM card was used. The modem has no GPS; the Mac notes its own position while it
/// is on the modem, when "Note places" is on.
struct PlacesMapView: View {
    @ObservedObject var model: AppModel
    var scrolls = true

    @Environment(\.colorScheme) private var scheme
    @State private var position: MapCameraPosition = .automatic
    private enum Edit: Equatable { case rename(UUID), forget(UUID) }
    @State private var edit: Edit?
    @State private var draft = ""

    var body: some View {
        if scrolls {
            ScrollView { page.padding(12) }
        } else {
            page.padding(12)
        }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: 8) {
            if model.placesOn { onPage } else { offPage }
        }
    }

    // MARK: Head card

    private func head(_ count: String?) -> some View {
        HStack(spacing: 6) {
            MarkView(mark: .map, size: 16, stroke: 2.1)
            Text("Places").font(.headline)
            if let count { Text(count).font(.headline.weight(.regular)).opacity(0.9) }
            Spacer(minLength: 0)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .background(Palette.places.card(scheme), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("places-head")
    }

    // MARK: Switched off

    private var offPage: some View {
        VStack(alignment: .leading, spacing: 10) {
            head(nil)
            Text("The app can note where the Mac is while it uses this modem, and show each place here with the days and the data used there. The Mac asks you once whether the app may use Location. Places stay on this Mac.")
                .font(.body).fixedSize(horizontal: false, vertical: true)
            AppButton(title: "Note places from now on", hue: Palette.places, mark: .map, id: "places-note-on") {
                model.placesOn = true
            }
        }
    }

    // MARK: Switched on

    private var places: [Place] { model.places }

    private var onPage: some View {
        VStack(alignment: .leading, spacing: 8) {
            head("\(places.count)")
            mapBox
            if places.isEmpty {
                Text("No place noted yet. The first one appears a few minutes after the Mac knows where it is.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("places-empty")
            } else {
                VStack(spacing: 0) {
                    ForEach(Array(places.enumerated()), id: \.element.id) { index, place in
                        if index > 0 { Divider() }
                        row(place)
                    }
                }
                if places.contains(where: { $0.signal != nil }) {
                    Text("The purple figure is the average signal at that place.")
                        .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("places-signal-note")
                }
            }
        }
        .onAppear { fitAll() }
        .onChange(of: places.count) { _, _ in fitAll() }
    }

    private var mapHeight: CGFloat { scrolls ? 250 : 150 }
    private var maxBytes: Double { Double(max(places.map(\.bytes).max() ?? 1, 1)) }

    /// Pin size grows with the data used there.
    private func diameter(_ place: Place) -> CGFloat { 12 + 18 * CGFloat((Double(max(place.bytes, 0)) / maxBytes).squareRoot()) }

    @ViewBuilder
    private var mapBox: some View {
        Group {
            if scrolls {
                Map(position: $position) {
                    ForEach(places) { place in
                        Annotation("", coordinate: CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)) {
                            pin(place)
                        }
                    }
                }
                .mapControls { MapZoomStepper() }
            } else {
                placeholderGround
            }
        }
        .frame(height: mapHeight)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(alignment: .topTrailing) {
            if scrolls && places.count > 1 {
                AppButton(title: "Show all", hue: Palette.places, full: false, id: "places-show-all") { fitAll() }.padding(6)
            }
        }
        .accessibilityIdentifier("places-map")
    }

    private func pin(_ place: Place) -> some View {
        let size = diameter(place)
        let isHere = model.here?.id == place.id
        return ZStack {
            if isHere {
                Circle().stroke(Palette.places.card(scheme), lineWidth: 2).frame(width: size + 12, height: size + 12)
            }
            Circle().fill(Palette.places.card(scheme)).frame(width: size, height: size)
                .overlay(Circle().stroke(Color.white, lineWidth: 1.5))
        }
        .overlay(alignment: .bottom) {
            if let signal = place.signal {
                Text("\(Self.dBm(signal))")
                    .font(.caption2.weight(.semibold)).foregroundStyle(Palette.signal.ink(scheme))
                    .padding(.horizontal, 4).padding(.vertical, 1)
                    .background(Palette.signal.pale(scheme).opacity(1), in: Capsule())
                    .background(Color(nsColor: .windowBackgroundColor).opacity(0.85), in: Capsule())
                    .fixedSize().offset(y: size / 2 + 11)
                    .accessibilityIdentifier("place-signal-\(place.id.uuidString)")
            }
        }
        .overlay(alignment: .top) {
            if isHere {
                Text("here now").font(.caption2.weight(.semibold)).foregroundStyle(Color.white)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Palette.places.card(scheme), in: Capsule())
                    .fixedSize().offset(y: -(size / 2 + 22))
            }
        }
        .accessibilityIdentifier("place-pin-\(place.id.uuidString)")
    }

    /// For pictures: a plain ground with the place dots at their relative positions.
    private var placeholderGround: some View {
        GeometryReader { geo in
            let lats = places.map(\.latitude), lons = places.map(\.longitude)
            let latMin = lats.min() ?? 0, latSpan = max((lats.max() ?? 0) - latMin, 0.0001)
            let lonMin = lons.min() ?? 0, lonSpan = max((lons.max() ?? 0) - lonMin, 0.0001)
            let pad: CGFloat = 36
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Palette.places.pale(scheme))
                ForEach(places) { place in
                    let x = places.count == 1 ? geo.size.width / 2 : pad + CGFloat((place.longitude - lonMin) / lonSpan) * (geo.size.width - 2 * pad)
                    let y = places.count == 1 ? geo.size.height / 2 : geo.size.height - pad - CGFloat((place.latitude - latMin) / latSpan) * (geo.size.height - 2 * pad)
                    pin(place).position(x: x, y: y)
                }
            }
        }
    }

    private func fitAll() {
        guard !places.isEmpty else { position = .automatic; return }
        let lats = places.map(\.latitude), lons = places.map(\.longitude)
        let center = CLLocationCoordinate2D(latitude: (lats.min()! + lats.max()!) / 2, longitude: (lons.min()! + lons.max()!) / 2)
        let span = MKCoordinateSpan(latitudeDelta: max((lats.max()! - lats.min()!) * 1.5, 0.01),
                                    longitudeDelta: max((lons.max()! - lons.min()!) * 1.5, 0.01))
        position = .region(MKCoordinateRegion(center: center, span: span))
    }

    private func centre(on place: Place) {
        let center = CLLocationCoordinate2D(latitude: place.latitude, longitude: place.longitude)
        withAnimation { position = .region(MKCoordinateRegion(center: center, span: MKCoordinateSpan(latitudeDelta: 0.02, longitudeDelta: 0.02))) }
    }

    // MARK: The list

    private static func dayWords(_ key: String) -> String {
        guard let date = DayKey.date(key) else { return key }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "d MMM"
        return f.string(from: date)
    }

    private static func dBm(_ rsrp: Int) -> String { rsrp < 0 ? "\u{2212}\(-rsrp) dBm" : "\(rsrp) dBm" }

    /// "signal −105 dBm good", in purple; nothing before the first reading.
    private func signalLine(_ place: Place) -> Text? {
        guard let signal = place.signal else { return nil }
        return Text("signal \(Self.dBm(signal)) \(Words.signalWord(rsrp: signal))").foregroundStyle(Palette.signal.ink(scheme))
    }

    private func figure(_ place: Place) -> String {
        let n = place.days.count
        return "\(n) \(n == 1 ? "day" : "days") \u{00B7} \(Words.data(place.bytes))"
    }

    private func range(_ place: Place) -> String {
        let sorted = place.days.sorted()
        guard let first = sorted.first, let last = sorted.last else { return "" }
        return first == last ? Self.dayWords(first) : "\(Self.dayWords(first)) \u{2013} \(Self.dayWords(last))"
    }

    @ViewBuilder
    private func row(_ place: Place) -> some View {
        let name = place.name.isEmpty ? "Unnamed place" : place.name
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Button { centre(on: place) } label: {
                    VStack(alignment: .leading, spacing: 1) {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(name).font(.body.weight(.semibold)).foregroundStyle(Palette.places.ink(scheme))
                            if let signal = signalLine(place) { Text(figure(place)).font(.body) + Text(" \u{00B7} ").font(.body) + signal.font(.body) }
                            else { Text(figure(place)).font(.body) }
                        }
                        Text(range(place)).font(.caption).foregroundStyle(.secondary)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("place-row-\(place.id.uuidString)")
                Spacer(minLength: 8)
                if edit == nil || (edit != .rename(place.id) && edit != .forget(place.id)) {
                    AppButton(title: "Rename", hue: Palette.places, full: false, id: "place-rename-\(place.id.uuidString)") {
                        draft = place.name
                        edit = .rename(place.id)
                    }
                    AppButton(title: "Forget", hue: Palette.danger, full: false, id: "place-forget-\(place.id.uuidString)") {
                        edit = .forget(place.id)
                    }
                }
            }
            if edit == .rename(place.id) {
                HStack(spacing: 8) {
                    TextField("Name of the place", text: $draft)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("place-name-field")
                        .onSubmit { saveName(place) }
                    AppButton(title: "Cancel", hue: Palette.places, full: false, id: "place-rename-cancel") { edit = nil }
                        .keyboardShortcut(.cancelAction)
                    AppButton(title: "Save", hue: Palette.places, id: "place-rename-save") { saveName(place) }
                }
            }
            if edit == .forget(place.id) {
                HStack(spacing: 8) {
                    Text("Forget this place? Its days and data go from the map. The count of the package does not change.")
                        .font(.callout).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 4)
                    AppButton(title: "Cancel", hue: Palette.places, full: false, id: "place-forget-cancel") { edit = nil }
                        .keyboardShortcut(.cancelAction)
                    AppButton(title: "Forget", hue: Palette.danger, id: "place-forget-confirm") {
                        model.forgetPlace(place.id)
                        edit = nil
                    }
                }
            }
        }
        .padding(.vertical, 6)
    }

    private func saveName(_ place: Place) {
        model.renamePlace(place.id, to: draft.trimmingCharacters(in: .whitespaces))
        edit = nil
    }
}
