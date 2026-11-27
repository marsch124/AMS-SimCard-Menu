import SimCardCore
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

/// The olive of How it works: its headings, here and in the bigger view.
enum GuideLook {
    static let hue = Hue(day: 0x6B7A12, night: 0xC5D86D, fill: 0x6B7A12, fillNight: 0x76861C)
}

/// 0.4: a picture of the real screen in How it works (made by Tools/guide-pictures.py with invented values),
/// by day or by night, with its numbered circles. 0.4.1: a click opens it bigger.
struct GuidePicture: View {
    /// 0.4.1: the pictures are drawn at 3 pixels a point, so the bigger view stays sharp.
    static let pixelsPerPoint: CGFloat = 3

    let name: String
    let marks: [GuideMark]
    /// The widest a picture may be on the page.
    var widest: CGFloat = 418
    /// 1 = the size of the real screen. The bigger view uses up to 1.5.
    var zoom: CGFloat = 1
    /// 0.4.1: when set, the picture says "Click to see it bigger" and a click does it.
    var open: (() -> Void)? = nil
    @Environment(\.colorScheme) private var scheme

    static func image(_ name: String, dark: Bool) -> NSImage? {
        NSImage(named: "guide-\(name)-\(dark ? "night" : "day")")
    }

    /// The picture's size on the real screen, in points.
    static func naturalSize(_ name: String) -> CGSize? {
        guard let rep = image(name, dark: false)?.representations.first, rep.pixelsWide > 0 else { return nil }
        return CGSize(width: CGFloat(rep.pixelsWide) / pixelsPerPoint, height: CGFloat(rep.pixelsHigh) / pixelsPerPoint)
    }

    /// Room on the left for a numbered circle that sits on the picture's edge.
    static func inset(_ marks: [GuideMark]) -> CGFloat { marks.isEmpty ? 0 : 10 }

    var body: some View {
        if open != nil {
            // The screen itself says what a click does: a small capsule under the picture, on its right.
            VStack(alignment: .trailing, spacing: 4) {
                picture
                Text("Click to see it bigger")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(scheme == .dark ? Color.black : Color.white)
                    .padding(.horizontal, 7).padding(.vertical, 3)
                    .background(Capsule().fill(scheme == .dark ? Color.white : Color(white: 0.12)))
                    .onTapGesture { open?() }
                    .accessibilityHidden(true)
            }
        } else {
            picture
        }
    }

    @ViewBuilder private var picture: some View {
        if let image = Self.image(name, dark: scheme == .dark), let natural = Self.naturalSize(name) {
            let inset = Self.inset(marks)
            let width = min(natural.width * zoom, widest - inset)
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
                            GuideNumber(n: mark.n, size: 17 * min(max(scale, 1), 1.3)).position(x: mark.x * scale, y: mark.y * scale)
                        }
                    }
                    .frame(width: width, height: height, alignment: .topLeading)
                }
                .contentShape(shape)
                .onTapGesture { open?() }
                .onHover { inside in
                    guard open != nil else { return }
                    if inside { NSCursor.pointingHand.push() } else { NSCursor.pop() }
                }
                .padding(.leading, inset)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(open == nil ? "Picture of \(name)" : "Picture of \(name). Click to see it bigger")
                .accessibilityAddTraits(open == nil ? [] : .isButton)
                .accessibilityAction { open?() }
                .accessibilityIdentifier("guidePicture-\(name)")
        }
    }
}

/// The short lines of a part: a numbered circle before a line that belongs to one on the picture, else a dash.
struct GuideLines: View {
    let lines: [GuideLine]

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(lines) { line in
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    if let n = line.n {
                        GuideNumber(n: n, size: 15)
                    } else {
                        Text("\u{2013}").foregroundStyle(.secondary)
                    }
                    Text(line.text).fixedSize(horizontal: false, vertical: true)
                }
                .font(.callout)
            }
        }
    }
}

/// 0.4.1: one part of How it works in its own window: the picture bigger, its numbered circles and its lines.
struct GuideViewerView: View {
    let section: GuideSection
    let zoom: CGFloat
    var close: () -> Void = {}
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let natural = section.picture.flatMap(GuidePicture.naturalSize) ?? CGSize(width: 400, height: 300)
        let pictureWidth = natural.width * zoom + GuidePicture.inset(section.marks)
        // A tall picture (the panel) has its lines beside it; a wide one has them under it.
        let beside = GuideZoom.linesBeside(natural)
        VStack(alignment: .leading, spacing: 10) {
            Text(section.title).font(.title3.weight(.semibold)).foregroundStyle(GuideLook.hue.ink(scheme))
            if beside {
                HStack(alignment: .top, spacing: 16) {
                    picture
                    GuideLines(lines: section.lines).frame(width: GuideZoom.besideWidth - 16, alignment: .leading)
                }
            } else {
                picture
                GuideLines(lines: section.lines)
            }
            HStack {
                Spacer()
                AppButton(title: "Done", id: "guideViewerDone", action: close)
                    .keyboardShortcut(.cancelAction)
            }
        }
        .frame(width: pictureWidth + (beside ? GuideZoom.besideWidth : 0), alignment: .leading)
        .padding(16)
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("guideViewer")
    }

    @ViewBuilder private var picture: some View {
        if let name = section.picture {
            GuidePicture(name: name, marks: section.marks, widest: .infinity, zoom: zoom)
        }
    }
}

/// 0.4.1: opens the bigger view in its own window; one such window, a new picture replaces the last one.
enum GuideViewer {
    private static var window: NSWindow?

    @MainActor
    static func show(_ section: GuideSection) {
        guard let name = section.picture, let natural = GuidePicture.naturalSize(name) else { return }
        let screen = (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.size ?? CGSize(width: 1280, height: 800)
        let view = GuideViewerView(section: section, zoom: GuideZoom.forScreen(natural: natural, lines: section.lines.count, screen: screen),
                                   close: { window?.close() })
        window?.close()
        let made = NSWindow(contentViewController: NSHostingController(rootView: view))
        made.title = "How it works"
        made.styleMask = [.titled, .closable]
        made.isReleasedWhenClosed = false
        made.center()
        window = made
        NSApp.activate(ignoringOtherApps: true)
        made.makeKeyAndOrderFront(nil)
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
