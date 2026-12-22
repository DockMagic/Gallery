import SwiftUI
import DockMagicKit

extension Shelf {
    func walnut(_ g: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        let side = c.edge != .bottom
        let body = Path(CGRect(origin:.zero,size:size))
        let finish = Gradient(colors:[0xf0b175,0xab5f30,0x633018,0x904725,0x522413,0x804022,0x4b2111].map { ink($0) })
        g.fill(body,with:.linearGradient(finish,startPoint:.zero,endPoint:CGPoint(x:side ? w : 0,y:side ? 0 : h)))
        // Uneven, flowing growth lines and paired curls in the veneer.
        var seed: UInt64 = 4877
        func noise() -> Double {
            seed = seed &* 1664525 &+ 1013904223
            return Double((seed >> 8) & 65535) / 65535
        }
        var y = -6.0
        while y < h+6 {
            var line = Path()
            let grain = y * 0.18
            var x = -12.0
            while x < w+24 {
                let wave = sin(x*0.028+grain*0.37)*1.8 + sin(x*0.052+grain)*0.83
                let p = CGPoint(x:x,y:y + wave + 0.4*noise())
                if x == -12 { line.move(to:p) } else { line.addLine(to:p) }
                x += 7
            }
            let width = 0.35 + pow(noise(),3)*1.75
            g.stroke(line,with:.color(ink(0x280d07,0.16+noise()*0.29)),lineWidth:width)
            g.stroke(line.offsetBy(dx:0,dy:width*0.65),with:.color(ink(0xffb766,0.16+noise()*0.3)),lineWidth:0.49)
            y += 0.85 + noise()*1.75
        }
        for _ in 0..<Int(w*h / 1150) {
            let x = noise()*w, y = noise()*h
            for d in [1.0,1.7,2.5] {
                let knot = Path(ellipseIn:CGRect(x:x-d*6,y:y-d,width:12*d,height:d*2))
                g.stroke(knot,with:.color(ink(0x320e08,0.3)),lineWidth:0.6)
            }
        }
        // A rounded, light-catching shelf edge, including the control end.
        for inset in [0.4,1.2,2.2] {
            let edge = Path(roundedRect:CGRect(origin:.zero,size:size).insetBy(dx:inset,dy:inset),cornerRadius:9-inset)
            g.stroke(edge,with:.color(inset < 1 ? ink(0x36190d) : (inset < 2 ? ink(0xffce89,0.93) : ink(0x54220e,0.88))),lineWidth:0.85)
        }
    }
}
