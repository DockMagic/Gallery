import SwiftUI

struct Paper: Equatable {
    let r: CGRect
    let radius: CGFloat
    let compact: Bool
    let rule: CGFloat
    static func layout(_ tiles: [CGRect], side: Bool) -> [Paper] {
        let ideal = tiles.map { Paper($0,side:side) }
        return tiles.indices.map { i in
            let rect = ideal[i].r
            let a = side ? rect.minY:rect.minX
            let b = side ? rect.maxY:rect.maxX
            var trim: CGFloat = 0
            if i > 0 {
                let prev = ideal[i-1].r
                trim = max(trim, (2.5 + (side ? prev.maxY:prev.maxX) - a)/2)
            }
            if i+1 < tiles.count {
                let next = ideal[i+1].r
                trim = max(trim, (2.5 + b - (side ? next.minY:next.minX))/2)
            }
            return Paper(tiles[i],side:side,trim:trim)
        }
    }

    init(_ f: CGRect, side: Bool, trim: CGFloat = 0) {
        let wide = !side && f.width > f.height*1.3
        let small = side && f.height < 0.83*f.width
        compact = small || (!side && !wide)
        rule = compact ? 2.92 : (wide ? 3.55 : 3.45)
        let dx: CGFloat = side ? (small ? 3:3.25) : (wide ? -3.15:-4.0)
        let dy: CGFloat = side ? (small ? -5 : min(10,f.height*0.085)) : (wide ? min(7,f.height*0.1):-3.0)
        r = f.insetBy(dx:dx+(side ? 0:trim),dy:dy+(side ? trim:0))
        radius = compact ? min(r.height,r.width)*0.45 : min(wide ? 5 : (f.height <= f.width ? 6 : 10), min(r.width,r.height)*0.18)
    }

    func path(_ n:CGFloat)->Path {
        let box = r.insetBy(dx:n,dy:n)
        if compact { return Path(roundedRect:box,cornerRadius:radius-n) }
        // Incurved shoulders expose the comb work at the corners of the label.
        var p = Path()
        let cut = radius - n*0.68
        let k = 0.34*cut
        for (index,corner) in [CGPoint(x:box.minX,y:box.minY),CGPoint(x:box.maxX,y:box.minY),
                               CGPoint(x:box.maxX,y:box.maxY),CGPoint(x:box.minX,y:box.maxY)].enumerated() {
            let sx: CGFloat = index == 0 || index == 3 ? 1:-1
            let sy: CGFloat = index < 2 ? 1:-1
            let a = CGPoint(x:corner.x,y:corner.y+sy*cut)
            let b = CGPoint(x:corner.x+sx*cut,y:corner.y)
            let c = CGPoint(x:corner.x+sx*k,y:corner.y+sy*cut)
            let d = CGPoint(x:corner.x+sx*cut,y:corner.y+sy*k)
            if index == 0 { p.move(to:a) } else { p.addLine(to:index % 2 == 0 ? a:b) }
            if index % 2 == 0 { p.addCurve(to:b,control1:c,control2:d) }
            else { p.addCurve(to:a,control1:d,control2:c) }
        }
        p.closeSubpath()
        return p
    }

    func draw(_ g: inout GraphicsContext) {
        g.drawLayer { shadow in
            shadow.addFilter(.shadow(color:.black.opacity(0.78),radius:1.6,x:0,y:1.4))
            shadow.fill(path(0).offsetBy(dx:0,dy:1.15),with:.color(ink(0xAE763E)))
        }
        g.fill(path(0),with:.color(ink(0xFFF3DA)))
        g.stroke(path(0.45),with:.color(ink(0xFFFEED)),lineWidth:0.85)
        let style = StrokeStyle(lineWidth:1.08,lineJoin:.round)
        g.stroke(path(0.92),with:.color(ink(0x211727)),style:style)
        g.stroke(path(rule),with:.color(ink(0x231627)),style:StrokeStyle(lineWidth:0.92,lineJoin:.round))
    }
}
