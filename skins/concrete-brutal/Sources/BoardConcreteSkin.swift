import DockMagicKit
import SwiftUI

struct BoardConcreteSkin: DockSkin {
    let id = "board-concrete"
    let name = "Board Concrete"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.06),
                   text: .black, secondaryText: .black, separator: .black.opacity(0.68))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        return ZStack {
            Canvas { g, size in
                let bounds = CGRect(origin: .zero, size: size)
                let controls = [c.pinButton,c.addButton,c.settingsButton,c.separator].compactMap { $0 }
                Concrete.cast(&g, bounds, side, controls, c.tiles)
                for (index, tile) in c.tiles.enumerated() {
                    g.fill(Path(tile), with: .color(.white.opacity(0.22)))
                    if index == (c.pressedIndex ?? c.hoveredIndex) {
                        Concrete.recess(&g, tile, c.pressedIndex != nil)
                    }
                }
                let active = c.pressedControl ?? c.hoveredControl
                let button = active == .add ? c.addButton : active == .settings ? c.settingsButton : active == .pin ? c.pinButton : nil
                if let button { Concrete.recess(&g, button, c.pressedControl != nil) }
            }
            DMAnimation(c, fps: 2) { time in
                let p = Concrete.sun(time)
                LinearGradient(colors: [.white.opacity(0.35),.white.opacity(0.04),.black.opacity(0.09)],
                               startPoint: UnitPoint(x: side ? 0 : p, y: side ? p : 0),
                               endPoint: UnitPoint(x: side ? 0.25 : p+1, y: side ? p+1 : 0.25))
            }
        }
        .shadow(color: .black.opacity(0.78), radius: 1.6, x: c.edge == .right ? -2 : 2, y: side ? 2 : -2)
    }
}

enum Concrete {
    static func sun(_ t: Double) -> Double { 0.52 * sin(t * .pi / 48) }
    static func panels(_ length: CGFloat, _ thickness: CGFloat) -> Int {
        max(1, Int((length / max(110, thickness * 3)).rounded()))
    }

    static func seam(_ u: CGFloat, _ span: CGFloat, _ side: Bool, _ tiles: [CGRect]) -> CGFloat {
        let gaps = zip(tiles,tiles.dropFirst()).map { a,b in
            side ? (a.maxY+b.minY)/2 : (a.maxX+b.minX)/2
        }
        return gaps.filter { abs($0-u) < span*0.42 }.min { abs($0-u) < abs($1-u) } ?? u
    }

    static func cast(_ g: inout GraphicsContext, _ b: CGRect, _ side: Bool, _ controls: [CGRect], _ tiles: [CGRect]) {
        let length = side ? b.height : b.width
        let depth = side ? b.width : b.height
        guard depth > 0, length > 0 else { return }
        func rect(_ u: CGFloat, _ v: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            side ? CGRect(x:v,y:u,width:h,height:w) : CGRect(x:u,y:v,width:w,height:h)
        }
        var seed: UInt64 = 7701
        func random() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 40) / 16777216
        }
        g.fill(Path(b), with: .color(Color(red:0.72,green:0.745,blue:0.762)))
        let n = panels(length, depth)
        let span = length / CGFloat(n)
        for i in 0..<n {
            let u = CGFloat(i)*span
            for j in 0..<3 {
                let v = depth * CGFloat(j)/3
                g.fill(Path(rect(u,v,span,depth/3)), with: .color(.black.opacity(random()*0.073)))
                if j > 0 {
                    g.fill(Path(rect(u,v,span,0.6)), with: .color(.black.opacity(0.23)))
                    g.fill(Path(rect(u,v+0.6,span,0.6)), with: .color(.white.opacity(0.4)))
                }
            }
        }
        // Broken fibres left by the shuttering, then fine aggregate.
        for tone in [Color.black, Color.white] {
            var grain = Path()
            for _ in 0..<Int(length*depth/65) {
                let u = random()*length, v = random()*depth
                let end = min(length,u+random()*46)
                grain.move(to:rect(u,v,0,0).origin)
                grain.addQuadCurve(to:rect(end,v+random()-0.5,0,0).origin,
                                   control:rect((u+end)/2,v+random()*2-1,0,0).origin)
            }
            g.stroke(grain,with:.color(tone.opacity(0.09)),lineWidth:0.48)
            var grit = Path()
            for _ in 0..<Int(length*depth/3) {
                grit.addRect(rect(random()*length,random()*depth,0.35+random(),0.35+random()*0.6))
            }
            g.fill(grit,with:.color(tone.opacity(0.125)))
        }
        for _ in 0..<Int(length*depth/155) {
            let d = 0.7 + random()*1.4
            let hole = rect(2+random()*(length-5),2+random()*(depth-5),d,d*0.83)
            if controls.contains(where: { $0.intersects(hole) }) { continue }
            g.fill(Path(ellipseIn:hole.offsetBy(dx:0,dy:0.55)),with:.color(.white.opacity(0.5)))
            g.fill(Path(ellipseIn:hole),with:.color(.black.opacity(0.31)))
        }
        for i in 0..<n {
            let u = CGFloat(i)*span
            if i > 0 {
                let position = seam(u,span,side,tiles)
                let joint = rect(position,0,0.85,depth)
                if !controls.contains(where: { $0.insetBy(dx:-2,dy:-2).intersects(joint) }) {
                    g.fill(Path(joint),with:.color(.black.opacity(0.58)))
                    g.fill(Path(rect(position+0.85,0,0.7,depth)),with:.color(.white.opacity(0.78)))
                }
            }
            let d = min(6.5,depth*0.122)
            for x in [u+span*0.25,u+span*0.75] {
                for y in [0.95,depth-d-0.95] {
                    let hole = rect(x-d/2,y,d,d)
                    if controls.contains(where: { $0.insetBy(dx:-1,dy:-1).intersects(hole) }) { continue }
                    g.fill(Path(ellipseIn:hole.offsetBy(dx:0,dy:0.8)),with:.color(.white.opacity(0.9)))
                    g.fill(Path(ellipseIn:hole),with:.linearGradient(Gradient(colors:[.black,Color(white:0.48)]),
                        startPoint:hole.origin,endPoint:CGPoint(x:hole.midX,y:hole.maxY)))
                }
            }
        }
        g.fill(Path(rect(0,depth-1.5,length,1.5)),with:.color(.black.opacity(0.4)))
        g.stroke(Path(b.insetBy(dx:0.45,dy:0.45)),with:.color(.black.opacity(0.54)),lineWidth:0.9)
    }

    static func recess(_ g: inout GraphicsContext, _ r: CGRect, _ pressed: Bool) {
        let w = min(pressed ? 4.0 : 3.0, min(r.width,r.height)*0.11)
        let floor = r.insetBy(dx:w,dy:w)
        g.fill(Path(r),with:.color(.black.opacity(pressed ? 0.21 : 0.16)))
        var rim = Path(r)
        rim.addRect(floor)
        g.fill(rim,with:.color(.white.opacity(0.9)),style:FillStyle(eoFill:true))
        var wall = Path()
        wall.addLines([r.origin,CGPoint(x:r.maxX,y:r.minY),CGPoint(x:floor.maxX,y:floor.minY),
                       floor.origin,CGPoint(x:floor.minX,y:floor.maxY),CGPoint(x:r.minX,y:r.maxY)])
        wall.closeSubpath()
        g.fill(wall,with:.color(Color(white:0.135)))
        g.stroke(Path(r.insetBy(dx:0.45,dy:0.45)),with:.color(.black.opacity(0.85)),lineWidth:0.9)
        g.fill(Path(floor),with:.linearGradient(Gradient(colors:[.black.opacity(0.34),.clear]),
            startPoint:floor.origin,endPoint:floor.origin.applying(CGAffineTransform(translationX:0,y:7))))
    }
}
