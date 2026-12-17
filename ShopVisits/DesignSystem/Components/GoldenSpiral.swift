import SwiftUI

/// Decoration: quarter circles through the squares of a golden rectangle.
struct GoldenSpiral: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        var r = rect
        for turn in 0..<8 {
            let side = min(r.width, r.height)
            let center: CGPoint
            switch turn % 4 {
            case 0: // square on the left
                center = CGPoint(x: r.minX + side, y: r.minY + side)
                r = CGRect(x: r.minX + side, y: r.minY, width: r.width - side, height: r.height)
            case 1: // top
                center = CGPoint(x: r.minX, y: r.minY + side)
                r = CGRect(x: r.minX, y: r.minY + side, width: r.width, height: r.height - side)
            case 2: // right
                center = CGPoint(x: r.maxX - side, y: r.minY)
                r = CGRect(x: r.minX, y: r.minY, width: r.width - side, height: r.height)
            default: // bottom
                center = CGPoint(x: r.maxX, y: r.maxY - side)
                r = CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height - side)
            }
            let start = Angle.degrees(Double(180 + 90 * turn))
            path.addArc(center: center, radius: side, startAngle: start, endAngle: start + .degrees(90), clockwise: false)
        }
        return path
    }
}
