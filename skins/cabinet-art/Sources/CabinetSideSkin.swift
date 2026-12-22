import DockMagicKit
import SwiftUI

struct CabinetSideSkin: DockSkin {
    let id = "cabinet-side"
    let name = "Cabinet Side"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .white.opacity(0.05), pressed: .white.opacity(0.09),
                   selected: .white.opacity(0.06), text: .white, secondaryText: .white.opacity(0.9),
                   separator: .white.opacity(0.7))
    }

    func background(_ c: SkinContext) -> some View {
        ZStack {
            Canvas { g,s in Panel(c: c).paint(&g,s) }
            DMAnimation(c, fps: 6) { t in
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(mint.opacity(Panel.light(t)), lineWidth: 1.5)
                    .shadow(color: mint.opacity(0.85), radius: 2)
            }
        }
    }
}

private let mint = Color(red: 0.04, green: 1, blue: 0.86)
private let pink = Color(red: 1, green: 0.025, blue: 0.39)
private let inks = [pink, Color(red: 1, green: 0.42, blue: 0.04), mint]

struct Panel {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    static func light(_ t: Double) -> Double { 0.39 + 0.34 * sin(t * .pi / 4) }

    // Pick the biggest upright lever that fits between the hardware and the tiles.
    static func socket(_ size: CGSize, side: Bool, blocked: [CGRect]) -> CGRect? {
        let safe = CGRect(origin: .zero, size: size).insetBy(dx: 2, dy: 2)
        var best: CGRect?
        var score: CGFloat = 0
        let xs = [safe.minX] + blocked.map { $0.maxX + 0.25 }
        let ys = [safe.minY] + blocked.map { $0.maxY + 0.25 }
        for x in xs where x < safe.maxX {
            for y in ys where y < safe.maxY {
                var w = min(28, safe.maxX-x)
                var h = min(38, safe.maxY-y)
                for r in blocked where r.maxX > x && r.maxY > y {
                    if r.minY <= y { w = min(w,r.minX-x-0.25) }
                    else if r.minX < x+w { h = min(h,r.minY-y-0.25) }
                }
                let d = min(w,h*1.4)
                if d >= 8 && d > score {
                    score = d
                    let height = min(h,d*2.2)
                    let cy = side ? y+h/2 : max(y+height/2,min(y+h-height/2,size.height/2))
                    best = CGRect(x:x+(w-d)/2,y:cy-height/2,width:d,height:height)
                }
            }
        }
        return best
    }

    static func lean(_ p: CGPoint, _ target: CGPoint?) -> CGPoint {
        guard let target else { return .zero }
        let x = target.x-p.x, y = target.y-p.y
        let length = max(1,hypot(x,y))
        return CGPoint(x:x/length,y:y/length)
    }

    func paint(_ g: inout GraphicsContext,_ s: CGSize) {
        let bounds = CGRect(origin:.zero,size:s)
        let chrome: [Color] = [.white,.gray,.white,.black,.gray,.white,.gray]
        let bar = Path(roundedRect: bounds,cornerRadius:7)
        g.clip(to:bar)
        g.fill(bar,with:.linearGradient(Gradient(colors:[Color(white:0.17),Color(white:0.035),Color(white:0.09)]),startPoint:.zero,endPoint:CGPoint(x:side ? s.width : 0,y:side ? 0 : s.height)))
        let span = side ? s.height : s.width
        let depth = side ? s.width : s.height
        func point(_ a: CGFloat,_ b: CGFloat) -> CGPoint {
            side ? CGPoint(x:b,y:a) : CGPoint(x:a,y:b)
        }
        let unit = min(depth*0.24,span/9)
        for end in [false,true] {
            for i in 0..<3 {
                let a = end ? span-unit*(4.6-CGFloat(i)) : unit*(0.45+CGFloat(i))
                let b = a + unit*0.87
                var stripe = Path()
                stripe.addLines([point(a+unit*1.3,0),point(b+unit*1.3,0),point(b-unit*1.3,depth),point(a-unit*1.3,depth)])
                stripe.closeSubpath()
                g.fill(stripe,with:.color(inks[i]))
            }
        }
        for k in 0...Int(span/4)+10 {
            let a = CGFloat(k)*4
            var line = Path()
            line.addLines([point(a,0),point(a-36,depth)])
            g.stroke(line,with:.color(.white.opacity(0.045)),lineWidth:0.7)
        }
        let active = c.pressedIndex ?? c.hoveredIndex
        let target = active.flatMap { c.tiles.indices.contains($0) ? c.tiles[$0] : nil }
        let controls = [c.addButton,c.settingsButton,c.pinButton].compactMap{$0}
        for r in c.tiles + controls {
            let hot = r == target
            let radius = min(7,min(r.width,r.height)*0.29)
            let plate = Path(roundedRect:r,cornerRadius:radius)
            g.fill(plate,with:.color(Color(white:0.018).opacity(0.72)))
            if hot {
                g.fill(plate,with:.color(mint.opacity(0.16)))
                g.stroke(plate,with:.color(mint.opacity(0.26)),lineWidth:5)
                g.stroke(plate,with:.color(c.pressedIndex == nil ? mint : pink),lineWidth:2.2)
            } else {
                g.stroke(plate,with:.color(.white.opacity(0.2)),lineWidth:0.8)
            }
        }
        let blocks = c.occupied + [c.separator].compactMap{$0}
        let slot = Self.socket(s,side:side,blocked:blocks)
        if let divider = c.separator {
            g.fill(Path(roundedRect:divider.insetBy(dx:side ? 0 : -1,dy:side ? -1 : 0),cornerRadius:1),with:.color(.black.opacity(0.8)))
        }
        if let slot {
            lever(&g,slot,target.map {CGPoint(x:$0.midX,y:$0.midY)})
        }
        let hardware = controls + [c.separator,slot].compactMap{$0}
        for (i,tile) in c.tiles.enumerated() {
            let neighbor = i > 0 ? c.tiles[i-1] : nil
            if let box = Self.buttonBox(tile,neighbor,side:side,size:s,blocked:hardware) {
                button(&g,box,inks[i%3],active == i)
            }
        }
        g.stroke(Path(roundedRect:bounds.insetBy(dx:1.15,dy:1.15),cornerRadius:6),
                 with:.linearGradient(Gradient(colors:chrome),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)),lineWidth:2.3)
    }

    // Use the two adjoining plate margins, never the text inset.
    static func buttonBox(_ tile: CGRect,_ neighbor: CGRect?,side: Bool,size: CGSize,blocked: [CGRect]) -> CGRect? {
        let safe = CGRect(origin:.zero,size:size).insetBy(dx:2,dy:2)
        let start = side ? tile.minY : tile.minX
        let end = neighbor.map { side ? $0.maxY : $0.maxX } ?? 2
        let d = min(14,start-end+(neighbor == nil ? 4 : 8))
        guard d >= 10 else { return nil }
        let axis = max(2+d/2,(start+end)/2)
        let depth = side ? size.width : size.height
        for cross in [depth-5-d/2,5+d/2,depth/2] {
            let x = side ? cross : axis
            let y = side ? axis : cross
            let box = CGRect(x:x-d/2,y:y-d/2,width:d,height:d)
            if safe.contains(box) && !blocked.contains(where:{$0.intersects(box)}) {return box}
        }
        return nil
    }

    func button(_ g: inout GraphicsContext,_ box: CGRect,_ color: Color,_ down: Bool) {
        let bezel = Path(ellipseIn:box)
        g.fill(bezel,with:.linearGradient(Gradient(colors:down ? [.white,mint] : [.white,.gray,.black,.gray]),startPoint:box.origin,endPoint:CGPoint(x:box.minX,y:box.maxY)))
        let well = box.insetBy(dx:1.3,dy:1.3)
        g.fill(Path(ellipseIn:well),with:.color(.black))
        let pad = down ? 2.9 : 1.6
        let cap = box.insetBy(dx:pad,dy:pad).offsetBy(dx:0,dy:down ? 1.65 : -1.15)
        if down {
            g.fill(Path(ellipseIn:cap),with:.linearGradient(Gradient(colors:[.red,pink,.white]),startPoint:cap.origin,endPoint:CGPoint(x:cap.minX,y:cap.maxY)))
            g.stroke(Path(ellipseIn:box.insetBy(dx:0.8,dy:0.8)),with:.color(.white),lineWidth:1.9)
        } else {
            sphere(&g,cap,color)
            g.fill(Path(ellipseIn:CGRect(x:cap.minX+2,y:cap.minY+1.2,width:cap.width*0.38,height:1.8)),with:.color(.white.opacity(0.92)))
        }
    }

    func sphere(_ g: inout GraphicsContext,_ r: CGRect,_ color: Color) {
        let p = CGPoint(x:r.minX+r.width*0.32,y:r.minY+r.height*0.22)
        g.fill(Path(ellipseIn:r),with:.radialGradient(Gradient(colors:[.white,color,color,.black]),center:p,startRadius:0,endRadius:r.width*0.84))
    }

    static func parts(_ r: CGRect,_ target: CGPoint?,side: Bool) -> (base: CGRect,cap: CGRect) {
        let tilt = lean(CGPoint(x:r.midX,y:r.midY),target)
        let d = min(r.width*0.77,r.height*0.68)
        let h = min(r.height*0.29,r.width*0.43)
        let base = CGRect(x:r.minX,y:r.maxY-h,width:r.width,height:h)
        let travel = (r.width-d)/2
        let x = side ? tilt.y*travel : travel*tilt.x
        let y = side ? max(0,tilt.y)*(r.height-d-h*0.65) : abs(tilt.x)*r.height*0.18
        let cap = CGRect(x:r.midX+x-d/2,y:r.minY+y,width:d,height:d)
        return (base,cap)
    }

    func lever(_ g: inout GraphicsContext,_ r: CGRect,_ target: CGPoint?) {
        let (base,cap) = Self.parts(r,target,side:side)
        let metal: [Color] = [.gray,.white,.gray,.black,.white]
        g.fill(Path(ellipseIn:base),with:.linearGradient(Gradient(colors:metal),startPoint:base.origin,endPoint:CGPoint(x:base.maxX,y:base.minY)))
        g.fill(Path(ellipseIn:base.insetBy(dx:1.2,dy:1)),with:.color(.black))
        var shaft = Path()
        let pivot = base.midX - (cap.midX-base.midX)*(side ? 0.35 : 1.35)
        shaft.addLines([CGPoint(x:pivot,y:base.midY),CGPoint(x:cap.midX,y:cap.midY)])
        g.stroke(shaft,with:.color(.gray),lineWidth:4.5)
        g.stroke(shaft,with:.color(.white),lineWidth:2)
        sphere(&g,cap,pink)
        g.fill(Path(ellipseIn:CGRect(x:cap.minX+cap.width*0.18,y:cap.minY+cap.height*0.12,width:cap.width*0.34,height:cap.height*0.21)),with:.color(.white))
    }
}
