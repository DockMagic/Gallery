import DockMagicKit
import SwiftUI

struct WindowLight: View {
    let c: SkinContext
    let masonry: Masonry
    let moves: Bool

    // All lengths are in points along the wall. The slope offsets the opposite
    // edge of the same pane, including on a vertical Dock.
    static let spacing: CGFloat = 432
    static let slope: CGFloat = 0.64
    static func travel(_ seconds: TimeInterval) -> CGFloat {
        CGFloat(seconds.truncatingRemainder(dividingBy:36)) * 12
    }
    static func brickMask(size: CGSize, plates: [CGRect]) -> Path {
        var p = Path(CGRect(origin:.zero,size:size))
        for plate in plates { p.addRect(plate) }
        return p
    }
    private static let panes: Gradient = {
        let shade = Color.stone(0x271524)
        let sun = Color.stone(0xffce73)
        return Gradient(stops:[
            .init(color:.clear,location:0),
            .init(color:shade.opacity(0.24),location:0.055),
            .init(color:shade.opacity(0.28),location:0.083),
            .init(color:sun.opacity(0.25),location:0.126),
            .init(color:sun.opacity(0.30),location:0.31),
            .init(color:shade.opacity(0.43),location:0.338),
            .init(color:shade.opacity(0.43),location:0.364),
            .init(color:sun.opacity(0.30),location:0.392),
            .init(color:sun.opacity(0.24),location:0.58),
            .init(color:shade.opacity(0.26),location:0.62),
            .init(color:.clear,location:0.70),
            .init(color:.clear,location:1)
        ])
    }()

    // Lay out enough panes to cover the full bar plus a complete drift cycle.
    // Precompute their stops so sliding the projection moves only the endpoints.
    static func projection(length: CGFloat) -> (gradient: Gradient, distance: CGFloat) {
        let count = 3 + Int(ceil(length/spacing))
        let stops = (0..<count).flatMap { i in
            panes.stops.dropLast().map { stop in
                Gradient.Stop(color:stop.color, location:(CGFloat(i)+stop.location)/CGFloat(count))
            }
        }
        return (Gradient(stops:stops),CGFloat(count)*spacing/(1 + slope*slope))
    }

    var body: some View {
        let mask = Self.brickMask(size:c.size,plates:masonry.stones)
        let side = c.edge != .bottom
        let (gradient,distance) = Self.projection(length:side ? c.size.height : c.size.width)
        let vector = side ? CGPoint(x:-Self.slope*distance,y:distance)
                          : CGPoint(x:distance,y:-Self.slope*distance)
        if moves {
            DMAnimation(c, fps: 12) { time in
                pane(mask, gradient, vector, side, Self.travel(time))
            }
        } else {
            pane(mask, gradient, vector, side, 0)
        }
    }

    private func pane(_ mask: Path, _ gradient: Gradient, _ vector: CGPoint, _ side: Bool, _ shift: CGFloat) -> some View {
        Canvas { g, _ in
            let offset = shift-2*Self.spacing
            let origin = side ? CGPoint(x:0,y:offset-75) : CGPoint(x:offset-24,y:0)
            let end = CGPoint(x:origin.x+vector.x,y:origin.y+vector.y)
            g.fill(mask,with:.linearGradient(gradient,startPoint:origin,endPoint:end),
                   style:FillStyle(eoFill:true))
        }
    }
}
