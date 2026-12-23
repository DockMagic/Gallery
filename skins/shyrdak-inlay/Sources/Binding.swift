import SwiftUI
import DockMagicKit

extension GraphicsContext {
    mutating func thread(_ p: Path, _ color: Color, _ width: CGFloat) {
        stroke(p, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
    }
}

enum BindingEdge {
    static let radius: CGFloat = 10
    static func outline(_ size: CGSize, inset: CGFloat = 0) -> Path {
        Path(roundedRect: CGRect(origin:.zero,size:size).insetBy(dx:inset,dy:inset),
             cornerRadius: max(0,radius-inset))
    }

    // Short sloping channels press a continuous, double-folded red welt into lobes.
    static func draw(_ g: inout GraphicsContext, _ c: SkinContext) {
        let s = c.size
        let shell = outline(s)
        g.clip(to:shell)
        g.fill(shell,with:.color(wool(0x932334)))
        let depth: CGFloat = c.edge == .bottom ? 6.7 : 5.9
        let ridge = outline(s, inset:depth/2)
        g.thread(ridge,wool(0x350f18),depth+2.5)
        g.thread(ridge,wool(0x801323),depth)
        g.thread(outline(s,inset:depth*0.43),wool(0xbf2432),depth*0.77)
        g.thread(outline(s,inset:depth*0.38),wool(0xe64b3c),depth*0.46)
        g.thread(outline(s,inset:depth*0.21),wool(0xf68259,0.75),0.95)

        for edge in 0..<4 {
            var a = g
            let length = edge % 2 == 0 ? s.width : s.height
            a.translateBy(x:[0,s.width,s.width,0][edge], y:[0,0,s.height,s.height][edge])
            a.rotate(by:.degrees(Double(edge)*90))
            var groove = Path()
            let count = max(1,Int((length-2*radius)/16))
            for k in 0...count {
                let j = CGFloat(k+edge*7)
                let dx = 4.1 + 1.7*sin(j*1.61)
                let x = radius + (length-2*radius)*CGFloat(k)/CGFloat(count) + 1.6*cos(j*2.4)
                groove.move(to:CGPoint(x:x-dx/2,y:0.6))
                groove.addQuadCurve(to:CGPoint(x:x+dx/2,y:depth-0.55),control:CGPoint(x:x-1,y:depth*0.66))
            }
            a.thread(groove,wool(0x5a0917,0.45),3.3)
            a.thread(groove,wool(0x520d1d,0.86),1.45)
            a.translateBy(x:1.34,y:0)
            a.thread(groove,wool(0xff9b67,0.56),0.9)
        }

        // Round recesses leave the red ground intact between the controls.
        func seat(_ r: CGRect?, _ over: Bool, _ down: Bool) {
            guard let r else { return }
            let d = min(r.width,r.height)
            let bed = Path(ellipseIn:CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d))
            g.thread(bed,wool(0x441018),2.5)
            g.fill(bed,with:.color(wool(0x46231a)))
            g.thread(bed,wool(over ? 0xffdf9f : 0xe8a365),down ? 2.6 : 1.4)
        }
        seat(c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin)
        seat(c.addButton, c.hoveredControl == .add, c.pressedControl == .add)
        seat(c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings)
    }
}
