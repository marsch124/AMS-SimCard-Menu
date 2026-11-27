import SimCardCore
import SwiftUI

// The Graphs page: data used per day (blue), speed (pink), signal (purple), battery (green).
// Drawn by hand with Canvas, in the manner of the Fan Menu: level lines, the figure where the pointer is in the
// heading, a gap with a grey word where nothing was read.

/// One line (or area) in a time graph.
private struct GraphSeries {
    var color: Color
    var width: CGFloat = 1.6
    var fill: Color?
    var step = false
    let value: (Sample) -> Double?
}

/// A level line with its words, at the left.
private struct GraphLevel {
    let value: Double
    let words: String
    var above = true
}

private let graphMinus = "\u{2212}"

private func graphHHMM(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm"
    return f.string(from: date)
}

private func graphHHMMSS(_ date: Date) -> String {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "HH:mm:ss"
    return f.string(from: date)
}

private func graphDBm(_ rsrp: Int) -> String { rsrp < 0 ? "\(graphMinus)\(-rsrp) dBm" : "\(rsrp) dBm" }

/// One graph card: a coloured heading with the figure beside it, and the drawing on a faintly tinted ground.
private struct GraphCard<Content: View>: View {
    let hue: Hue
    let mark: Mark
    let heading: String
    let id: String
    @ViewBuilder var content: Content
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                MarkView(mark: mark, size: 15, stroke: 2.1)
                Text(heading).font(.callout.weight(.semibold)).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .foregroundStyle(Color.white)
            .padding(.horizontal, 10).padding(.vertical, 5)
            .background(hue.card(scheme))
            VStack(alignment: .leading, spacing: 3) { content }
                .padding(.horizontal, 10).padding(.top, 6).padding(.bottom, 6)
                .background(hue.ink(scheme).opacity(scheme == .dark ? 0.10 : 0.06))
        }
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(id)
    }
}

/// A graph over time: lines, level lines, pale stretches, gaps, hour figures, the pointer.
private struct GraphTime: View {
    let samples: [Sample]
    let now: Date
    let span: Double
    let range: ClosedRange<Double>
    let series: [GraphSeries]
    var levels: [GraphLevel] = []
    /// Pale stretches behind the lines, with one word.
    var bands: [ClosedRange<Date>] = []
    var bandWord: String?
    let tickEvery: Double
    var topLeft: String?
    var plotHeight: CGFloat = 74
    let hue: Hue
    @Binding var hover: Double?
    let id: String
    @Environment(\.colorScheme) private var scheme

    private var from: Date { now.addingTimeInterval(-span) }

    /// The reading nearest to a place along the graph (0...1), when one is near enough.
    static func nearest(_ samples: [Sample], at fraction: Double, now: Date, span: Double) -> Sample? {
        let t = now.addingTimeInterval(-span + fraction * span)
        let best = samples.min { abs($0.t.timeIntervalSince(t)) < abs($1.t.timeIntervalSince(t)) }
        guard let best, abs(best.t.timeIntervalSince(t)) <= History.pause else { return nil }
        return best
    }

    private func px(_ t: Date, _ w: CGFloat) -> CGFloat { CGFloat(t.timeIntervalSince(from) / span) * w }
    private func py(_ v: Double, _ h: CGFloat) -> CGFloat {
        let f = (min(max(v, range.lowerBound), range.upperBound) - range.lowerBound) / (range.upperBound - range.lowerBound)
        return h - 3 - CGFloat(f) * (h - 6)
    }

    /// The unbroken pieces of one series: a gap in time or a missing value starts a new piece.
    private func pieces(_ s: GraphSeries) -> [[(Date, Double)]] {
        var out: [[(Date, Double)]] = []
        for run in History.runs(samples) {
            var cur: [(Date, Double)] = []
            for sample in run {
                if let v = s.value(sample) { cur.append((sample.t, v)) }
                else if !cur.isEmpty { out.append(cur); cur = [] }
            }
            if !cur.isEmpty { out.append(cur) }
        }
        return out
    }

    /// Stretches without readings: before the first, between runs, after the last.
    private var gaps: [(Date, Date)] {
        let runs = History.runs(samples)
        guard let first = runs.first?.first, let last = runs.last?.last else { return [] }
        var out: [(Date, Date)] = [(from, first.t)]
        for i in 1..<max(runs.count, 1) where i < runs.count { out.append((runs[i - 1].last!.t, runs[i].first!.t)) }
        out.append((last.t, now))
        return out.filter { $0.1.timeIntervalSince($0.0) > History.pause }
    }

    private var ticks: [Date] {
        let cal = Calendar.current
        let dayStart = cal.startOfDay(for: from)
        let first = (from.timeIntervalSince(dayStart) / tickEvery).rounded(.up) * tickEvery
        var out: [Date] = []
        var t = dayStart.addingTimeInterval(first)
        while t <= now { out.append(t); t = t.addingTimeInterval(tickEvery) }
        return out
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                ZStack(alignment: .topLeading) {
                    ForEach(bands.indices, id: \.self) { i in
                        let left = max(px(bands[i].lowerBound, w), 0), right = min(px(bands[i].upperBound, w), w)
                        Rectangle().fill(Palette.battery.pale(scheme)).frame(width: max(right - left, 1), height: h).offset(x: left)
                    }
                    Canvas { context, size in
                        for level in levels {
                            var p = Path()
                            let y = py(level.value, size.height)
                            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
                            context.stroke(p, with: .color(hue.ink(scheme).opacity(0.4)),
                                           style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 3]))
                        }
                        var base = Path()
                        base.move(to: CGPoint(x: 0, y: size.height - 0.5)); base.addLine(to: CGPoint(x: size.width, y: size.height - 0.5))
                        context.stroke(base, with: .color(Color.primary.opacity(0.12)), lineWidth: 0.5)
                        for s in series {
                            for piece in pieces(s) {
                                let points = piece.map { CGPoint(x: px($0.0, size.width), y: py($0.1, size.height)) }
                                var line = Path()
                                for (i, point) in points.enumerated() {
                                    if i == 0 { line.move(to: point) }
                                    else if s.step { line.addLine(to: CGPoint(x: point.x, y: points[i - 1].y)); line.addLine(to: point) }
                                    else { line.addLine(to: point) }
                                }
                                if points.count == 1 { line.addLine(to: CGPoint(x: points[0].x + 0.1, y: points[0].y)) }
                                if let fill = s.fill, points.count > 1 {
                                    var area = line
                                    area.addLine(to: CGPoint(x: points.last!.x, y: size.height))
                                    area.addLine(to: CGPoint(x: points[0].x, y: size.height))
                                    area.closeSubpath()
                                    context.fill(area, with: .color(fill))
                                }
                                context.stroke(line, with: .color(s.color),
                                               style: StrokeStyle(lineWidth: s.width, lineCap: .round, lineJoin: .round))
                            }
                        }
                        if let hover, let sample = Self.nearest(samples, at: hover, now: now, span: span) {
                            let x = px(sample.t, size.width)
                            var p = Path()
                            p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(p, with: .color(Color.primary.opacity(0.45)), lineWidth: 1)
                            for s in series {
                                if let v = s.value(sample) {
                                    let dot = CGRect(x: x - 2.5, y: py(v, size.height) - 2.5, width: 5, height: 5)
                                    context.fill(Path(ellipseIn: dot), with: .color(s.color))
                                }
                            }
                        }
                    }
                    ForEach(bands.indices, id: \.self) { i in
                        let left = max(px(bands[i].lowerBound, w), 0), right = min(px(bands[i].upperBound, w), w)
                        if let bandWord, right - left >= 56 {
                            GraphWords(text: bandWord, hue: Palette.battery, ink: Palette.battery.ink(scheme))
                                .frame(width: right - left).offset(x: left, y: 0)
                        }
                    }
                    ForEach(levels.indices, id: \.self) { i in
                        GraphWords(text: levels[i].words, hue: hue)
                            .offset(x: 3, y: py(levels[i].value, h) + (levels[i].above ? -13 : 1))
                    }
                    ForEach(gaps.indices, id: \.self) { i in
                        let left = max(px(gaps[i].0, w), 0), right = min(px(gaps[i].1, w), w)
                        if right - left >= 80 {
                            Text("no readings").font(.caption2).foregroundStyle(.secondary).fixedSize()
                                .frame(width: right - left).offset(x: left, y: h * 0.5 - 7)
                        }
                    }
                    if let topLeft {
                        GraphWords(text: topLeft, hue: hue).offset(x: 0, y: -1)
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p): hover = w > 0 ? min(max(Double(p.x / w), 0), 1) : nil
                    case .ended: hover = nil
                    }
                }
            }
            .frame(height: plotHeight)
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    ForEach(ticks.indices, id: \.self) { i in
                        let x = px(ticks[i], geo.size.width)
                        Text(graphHHMM(ticks[i])).font(.caption2).foregroundStyle(.secondary).fixedSize()
                            .frame(width: 34).offset(x: min(max(x - 17, 0), geo.size.width - 34))
                    }
                }
            }
            .frame(height: 13)
        }
        .accessibilityIdentifier(id)
    }
}

/// Small words on an opaque ground in the card's own pale colour, so no line or bar runs through the letters.
private struct GraphWords: View {
    let text: String
    let hue: Hue
    var ink: Color?
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Text(text).font(.caption2).foregroundStyle(ink ?? Color.secondary).fixedSize()
            .padding(.horizontal, 3)
            .background(
                ZStack {
                    Color(nsColor: .windowBackgroundColor)
                    hue.ink(scheme).opacity(scheme == .dark ? 0.10 : 0.06)
                }
                .clipShape(RoundedRectangle(cornerRadius: 3, style: .continuous)))
    }
}

/// The empty state of a time graph.
private struct GraphNoReadings: View {
    var body: some View {
        Text("Readings appear here after a few minutes.").font(.callout).foregroundStyle(.secondary)
            .padding(.vertical, 14)
    }
}

struct GraphsView: View {
    @ObservedObject var model: AppModel
    var scrolls = true

    @Environment(\.colorScheme) private var scheme
    @State private var hoverDay: Int?
    @State private var hoverHour: Int?
    @State private var hoverSpeed: Double?
    @State private var hoverSignal: Double?
    @State private var hoverBattery: Double?

    private var now: Date { model.now() }
    private var plot: CGFloat { scrolls ? 74 : 38 }

    var body: some View {
        if scrolls {
            ScrollView { cards.padding(12) }
        } else {
            cards.padding(12)
        }
    }

    private var cards: some View {
        VStack(spacing: scrolls ? 10 : 4) {
            dataCard
            hourCard
            speedCard
            signalCard
            batteryCard
        }
    }

    // MARK: Data used per day

    private static func dayWords(_ key: String) -> String {
        guard let date = DayKey.date(key) else { return key }
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "EEE d MMM"
        return f.string(from: date)
    }

    private var dataHeading: String {
        let days = model.packageDays
        if let i = hoverDay, days.indices.contains(i) {
            return "\(Self.dayWords(days[i].day)) \u{00B7} \(Words.data(days[i].bytes))"
        }
        let used = Words.data(model.packageState.usedBytes)
        var line = model.sizeSet ? "Data used \u{00B7} \(used) of \(Words.size(model.package.sizeGB))" : "Data used \u{00B7} \(used)"
        if overToday, let budget = model.todayBudget {
            line += " \u{00B7} today \(Words.data(model.usedToday)), \(Words.data(budget)) a day would last"
        }
        return line
    }

    /// Today has used more than the day's share: the bar is amber (amber = needs you).
    private var overToday: Bool {
        guard let budget = model.todayBudget else { return false }
        return model.usedToday > budget
    }

    private var dataCard: some View {
        let days = model.packageDays
        let budget: Double? = model.sizeSet ? model.package.sizeGB * DataPackage.bytesPerGB / Double(max(model.package.days, 1)) : nil
        let today = min(max(model.packageState.dayNumber - 1, 0), max(days.count - 1, 0))
        let top = max(Double(days.map(\.bytes).max() ?? 0), (budget ?? 0) * 1.25, 100 * 1_048_576)
        return GraphCard(hue: Palette.data, mark: .simCard, heading: dataHeading, id: "graph-data") {
            GeometryReader { geo in
                let w = geo.size.width, h = geo.size.height
                let slot = days.isEmpty ? w : w / CGFloat(days.count)
                let barWidth = min(max(slot * 0.52, 3), 14)
                ZStack(alignment: .topLeading) {
                    Canvas { context, size in
                        for (i, day) in days.enumerated() {
                            let x = slot * (CGFloat(i) + 0.5) - barWidth / 2
                            let ink = Palette.data.ink(scheme)
                            if i > today {
                                let stub = CGRect(x: x, y: size.height - 6, width: barWidth, height: 6)
                                context.fill(Path(roundedRect: stub, cornerRadius: barWidth / 2), with: .color(ink.opacity(0.16)))
                            } else {
                                let height = max(CGFloat(Double(day.bytes) / top) * (size.height - 4), 3)
                                let rect = CGRect(x: x, y: size.height - height, width: barWidth, height: height)
                                context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2),
                                             with: .color(i == today ? (overToday ? Palette.needsYou.card(scheme) : Palette.data.card(scheme)) : ink.opacity(0.42)))
                            }
                        }
                        if let hoverDay, days.indices.contains(hoverDay) {
                            let x = slot * (CGFloat(hoverDay) + 0.5)
                            var p = Path()
                            p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                            context.stroke(p, with: .color(Color.primary.opacity(0.35)), lineWidth: 1)
                        }
                        if let budget {
                            let y = size.height - CGFloat(budget / top) * (size.height - 4)
                            var p = Path()
                            p.move(to: CGPoint(x: 0, y: y)); p.addLine(to: CGPoint(x: size.width, y: y))
                            context.stroke(p, with: .color(Palette.data.ink(scheme).opacity(0.7)),
                                           style: StrokeStyle(lineWidth: 1, lineCap: .round, dash: [3, 3]))
                        }
                    }
                    if let budget {
                        let y = h - CGFloat(budget / top) * (h - 4)
                        GraphWords(text: "\(Words.data(Int64(budget))) a day", hue: Palette.data)
                            .frame(width: w, alignment: .trailing).offset(y: max(y - 14, 0))
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p):
                        let i = Int(p.x / max(slot, 1))
                        hoverDay = days.indices.contains(i) ? i : nil
                    case .ended: hoverDay = nil
                    }
                }
            }
            .frame(height: scrolls ? 90 : 34)
            .accessibilityIdentifier("graph-data-bars")
            GeometryReader { geo in
                let slot = days.isEmpty ? geo.size.width : geo.size.width / CGFloat(days.count)
                ZStack(alignment: .topLeading) {
                    ForEach([1, 7, 14, 21, 28].filter { $0 <= days.count }, id: \.self) { n in
                        Text("\(n)").font(.caption2).foregroundStyle(.secondary).fixedSize()
                            .frame(width: 24).offset(x: slot * (CGFloat(n) - 0.5) - 12)
                    }
                }
            }
            .frame(height: 13)
        }
    }

    // MARK: Data per hour

    private var hourHeading: String {
        let hours = model.hourFigures
        if let i = hoverHour, hours.indices.contains(i) {
            let end = hours[i].hour.addingTimeInterval(3600)
            return "\(graphHHMM(hours[i].hour))\u{2013}\(graphHHMM(end)) \u{00B7} \(Words.data(hours[i].bytes))"
        }
        return "Data per hour \u{00B7} \(Words.data(model.usedToday)) today"
    }

    private var hourCard: some View {
        let hours = model.hourFigures
        let top = max(Double(hours.map(\.bytes).max() ?? 0), 50 * 1_048_576)
        let calendar = Calendar.current
        return GraphCard(hue: Palette.data, mark: .simCard, heading: hourHeading, id: "graph-hours") {
            GeometryReader { geo in
                let slot = hours.isEmpty ? geo.size.width : geo.size.width / CGFloat(hours.count)
                let barWidth = min(max(slot * 0.5, 3), 12)
                Canvas { context, size in
                    for (i, hour) in hours.enumerated() {
                        let x = slot * (CGFloat(i) + 0.5) - barWidth / 2
                        let height = max(CGFloat(Double(hour.bytes) / top) * (size.height - 3), 3)
                        let rect = CGRect(x: x, y: size.height - height, width: barWidth, height: height)
                        let current = i == hours.count - 1
                        context.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2),
                                     with: .color(current ? Palette.data.card(scheme) : Palette.data.ink(scheme).opacity(0.42)))
                    }
                    if let hoverHour, hours.indices.contains(hoverHour) {
                        let x = slot * (CGFloat(hoverHour) + 0.5)
                        var p = Path()
                        p.move(to: CGPoint(x: x, y: 0)); p.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(p, with: .color(Color.primary.opacity(0.35)), lineWidth: 1)
                    }
                }
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let p):
                        let i = Int(p.x / max(slot, 1))
                        hoverHour = hours.indices.contains(i) ? i : nil
                    case .ended: hoverHour = nil
                    }
                }
            }
            .frame(height: scrolls ? 56 : 30)
            .accessibilityIdentifier("graph-hours-bars")
            GeometryReader { geo in
                let slot = hours.isEmpty ? geo.size.width : geo.size.width / CGFloat(hours.count)
                ZStack(alignment: .topLeading) {
                    ForEach(hours.indices.filter { [0, 6, 12, 18].contains(calendar.component(.hour, from: hours[$0].hour)) }, id: \.self) { i in
                        Text(String(format: "%02d", calendar.component(.hour, from: hours[i].hour)))
                            .font(.caption2).foregroundStyle(.secondary).fixedSize()
                            .frame(width: 24).offset(x: slot * (CGFloat(i) + 0.5) - 12)
                    }
                }
            }
            .frame(height: 13)
        }
    }

    // MARK: Speed

    private var speedSamples: [Sample] { model.history.last(900, now: now) }

    private var speedCard: some View {
        let samples = speedSamples
        let shown = hoverSpeed.flatMap { GraphTime.nearest(samples, at: $0, now: now, span: 900) } ?? samples.last
        let largest = samples.flatMap { [$0.down ?? 0, $0.up ?? 0] }.max() ?? 0
        let top = Self.roundUp(largest)
        let down = Palette.speed.ink(scheme)
        let up = Color(hex: scheme == .dark ? 0xFBCFE8 : 0x7A0F45)
        var heading = "Speed"
        if let shown { heading += " \u{00B7} down \(Words.speed(shown.down)) \u{00B7} up \(Words.speed(shown.up))" }
        if hoverSpeed != nil, let shown { heading += " \u{00B7} \(graphHHMMSS(shown.t))" }
        return GraphCard(hue: Palette.speed, mark: .speed, heading: heading, id: "graph-speed") {
            if samples.isEmpty { GraphNoReadings() } else {
                GraphTime(samples: samples, now: now, span: 900, range: 0...top,
                          series: [GraphSeries(color: down, width: 1.6, fill: down.opacity(0.24)) { $0.down },
                                   GraphSeries(color: up, width: 1) { $0.up }],
                          tickEvery: 300, topLeft: Words.speed(top).replacingOccurrences(of: ".0 ", with: " "), plotHeight: plot, hue: Palette.speed,
                          hover: $hoverSpeed, id: "graph-speed-plot")
            }
        }
    }

    /// The largest value in view, rounded up to a round figure (bytes a second, from kbit/s steps).
    private static func roundUp(_ bytesPerSecond: Double) -> Double {
        let kbit = bytesPerSecond * 8 / 1000
        let steps: [Double] = [100, 200, 500, 1000, 2000, 5000, 10_000, 20_000, 50_000, 100_000, 200_000, 500_000]
        let step = steps.first { $0 >= kbit } ?? 1_000_000
        return step * 1000 / 8
    }

    // MARK: Signal

    private var signalCard: some View {
        let samples = model.history.last(6 * 3600, now: now)
        let useDBm = samples.contains { $0.rsrp != nil }
        let shown = hoverSignal.flatMap { GraphTime.nearest(samples, at: $0, now: now, span: 6 * 3600) } ?? samples.last
        var heading = "Signal"
        if hoverSignal == nil, let reading = model.reading { heading += " \u{00B7} \(Words.network(reading.networkType))" }
        if let shown {
            heading += " \u{00B7} \(Words.bars(shown.bars))"
            if let rsrp = shown.rsrp { heading += " \u{00B7} \(graphDBm(rsrp)) \(Words.signalWord(rsrp: rsrp))" }
            if hoverSignal != nil { heading += " \u{00B7} \(graphHHMM(shown.t))" }
        }
        let ink = Palette.signal.ink(scheme)
        return GraphCard(hue: Palette.signal, mark: .signal, heading: heading, id: "graph-signal") {
            if samples.isEmpty { GraphNoReadings() } else {
                if useDBm {
                    GraphTime(samples: samples, now: now, span: 6 * 3600, range: -125 ... -75,
                              series: [GraphSeries(color: ink, width: 1.6) { $0.rsrp.map(Double.init) }],
                              levels: [GraphLevel(value: -105, words: "good, above \(graphMinus)105"),
                                       GraphLevel(value: -115, words: "weak, below \(graphMinus)115", above: false)],
                              tickEvery: 3600, plotHeight: plot, hue: Palette.signal, hover: $hoverSignal, id: "graph-signal-plot")
                } else {
                    GraphTime(samples: samples, now: now, span: 6 * 3600, range: 0...5,
                              series: [GraphSeries(color: ink, width: 1.6, step: true) { $0.bars.map(Double.init) }],
                              tickEvery: 3600, topLeft: "5 bars", plotHeight: plot, hue: Palette.signal,
                              hover: $hoverSignal, id: "graph-signal-plot")
                }
                if scrolls { Text("Move the modem and watch this line: higher is better.").font(.caption).foregroundStyle(.secondary) }
            }
        }
    }

    // MARK: Battery

    private var batteryCard: some View {
        let samples = model.history.last(History.keep, now: now)
        let shown = hoverBattery.flatMap { GraphTime.nearest(samples, at: $0, now: now, span: History.keep) } ?? samples.last
        var heading = "Battery"
        if let shown, let level = shown.battery {
            // His modem gives only 0 to 4 bars off the charger: then the heading says bars, not a made-up percent.
            heading += model.reading?.batteryCoarse == true ? " \u{00B7} \(level / 25) of 4 bars" : " \u{00B7} \(level) %"
            if shown.charging { heading += " \u{00B7} charging" }
            if hoverBattery != nil { heading += " \u{00B7} \(graphHHMM(shown.t))" }
        }
        // The stretches while charging: from one reading to the next, inside an unbroken run.
        var bands: [ClosedRange<Date>] = []
        for run in History.runs(samples) {
            var start: Date?
            for (i, sample) in run.enumerated() {
                if sample.charging, start == nil { start = sample.t }
                if !sample.charging, let s = start { bands.append(s...sample.t); start = nil }
                if i == run.count - 1, let s = start { bands.append(s...sample.t); start = nil }
            }
        }
        return GraphCard(hue: Palette.battery, mark: .battery, heading: heading, id: "graph-battery") {
            if samples.isEmpty { GraphNoReadings() } else {
                GraphTime(samples: samples, now: now, span: History.keep, range: 0...100,
                          series: [GraphSeries(color: Palette.battery.ink(scheme), width: 1.6) { $0.battery.map(Double.init) }],
                          levels: [], bands: bands, bandWord: "charging", tickEvery: 4 * 3600, topLeft: "100 %",
                          plotHeight: plot, hue: Palette.battery, hover: $hoverBattery, id: "graph-battery-plot")
            }
        }
    }
}
