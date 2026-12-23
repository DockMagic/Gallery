import DockMagicKit
import SwiftUI

struct RoadSignsSkin: DockSkin {
    let id = "road-signs"
    let name = "Road Signs"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: ink(0xe0f6ee), separator: .white.opacity(0.7))
    }
    func background(_ c: SkinContext) -> some View { Gantry(c: c) }
}

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

enum Beam {
    static func span(_ length: CGFloat, _ phase: Double) -> CGFloat {
        (phase * 1.8 - 0.4) * length
    }
    static let duration = 1.55
    static let tail = 0.5
    static func glow(_ seconds: Double) -> Double {
        let f = max(0,min(1,seconds/0.32,(duration+tail-seconds)/tail))
        return f*f*(3-2*f)
    }
    static func joints(_ width: CGFloat,_ depth: CGFloat) -> [CGFloat] {
        let count = max(1,Int((width / max(1,depth*3.65)).rounded()))
        let pitch = width/CGFloat(count)
        return (0...count).map { i in
            let jitter = (i == 0 || i == count) ? 0 : 0.10*sin(Double(i)*2.32)
            return pitch*(CGFloat(i)+jitter)
        }
    }
    static func plate(_ r: CGRect, side: Bool) -> CGRect {
        r.insetBy(dx: side ? min(6,r.width*0.118) : -1.6, dy: side ? 1 : min(3.6,r.height*0.09))
    }
}

private struct Gantry: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            Canvas { g, size in
                steel(&g, size)
                for (i,t) in c.tiles.enumerated() {
                    sign(&g, Beam.plate(t,side:side), i)
                }
                socket(&g,c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
                socket(&g,c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
                socket(&g,c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i), c.pressedIndex == nil {
                let r = Beam.plate(c.tiles[i],side:side)
                if c.isPreview || reduce {
                    flare(r,Beam.duration/2)
                } else if let start {
                    DMAnimation(c, fps: 30) { _ in
                        flare(r,Date().timeIntervalSince(start))
                    }
                }
            }
        }
        .task(id:c.hoveredIndex) {
            start = nil
            guard c.hoveredIndex != nil, !reduce, !c.isPreview else { return }
            start = Date()
            do { try await Task.sleep(for:.seconds(Beam.duration + Beam.tail)) } catch { return }
            start = nil
        }
    }
    func steel(_ g: inout GraphicsContext,_ size: CGSize) {
        var a = g
        if side {
            a.translateBy(x:size.width,y:0)
            a.rotate(by:.degrees(90))
        }
        guard size.width > 0, size.height > 0 else { return }
        let w = side ? size.height : size.width
        let h = side ? size.width : size.height
        let d = min(h*0.19,side ? 9 : 8.5)
        func strip(_ y:CGFloat,_ height:CGFloat,_ colors:[Int]) {
            a.fill(Path(CGRect(x:0,y:y,width:w,height:height)),with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:.init(x:0,y:y),endPoint:.init(x:0,y:y+height)))
        }
        strip(0,h,[0x101d39,0x233961,0x466394,0x263c66,0x101e39])
        strip(h*0.39,h*0.22,[0xd6e0ec,0x75869e,0x40516b,0x243045])
        strip(h*0.61,1.5,[0x0c1b32,0x27344a])
        let flange = [0xe1ecf5,0x8999aa,0x49586c,0x19283d]
        let joints = Beam.joints(w,d)
        for y in [CGFloat(0),h-d] {
            for i in 1..<joints.count {
                for flip in [false,true] {
                    var brace = Path()
                    brace.move(to:CGPoint(x:joints[i-1],y:flip ? y+d : y))
                    brace.addLine(to:CGPoint(x:joints[i],y:flip ? y : y+d))
                    a.stroke(brace.offsetBy(dx:0,dy:0.6),with:.color(ink(0x09152b)),lineWidth:3.0)
                    a.stroke(brace,with:.color(ink(flip ? 0x78899d : 0x576b85)),lineWidth:2.4)
                    a.stroke(brace.offsetBy(dx:0,dy:-0.6),with:.color(ink(flip ? 0xd6e0ee : 0xb7c9dc)),lineWidth:1.1)
                }
            }
            let chord = [0xe3efff,0xa2b3c7,0x425572]
            strip(y,1.75,chord)
            strip(y+d-1.75,1.75,chord)
            for i in 1..<(joints.count-1) {
                let p = CGPoint(x:joints[i],y:y+d/2)
                let cy = p.y
                let plate = CGRect(x:p.x-2.8,y:y+0.4,width:5.6,height:d-0.8)
                let gusset = Path(roundedRect:plate,cornerRadius:1)
                a.fill(gusset,with:.linearGradient(Gradient(colors:flange.map(ink)),startPoint:.init(x:p.x,y:plate.minY),endPoint:.init(x:p.x,y:plate.maxY)))
                let head = Path(ellipseIn:CGRect(x:p.x-1.1,y:cy-1.1,width:2.2,height:2.2))
                a.fill(head.offsetBy(dx:0,dy:0.6),with:.color(ink(0x172539)))
                a.fill(head,with:.color(ink(0xd2dfe9)))
            }
        }
        for x in [CGFloat(0),w-4] + c.tiles.flatMap({ t in
            let lo = side ? t.minY : t.minX
            let hi = side ? t.maxY : t.maxX
            return [lo+3,hi-7]
        }) {
            a.fill(Path(CGRect(x:x,y:x == 0 || x == w-4 ? 0 : d-1,width:4,height:x == 0 || x == w-4 ? h : h-2*d+2)),with:.linearGradient(Gradient(colors:flange.map(ink)),startPoint:.init(x:x,y:0),endPoint:.init(x:x+4,y:0)))
        }
    }
    func socket(_ g: inout GraphicsContext,_ rect:CGRect?,_ hot:Bool,_ down:Bool) {
        guard let t = rect else { return }
        let d = min(t.width,t.height)
        let rail = side
            ? CGRect(x:7,y:t.midY-d*0.31,width:max(0,c.size.width-14),height:d*0.62)
            : CGRect(x:t.midX-d*0.31,y:7,width:d*0.62,height:max(0,c.size.height-14))
        let from = CGPoint(x:rail.minX,y:rail.minY)
        let to = CGPoint(x:side ? rail.minX : rail.maxX,y:side ? rail.maxY : rail.minY)
        if rect != c.settingsButton {
            g.fill(Path(rail),with:.linearGradient(Gradient(colors:[0x192637,0xcedae5,0x74869e,0x394d66,0x0d1c34].map(ink)),startPoint:from,endPoint:to))
        }
        let r = CGRect(x:t.midX-d/2,y:t.midY-d/2,width:d,height:d)
        g.fill(Path(ellipseIn:r),with:.linearGradient(Gradient(colors:[ink(0x263649),ink(0xdbe8f5)]),startPoint:.init(x:0,y:r.minY),endPoint:.init(x:0,y:r.maxY)))
        g.fill(Path(ellipseIn:r.insetBy(dx:1.6,dy:1.6)),with:.color(ink(down ? 0x071629 : hot ? 0x007458 : 0x243850)))
    }
    func sign(_ g: inout GraphicsContext,_ r:CGRect,_ i:Int) {
        let down = c.pressedIndex == i
        let p = Path(roundedRect:r,cornerRadius:6)
        g.fill(p.offsetBy(dx:0,dy:0.8),with:.color(ink(0x071427)))
        g.fill(p,with:.linearGradient(Gradient(colors:(down ? [0x002f2a,0x00543d,0x003429] : [0x00654b,0x00543c,0x004631]).map(ink)),startPoint:.init(x:0,y:r.minY),endPoint:.init(x:0,y:r.maxY)))
        g.stroke(p,with:.color(ink(0x132637)),lineWidth:1)
        let line = Path(roundedRect:r.insetBy(dx:2,dy:2),cornerRadius:4)
        g.stroke(line,with:.color(down ? ink(0xffdf95) : ink(0xf1fff6)),lineWidth:down ? 2.6 : 1.65)
        bolts(&g,r)
    }
    func bolts(_ g: inout GraphicsContext,_ r:CGRect) {
        let b:CGFloat = side ? 4.6 : 4.1
        for x in [r.minX+5.4,r.maxX-5.4] {
            for y in [r.minY+4.45,r.maxY-4.45] {
                let bolt = CGRect(x:x-b/2,y:y-b/2,width:b,height:b)
                g.fill(Path(ellipseIn:bolt.insetBy(dx:-0.65,dy:-0.65).offsetBy(dx:0,dy:0.25)),with:.color(ink(0x00201f)))
                g.fill(Path(ellipseIn:bolt),with:.linearGradient(Gradient(colors:[Color.white,ink(0xf5fbff),ink(0x495466)]),startPoint:.init(x:x-1,y:bolt.minY),endPoint:.init(x:x+1,y:bolt.maxY)))
            }
        }
    }
    func flare(_ r:CGRect,_ seconds:Double) -> some View {
        Canvas { g,_ in
            let phase = min(1,max(0,seconds/Beam.duration))
            let length = side ? r.height : r.width
            let mid = Beam.span(length,phase)
            func point(_ along:CGFloat) -> CGPoint {
                side ? CGPoint(x:r.midX+along*0.18,y:r.minY+mid+along)
                     : CGPoint(x:r.minX+mid+along,y:r.midY-along*0.18)
            }
            g.clip(to:Path(roundedRect:r,cornerRadius:6))
            let light = ink(0x14f58c)
            let face = Path(roundedRect:r.insetBy(dx:2.7,dy:2.7),cornerRadius:3.3)
            let wash = Gradient(stops:[
                .init(color:light.opacity(0.115),location:0),
                .init(color:light.opacity(0.125),location:0.38),
                .init(color:light.opacity(0.17),location:0.61),
                .init(color:.clear,location:1)
            ])
            var enamel = g
            enamel.opacity = Beam.glow(seconds)
            enamel.fill(face,with:.linearGradient(wash,startPoint:point(-length*0.78),endPoint:point(length*0.50)))
            let path = Path(roundedRect:r.insetBy(dx:2,dy:2),cornerRadius:4)
            let radius = min(52,max(13,length*0.30))
            var rim = g
            rim.opacity = max(0,min(1,phase*9,(1-phase)*9))
            for (width,color) in [(6.5,light.opacity(0.24)),(4.6,ink(0x83ffba).opacity(0.48)),(2.5,Color.white)] {
                rim.stroke(path,with:.linearGradient(Gradient(colors:[.clear,color,color,.clear]),startPoint:point(-radius),endPoint:point(radius)),lineWidth:width)
            }
            bolts(&g,r)
        }
    }
}
