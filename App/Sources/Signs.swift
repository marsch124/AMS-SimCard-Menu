import SwiftUI

/// A sign drawn as it looks in the app, beside its meaning in "Signs in this app".
struct SignSwatch: View {
    let kind: SignKind
    @Environment(\.colorScheme) private var scheme

    private func dot(_ hue: Hue) -> some View { Circle().fill(hue.ink(scheme)).frame(width: 12, height: 12) }

    var body: some View {
        let box = RoundedRectangle(cornerRadius: 5, style: .continuous)
        switch kind {
        case .simBlue: MarkView(mark: .simCard, size: 17, stroke: 1.83).foregroundStyle(Palette.data.ink(scheme))
        case .simAmber: MarkView(mark: .simCard, size: 17, stroke: 1.83).foregroundStyle(Palette.needsYou.ink(scheme))
        case .simGrey: MarkView(mark: .simCard, size: 17, stroke: 1.83).foregroundStyle(Color.secondary)
        case .arrowBetter:
            HStack(spacing: 2) {
                Path { p in p.move(to: CGPoint(x: 5, y: 13)); p.addLine(to: CGPoint(x: 5, y: 3)); p.move(to: CGPoint(x: 1.5, y: 6.5)); p.addLine(to: CGPoint(x: 5, y: 3)); p.addLine(to: CGPoint(x: 8.5, y: 6.5)) }
                    .stroke(Palette.signal.ink(scheme), style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)).frame(width: 10, height: 16)
            }
        case .arrowWorse:
            Path { p in p.move(to: CGPoint(x: 5, y: 3)); p.addLine(to: CGPoint(x: 5, y: 13)); p.move(to: CGPoint(x: 1.5, y: 9.5)); p.addLine(to: CGPoint(x: 5, y: 13)); p.addLine(to: CGPoint(x: 8.5, y: 9.5)) }
                .stroke(Color.secondary, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)).frame(width: 10, height: 16)
        case .mustard:
            HStack(spacing: 2) {
                ForEach([0x1266C8, 0x5B7B1F, 0x8A3FA8, 0x3A5F86, 0x7A6008] as [UInt32], id: \.self) { hex in
                    RoundedRectangle(cornerRadius: 2).fill(Color(hex: hex)).frame(width: 5, height: 12)
                }
            }
        case .simCharging: MarkView(mark: .simCharging, size: 17, stroke: 1.83).foregroundStyle(Palette.data.ink(scheme))
        case .blue: dot(Palette.data)
        case .purple: dot(Palette.signal)
        case .green: dot(Palette.battery)
        case .pink: dot(Palette.speed)
        case .orange: dot(Palette.devices)
        case .indigo: dot(Palette.messages)
        case .brown: dot(Palette.places)
        case .amber: dot(Palette.needsYou)
        case .red: dot(Palette.danger)
        case .grey: Circle().fill(Color.secondary).frame(width: 12, height: 12)
        case .dotNew:
            HStack(spacing: 3) {
                Circle().fill(Palette.messages.ink(scheme)).frame(width: 7, height: 7)
                Text("new").font(.system(size: 9, weight: .bold)).foregroundStyle(Palette.messages.ink(scheme)).fixedSize()
            }
        case .slimBar:
            ZStack(alignment: .leading) {
                Capsule().fill(Color.white.opacity(0.3)).frame(width: 26, height: 5)
                Capsule().fill(Color.white).frame(width: 11, height: 5)
            }
            .frame(width: 34, height: 16).background(Palette.data.card(scheme), in: box)
        case .levelLine:
            Path { path in
                path.move(to: CGPoint(x: 3, y: 9))
                path.addLine(to: CGPoint(x: 31, y: 9))
            }
            .stroke(Palette.data.ink(scheme), style: StrokeStyle(lineWidth: 1.2, lineCap: .round, dash: [3, 3]))
        case .graphGap:
            Path { path in
                path.move(to: CGPoint(x: 2, y: 11)); path.addLine(to: CGPoint(x: 11, y: 7))
                path.move(to: CGPoint(x: 23, y: 8)); path.addLine(to: CGPoint(x: 32, y: 11))
            }
            .stroke(Palette.signal.ink(scheme), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
        case .buttonFull: box.fill(Palette.main.card(scheme)).frame(width: 28, height: 14)
        case .buttonPale: box.fill(Palette.main.pale(scheme)).frame(width: 28, height: 14)
        case .mapPin: MarkView(mark: .map, size: 18).foregroundStyle(Palette.places.ink(scheme))
        case .mapRing:
            ZStack {
                Circle().stroke(Palette.places.ink(scheme), lineWidth: 1.6).frame(width: 15, height: 15)
                Circle().fill(Palette.places.ink(scheme)).frame(width: 6, height: 6)
            }
        case .guideNumber: GuideNumber(n: 1)
        }
    }
}

/// 0.4: the numbered circle on a picture in How it works, and before its line.
/// Black by day and white by night, with a thin ring, so it shows on any colour of a picture.
struct GuideNumber: View {
    let n: Int
    var size: CGFloat = 17
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark
        Text(String(n))
            .font(.system(size: size * 0.62, weight: .bold, design: .rounded))
            .foregroundStyle(dark ? Color.black : Color.white)
            .frame(width: size, height: size)
            .background(Circle().fill(dark ? Color.white : Color(white: 0.12)))
            .overlay(Circle().stroke(dark ? Color.black.opacity(0.55) : Color.white, lineWidth: 1.5))
    }
}

/// 0.4: a picture of the real screen in How it works (made by Tools/guide-pictures.py with invented values),
/// by day or by night, with its numbered circles.
struct GuidePicture: View {
    let name: String
    let marks: [GuideMark]
    /// The widest a picture may be on the page.
    var widest: CGFloat = 418
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let image = NSImage(named: "guide-\(name)-\(scheme == .dark ? "night" : "day")"),
           let rep = image.representations.first, rep.pixelsWide > 0 {
            // The pictures are drawn at 2 pixels a point.
            let natural = CGSize(width: CGFloat(rep.pixelsWide) / 2, height: CGFloat(rep.pixelsHigh) / 2)
            let inset: CGFloat = marks.isEmpty ? 0 : 10
            let width = min(natural.width, widest - inset)
            let scale = width / natural.width
            let height = natural.height * scale
            let shape = RoundedRectangle(cornerRadius: 8, style: .continuous)
            Image(nsImage: image).resizable().interpolation(.high)
                .frame(width: width, height: height)
                .clipShape(shape)
                .overlay(shape.stroke(Color.secondary.opacity(0.35), lineWidth: 0.5))
                .overlay(alignment: .topLeading) {
                    ZStack(alignment: .topLeading) {
                        ForEach(marks, id: \.n) { mark in
                            GuideNumber(n: mark.n).position(x: mark.x * scale, y: mark.y * scale)
                        }
                    }
                    .frame(width: width, height: height, alignment: .topLeading)
                }
                .padding(.leading, inset)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Picture of \(name)")
                .accessibilityIdentifier("guidePicture-\(name)")
        }
    }
}

/// 0.4: the four looks of the SIM card in the menu bar, drawn, each with its word.
struct GuideMenuBarMarks: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        HStack(spacing: 18) {
            ForEach([(SignKind.simBlue, "All fine"), (.simAmber, "Needs you"), (.simGrey, "No internet"), (.simCharging, "Charging")],
                    id: \.1) { kind, word in
                VStack(spacing: 3) {
                    SignSwatch(kind: kind).frame(width: 24, height: 20)
                    Text(word).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 14).padding(.vertical, 6)
        .background(scheme == .dark ? Color(white: 0.22) : Color(white: 0.9), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("guideMenuBarMarks")
    }
}
