import SimCardCore
import SwiftUI

/// The small graph inside the blue card (0.3): the package size as a dashed line, the data used as a white
/// line with a soft fill, the pace so far as a dashed line on to the end, the last day at the right edge, and a
/// yellow dot where the data runs out when that comes before the last day. White on the card's blue.
struct UsageChart: View {
    let forecast: UsageForecast
    /// The package's first day, for the date under the left edge.
    let startDate: Date
    /// Room for the dates under the graph.
    var dates = true
    /// Softer fill and lines, for a graph that lies behind the card's words.
    var soft = false

    static let runOut = Color(hex: 0xFFC933)

    var body: some View {
        Canvas { context, size in draw(&context, size) }
            .accessibilityElement()
            .accessibilityLabel(summary)
            .accessibilityIdentifier("usageChart")
    }

    private var summary: String {
        var parts: [String] = []
        if let size = forecast.sizeBytes { parts.append("Package \(Words.data(size))") }
        if let used = forecast.used.last { parts.append("used \(Words.data(used.bytes))") }
        if let last = forecast.lastDay { parts.append("last day \(Words.shortDay(last))") }
        let line = Words.forecastLine(forecast)
        if !line.isEmpty { parts.append(line) }
        return parts.joined(separator: ", ")
    }

    private func draw(_ context: inout GraphicsContext, _ size: CGSize) {
        let labelHeight: CGFloat = dates ? 12 : 0
        let topRoom: CGFloat = forecast.sizeBytes != nil ? 11 : 2
        let plot = CGRect(x: 1, y: topRoom, width: size.width - 2, height: max(size.height - topRoom - labelHeight - 2, 4))
        let top = Double(forecast.top) * 1.04
        let days = Double(max(forecast.days, 1))
        func x(_ day: Double) -> CGFloat { plot.minX + plot.width * CGFloat(min(max(day / days, 0), 1)) }
        func y(_ bytes: Int64) -> CGFloat { plot.maxY - plot.height * CGFloat(min(Double(bytes) / top, 1)) }
        let white = Color.white
        let strong = soft ? 0.75 : 1.0

        // The ground line and the last day at the right edge.
        var ground = Path()
        ground.move(to: CGPoint(x: plot.minX, y: plot.maxY))
        ground.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
        context.stroke(ground, with: .color(white.opacity(0.35)), lineWidth: 1)
        var end = Path()
        end.move(to: CGPoint(x: plot.maxX - 0.5, y: plot.minY - 2))
        end.addLine(to: CGPoint(x: plot.maxX - 0.5, y: plot.maxY))
        context.stroke(end, with: .color(white.opacity(0.55 * strong)), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))

        // The package size.
        if let sizeBytes = forecast.sizeBytes {
            var limit = Path()
            limit.move(to: CGPoint(x: plot.minX, y: y(sizeBytes)))
            limit.addLine(to: CGPoint(x: plot.maxX, y: y(sizeBytes)))
            context.stroke(limit, with: .color(white.opacity(0.85 * strong)), style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
            let label = context.resolve(Text(Words.data(sizeBytes)).font(.system(size: 9, weight: .semibold)).foregroundColor(white.opacity(0.9)))
            context.draw(label, at: CGPoint(x: plot.minX + 1, y: y(sizeBytes) - 1.5), anchor: .bottomLeading)
        }

        // The data used, with a soft fill under it.
        if let first = forecast.used.first, let now = forecast.used.last {
            var line = Path()
            line.move(to: CGPoint(x: x(first.day), y: y(first.bytes)))
            for point in forecast.used.dropFirst() { line.addLine(to: CGPoint(x: x(point.day), y: y(point.bytes))) }
            var area = line
            area.addLine(to: CGPoint(x: x(now.day), y: plot.maxY))
            area.addLine(to: CGPoint(x: x(first.day), y: plot.maxY))
            area.closeSubpath()
            context.fill(area, with: .color(white.opacity(soft ? 0.14 : 0.22)))

            // The pace so far, on to the end or to where the data runs out.
            if let paceEnd = forecast.paceEnd {
                var pace = Path()
                pace.move(to: CGPoint(x: x(now.day), y: y(now.bytes)))
                pace.addLine(to: CGPoint(x: x(paceEnd.day), y: y(min(paceEnd.bytes, Int64(top)))))
                context.stroke(pace, with: .color(white.opacity(0.8 * strong)), style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [3, 3]))
            }
            context.stroke(line, with: .color(white.opacity(strong)), style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            let dot = CGRect(x: x(now.day) - 3, y: y(now.bytes) - 3, width: 6, height: 6)
            context.fill(Path(ellipseIn: dot), with: .color(white))
        }

        // Where the data runs out, before the last day.
        var runOutLabel: (GraphicsContext.ResolvedText, CGFloat)?
        if let runsOut = forecast.runsOut, let paceEnd = forecast.paceEnd {
            let px = x(paceEnd.day), py = y(paceEnd.bytes)
            var drop = Path()
            drop.move(to: CGPoint(x: px, y: py))
            drop.addLine(to: CGPoint(x: px, y: plot.maxY))
            context.stroke(drop, with: .color(Self.runOut.opacity(0.9)), style: StrokeStyle(lineWidth: 1, dash: [2, 2]))
            context.fill(Path(ellipseIn: CGRect(x: px - 3.5, y: py - 3.5, width: 7, height: 7)), with: .color(Self.runOut))
            if dates {
                runOutLabel = (context.resolve(Text(Words.shortDay(runsOut)).font(.system(size: 9, weight: .bold)).foregroundColor(Self.runOut)), px)
            }
        }

        // The dates: first day on the left, last day on the right, the run-out day in yellow where it falls.
        if dates {
            let font = Font.system(size: 9, weight: .medium)
            let baseline = size.height
            let left = context.resolve(Text(Words.shortDay(startDate)).font(font).foregroundColor(white.opacity(0.85)))
            let leftWidth = left.measure(in: size).width
            context.draw(left, at: CGPoint(x: plot.minX, y: baseline), anchor: .bottomLeading)
            var rightEdge = plot.maxX
            if let lastDay = forecast.lastDay {
                let right = context.resolve(Text(Words.shortDay(lastDay)).font(font).foregroundColor(white.opacity(0.85)))
                rightEdge = plot.maxX - right.measure(in: size).width
                context.draw(right, at: CGPoint(x: plot.maxX, y: baseline), anchor: .bottomTrailing)
            }
            if let (label, px) = runOutLabel {
                let width = label.measure(in: size).width
                // Centred under the dot, kept clear of the two other dates.
                let centre = min(max(px, plot.minX + leftWidth + 4 + width / 2), rightEdge - 4 - width / 2)
                context.draw(label, at: CGPoint(x: centre, y: baseline), anchor: .bottom)
            }
        }
    }
}
