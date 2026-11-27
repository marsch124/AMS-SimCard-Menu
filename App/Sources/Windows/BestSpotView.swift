import SimCardCore
import SwiftUI

/// The Best spot page: the signal read every second while the page is open, to find the place in the room where
/// it is best; and below it the speed test (pink = speed).
struct BestSpotView: View {
    @ObservedObject var model: AppModel
    var scrolls = true
    @Environment(\.colorScheme) private var scheme

    private let minus = "\u{2212}"

    var body: some View {
        Group {
            if scrolls { ScrollView { page.padding(12) } } else { page.padding(12) }
        }
        .onAppear { model.spotOpen = true }
        .onDisappear { model.spotOpen = false }
    }

    private var page: some View {
        VStack(alignment: .leading, spacing: scrolls ? 10 : 8) {
            spotCard
            speedCard
        }
    }

    private func dBm(_ rsrp: Int) -> String { rsrp < 0 ? "\(minus)\(-rsrp) dBm" : "\(rsrp) dBm" }

    private func clock(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss"
        return f.string(from: date)
    }

    private func head(_ title: String, mark: Mark, hue: Hue, line: String, id: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 6) {
                MarkView(mark: mark, size: 16, stroke: 2.1)
                Text(title).font(.headline)
                Spacer(minLength: 0)
            }
            Text(line).font(.callout).fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(Color.white)
        .padding(.horizontal, 12).padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(hue.card(scheme))
        .accessibilityIdentifier(id)
    }

    // MARK: The spot

    private enum Trend { case better, worse, same }

    /// The last 5 seconds against the 10 before them, in dBm; nil until there are readings for both.
    private var trend: Trend? {
        guard let now = model.spotSamples.last?.t else { return nil }
        let recent = model.spotSamples.filter { $0.t > now.addingTimeInterval(-5) }.compactMap(\.rsrp)
        let before = model.spotSamples.filter { $0.t <= now.addingTimeInterval(-5) && $0.t > now.addingTimeInterval(-15) }.compactMap(\.rsrp)
        guard !recent.isEmpty, !before.isEmpty else { return nil }
        let change = Double(recent.reduce(0, +)) / Double(recent.count) - Double(before.reduce(0, +)) / Double(before.count)
        return change > 2 ? .better : (change < -2 ? .worse : .same)
    }

    private var spotCard: some View {
        let last = model.spotSamples.last
        let rsrp = last?.rsrp
        let signal = Palette.signal
        return VStack(alignment: .leading, spacing: 0) {
            head("Best spot", mark: .signal, hue: signal,
                 line: "Move the modem slowly around the room. The figure is read every second: higher (nearer zero) is better.",
                 id: "spot-head")
            VStack(alignment: .leading, spacing: scrolls ? 6 : 3) {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(rsrp.map(dBm) ?? "\u{2013}").font(.system(size: scrolls ? 54 : 40, weight: .semibold, design: .rounded))
                        .foregroundStyle(signal.ink(scheme)).lineLimit(1).minimumScaleFactor(0.6)
                        .accessibilityIdentifier("spot-figure")
                    VStack(alignment: .leading, spacing: 0) {
                        Text(Words.signalWord(rsrp: rsrp)).font(.title3.weight(.semibold)).foregroundStyle(signal.ink(scheme))
                        Text(Words.bars(last?.bars)).font(.callout).foregroundStyle(.secondary)
                    }
                    // The trend stands right beside the figure, not at the far edge (his rule).
                    trendView.padding(.leading, 14)
                    Spacer(minLength: 0)
                }
                if model.spotSamples.count < 2 {
                    Text("Reading the signal\u{2026} If nothing appears, type the modem\u{2019}s password in Settings.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                SpotLine(samples: model.spotSamples, ink: signal.ink(scheme), height: scrolls ? 70 : 40)
                    .accessibilityIdentifier("spot-line")
                if let best = model.spotSamples.filter({ $0.rsrp != nil }).max(by: { ($0.rsrp ?? 0) < ($1.rsrp ?? 0) }), let value = best.rsrp {
                    Text("The best reading in this minute: \(dBm(value)) at \(clock(best.t)) \u{2013} put the modem back there.")
                        .font(.caption).foregroundStyle(.secondary).accessibilityIdentifier("spot-best")
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(signal.ink(scheme).opacity(scheme == .dark ? 0.10 : 0.06))
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("spot-card")
    }

    @ViewBuilder private var trendView: some View {
        let signal = Palette.signal.ink(scheme)
        HStack(spacing: 6) {
            switch trend {
            case .better:
                TrendArrow(up: true).stroke(signal, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)).frame(width: 18, height: 22)
                Text("Better").font(.title2.weight(.semibold)).foregroundStyle(signal)
            case .worse:
                TrendArrow(up: false).stroke(Color.secondary, style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round)).frame(width: 18, height: 22)
                Text("Worse").font(.title2.weight(.semibold)).foregroundStyle(Color.secondary)
            case .same:
                Text("About the same").font(.title3.weight(.medium)).foregroundStyle(Color.secondary)
            case nil:
                EmptyView()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("spot-trend")
    }

    // MARK: The speed test

    private var speedCard: some View {
        let speed = Palette.speed
        return VStack(alignment: .leading, spacing: 0) {
            head("Speed test", mark: .speed, hue: speed,
                 line: "Measures the real speed of the mobile internet for about 12 seconds. Each test uses about 10 to 30 MB of your package.",
                 id: "speed-head")
            VStack(alignment: .leading, spacing: 6) {
                if model.speedBusy {
                    AppButton(title: "Testing\u{2026} about 12 seconds", hue: speed, full: false, id: "speed-run") {}
                        .allowsHitTesting(false)
                } else {
                    AppButton(title: "Test the speed", hue: speed, mark: .speed, id: "speed-run") { model.runSpeedTest() }
                }
                if let result = model.speed {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Down \(Words.speed(result.down / 8)) \u{00B7} Up \(Words.speed(result.up / 8))")
                            .font(.system(size: scrolls ? 24 : 20, weight: .semibold, design: .rounded))
                            .foregroundStyle(speed.ink(scheme)).accessibilityIdentifier("speed-result")
                        Text("used \(Words.data(result.bytes)) \u{00B7} \(Self.hhmm(result.at))")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if let problem = model.speedProblem {
                    Text(problem).font(.callout).foregroundStyle(Palette.needsYou.ink(scheme)).accessibilityIdentifier("speed-problem")
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(speed.ink(scheme).opacity(scheme == .dark ? 0.10 : 0.06))
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityIdentifier("speed-card")
    }

    private static func hhmm(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm"
        return f.string(from: date)
    }
}

/// An arrow drawn as a shape: up or down.
private struct TrendArrow: Shape {
    let up: Bool
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let x = rect.midX, top = rect.minY + 1, bottom = rect.maxY - 1
        let (tip, tail) = up ? (top, bottom) : (bottom, top)
        let wing: CGFloat = up ? 6 : -6
        p.move(to: CGPoint(x: x, y: tail)); p.addLine(to: CGPoint(x: x, y: tip))
        p.move(to: CGPoint(x: x - 6.5, y: tip + wing)); p.addLine(to: CGPoint(x: x, y: tip)); p.addLine(to: CGPoint(x: x + 6.5, y: tip + wing))
        return p
    }
}

/// The last 60 seconds of the signal as a slim line, with the best reading marked by a dot.
private struct SpotLine: View {
    let samples: [Sample]
    let ink: Color
    let height: CGFloat

    var body: some View {
        Canvas { context, size in
            var base = Path()
            base.move(to: CGPoint(x: 0, y: size.height - 0.5)); base.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
            context.stroke(base, with: .color(Color.primary.opacity(0.12)), lineWidth: 0.5)
            guard let now = samples.last?.t else { return }
            let points = samples.compactMap { s in s.rsrp.map { (s.t, Double($0)) } }
            guard !points.isEmpty else { return }
            // The scale follows the readings (at least 20 dB tall) so small moves are seen.
            let lo = min(points.map(\.1).min()!, -110), hi = max(points.map(\.1).max()!, lo + 20)
            func x(_ t: Date) -> CGFloat { size.width - CGFloat(now.timeIntervalSince(t) / 60) * size.width }
            func y(_ v: Double) -> CGFloat { size.height - 3 - CGFloat((v - lo) / (hi - lo)) * (size.height - 6) }
            var line = Path()
            for (i, point) in points.enumerated() {
                let c = CGPoint(x: x(point.0), y: y(point.1))
                if i == 0 { line.move(to: c) } else { line.addLine(to: c) }
            }
            context.stroke(line, with: .color(ink), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round))
            if let best = points.max(by: { $0.1 < $1.1 }) {
                context.fill(Path(ellipseIn: CGRect(x: x(best.0) - 3, y: y(best.1) - 3, width: 6, height: 6)), with: .color(ink))
            }
        }
        .frame(height: height)
    }
}
