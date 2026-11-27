import CoreGraphics
import Foundation

// Prints the SIM card (a rounded card with one cut corner, a chip) as ONE filled outline (SVG
// path data) on a square canvas: the drawn line turned into a shape. The Mac's layered app icon fills whatever it is
// given, so a plain line drawing would come out as blobs.
// Used by make-icon.py:  swift Tools/mark-outline.swift <canvas> <share of the canvas> <line weight on the 24 grid>
// The numbers are the AMS Icon Library app mark "simCard".

let arguments = CommandLine.arguments
guard arguments.count == 4, let size = Double(arguments[1]), let share = Double(arguments[2]), let weight = Double(arguments[3]) else {
    FileHandle.standardError.write("usage: mark-outline.swift <canvas> <share> <line weight>\n".data(using: .utf8)!)
    exit(2)
}

// The card: corners (x, y, radius), as in make-icon.py.
let card: [(CGFloat, CGFloat, CGFloat)] = [(6, 2.5, 2), (14.5, 2.5, 0), (19, 7, 0), (19, 21.5, 2), (6, 21.5, 2)]
let mark = CGMutablePath()
let n = card.count
func at(_ i: Int) -> CGPoint { CGPoint(x: card[(i + n) % n].0, y: card[(i + n) % n].1) }
mark.move(to: CGPoint(x: (card[n - 1].0 + card[0].0) / 2 - 0, y: card[n - 1].1))   // middle of the left edge
for i in 0..<n {
    let c = card[i]
    if c.2 == 0 { mark.addLine(to: at(i)) } else { mark.addArc(tangent1End: at(i), tangent2End: at(i + 1), radius: c.2) }
}
mark.closeSubpath()
// The chip (the thin contact line of the library mark is left out: the bolder line of the icon has no room for it).
mark.addRoundedRect(in: CGRect(x: 9.5, y: 11.5, width: 6, height: 6), cornerWidth: 1, cornerHeight: 1)

// The card is 6 to 19 wide and 2.5 to 21.5 high: centred by a half unit to the left.
let k = CGFloat(size * share / 24)
let o = CGFloat(size) / 2 - 12 * k
var place = CGAffineTransform(translationX: o - 0.5 * k, y: o).scaledBy(x: k, y: k)
guard let placed = mark.copy(using: &place) else { exit(1) }
let outline = placed.copy(strokingWithWidth: CGFloat(weight) * k, lineCap: .round, lineJoin: .round, miterLimit: 10)
    .normalized(using: .winding)

var d = ""
func p(_ point: CGPoint) -> String { String(format: "%.2f %.2f", point.x, point.y) }
outline.applyWithBlock { element in
    let points = element.pointee.points
    switch element.pointee.type {
    case .moveToPoint: d += "M" + p(points[0])
    case .addLineToPoint: d += "L" + p(points[0])
    case .addQuadCurveToPoint: d += "Q" + p(points[0]) + " " + p(points[1])
    case .addCurveToPoint: d += "C" + p(points[0]) + " " + p(points[1]) + " " + p(points[2])
    case .closeSubpath: d += "Z"
    @unknown default: break
    }
}
print(d)
