import CoreGraphics

/// 0.4.1: how big a picture of How it works shows in its own window.
/// 1.5 times the real screen, smaller when this Mac's screen has no room for it, never under half.
public enum GuideZoom {
    /// A picture taller than wide (the panel) gets its lines beside it, so it can be taller.
    public static func linesBeside(_ natural: CGSize) -> Bool { natural.height > natural.width }

    /// Room the lines take beside a tall picture.
    public static let besideWidth: CGFloat = 340

    public static func forScreen(natural: CGSize, lines: Int, screen: CGSize) -> CGFloat {
        guard natural.width > 0, natural.height > 0 else { return 1 }
        let beside = linesBeside(natural)
        let roomWide = (screen.width - 80 - (beside ? besideWidth : 0)) / natural.width
        let roomHigh = (screen.height - 150 - (beside ? 0 : CGFloat(lines) * 24)) / natural.height
        return max(0.5, min(1.5, roomWide, roomHigh))
    }
}
