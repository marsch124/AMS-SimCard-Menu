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
        }
    }
}
