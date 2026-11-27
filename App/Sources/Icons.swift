import AMSIcons
import AppKit
import SwiftUI
import SimCardCore

/// The hand-drawn marks, all from the central icon library (AMS-Icons): a 24-point grid, one 1.9 stroke,
/// round ends, no fill.
enum Mark: Equatable {
    case simCard, simCharging, signal, battery, speed, devices, message, code, newCard, graphs, map, restart, power, wifi, globe
    case gear, tick, close, add, chevron

    /// The drawing as path data on the 24-point grid.
    var d: String {
        switch self {
        case .simCard: return AppMark.simCard.path
        case .simCharging: return AppMark.simCardCharging.path
        case .signal: return AppMark.signalBars.path
        case .battery: return AppMark.modemBattery.path
        case .speed: return AppMark.speedArrows.path
        case .devices: return AppMark.devices.path
        case .message: return AppMark.textMessage.path
        case .code: return AppMark.balanceCode.path
        case .newCard: return AppMark.newCard.path
        case .graphs: return AppMark.graphBars.path
        case .map: return AppMark.mapPin.path
        case .restart: return AppMark.restart.path
        case .power: return AppMark.powerOff.path
        case .wifi: return AppMark.wifiWaves.path
        case .globe: return IconLibrary.handIcon("globe")?.path ?? ""
        case .gear: return ControlMark.settings.path
        case .tick: return ControlMark.check.path
        case .close: return ControlMark.close.path
        case .add: return ControlMark.add.path
        case .chevron: return ControlMark.chevron.path
        }
    }

    /// Draws the mark into an AppKit drawing (y pointing up), for the menu bar and the tile.
    func draw(in rect: CGRect, color: NSColor, context: CGContext, stroke: CGFloat = 1.9) {
        let scale = rect.width / 24
        context.saveGState()
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: scale, y: -scale)
        context.addPath(SVGPath.path(d).cgPath)
        context.setStrokeColor(color.cgColor)
        context.setLineWidth(stroke)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.strokePath()
        context.restoreGState()
    }
}

/// One mark, drawn as a shape; it takes the colour around it.
struct MarkView: View {
    let mark: Mark
    var size: CGFloat = 18
    var stroke: CGFloat = 1.9

    var body: some View {
        GridShape(d: mark.d)
            .stroke(style: StrokeStyle(lineWidth: stroke * size / 24, lineCap: .round, lineJoin: .round))
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double((hex >> 16) & 0xff) / 255, green: Double((hex >> 8) & 0xff) / 255, blue: Double(hex & 0xff) / 255)
    }
}

/// One of the app's colours. Each means one thing, in the whole app:
/// blue = data, the package and the internet · purple = signal · green = battery · pink = speed ·
/// orange = connected devices · indigo = text messages and balance codes · brown = places ·
/// amber = something needs you · red = turning off, deleting, over · grey = off or not known.
/// No teal anywhere: the owner's standing wish.
struct Hue: Equatable {
    /// For words and marks on the window's own ground: darker by day, lighter by night.
    let day: UInt32, night: UInt32
    /// Behind white words: cards, tiles, main buttons.
    let fill: UInt32, fillNight: UInt32

    func ink(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? night : day) }
    func card(_ scheme: ColorScheme) -> Color { Color(hex: scheme == .dark ? fillNight : fill) }
    func pale(_ scheme: ColorScheme) -> Color { ink(scheme).opacity(scheme == .dark ? 0.22 : 0.13) }

    var nsInk: NSColor {
        let day = day, night = night
        return NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? night : day
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                           blue: CGFloat(hex & 0xff) / 255, alpha: 1)
        }
    }
}

enum Palette {
    static let data = Hue(day: 0x1266C8, night: 0x4DA3FF, fill: 0x1266C8, fillNight: 0x1D6FD1)
    static let signal = Hue(day: 0x7C3AED, night: 0xC084FC, fill: 0x7C3AED, fillNight: 0x8B4BEA)
    static let battery = Hue(day: 0x1E8E3E, night: 0x4ADE80, fill: 0x1E8E3E, fillNight: 0x23924A)
    static let speed = Hue(day: 0xC21E6E, night: 0xF472B6, fill: 0xC21E6E, fillNight: 0xCC3380)
    static let devices = Hue(day: 0xC2570C, night: 0xFB923C, fill: 0xD0600E, fillNight: 0xD4691A)
    static let messages = Hue(day: 0x4338CA, night: 0xA5B4FC, fill: 0x4F46E5, fillNight: 0x5B54E8)
    static let places = Hue(day: 0x8D5A2B, night: 0xD9A877, fill: 0x8D5A2B, fillNight: 0x99653A)
    /// Golden yellow (0.2, sign check): the earlier amber B45309 was nearly the devices' orange by day.
    static let needsYou = Hue(day: 0x9A7000, night: 0xFFC933, fill: 0xA87B00, fillNight: 0xB08400)
    static let danger = Hue(day: 0xC62828, night: 0xFF7B72, fill: 0xC62828, fillNight: 0xCF3A3A)
    /// The app's own colour: the main button, the tile, Settings.
    static let main = data
    static let mainFill = Color(hex: 0x1266C8)

    static let greyNS = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? NSColor(white: 0.66, alpha: 1) : NSColor(white: 0.45, alpha: 1)
    }
}

/// The app's tile: a flat calm blue with the white SIM card.
enum TileArt {
    static let corner: CGFloat = 0.26
    static let blue = NSColor(srgbRed: 0x12 / 255.0, green: 0x66 / 255.0, blue: 0xC8 / 255.0, alpha: 1)

    static func image(size: CGFloat) -> NSImage {
        NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            let radius = rect.width * corner
            context.addPath(CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil))
            context.setFillColor(blue.cgColor)
            context.fillPath()
            let inset = rect.width * 0.14
            Mark.simCard.draw(in: rect.insetBy(dx: inset, dy: inset), color: .white, context: context, stroke: 2.2)
            return true
        }
    }
}

/// The tile as a view, for the panel's and the windows' header.
struct AppTile: View {
    var size: CGFloat = 22
    var body: some View {
        Image(nsImage: TileArt.image(size: size)).accessibilityHidden(true)
    }
}

/// A button that gives a little when pressed. Drawn by the app, so it keeps its colour when the panel
/// is not the window in front.
struct PressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// The app's buttons, drawn by the app: a main one in full colour with white words, a second one pale in the
/// same colour. Never grey.
struct AppButton: View {
    let title: String
    var hue: Hue = Palette.main
    /// Full colour (the main thing to do) or pale (anything else).
    var full = true
    var mark: Mark?
    var id: String = ""
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let mark { MarkView(mark: mark, size: 14, stroke: 2.1) }
                Text(title).font(.callout.weight(.medium)).lineLimit(1)
            }
            .foregroundStyle(full ? Color.white : hue.ink(scheme))
            .padding(.horizontal, 12)
            .frame(height: 26)
            .background(full ? hue.card(scheme) : hue.pale(scheme), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
        .accessibilityIdentifier(id.isEmpty ? title : id)
    }
}

enum AppInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.1"
    }
    static var build: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "1"
    }
}
