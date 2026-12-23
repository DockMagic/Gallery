import DockMagicKit
import SwiftUI

struct LivingVeinsSkin: DockSkin {
    let id = "living-veins"
    let name = "Living Veins"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.55))
    }
    func background(_ c: SkinContext) -> some View { Blade(c: c) }
}

func green(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}

struct Sap {
    var phase = 0.0
    var start = 0.0
    var rising = false
    var duration: Double { rising ? (1-phase)*1.5 : phase }
    func position(_ now: Double) -> Double {
        let elapsed = max(0,now-start)
        return min(1,max(0,phase + (rising ? elapsed/1.5 : -elapsed)))
    }
    func reach(_ now: Double) -> Double {
        let t = position(now)
        return t*t*(3-2*t)
    }
    func turning(at now: Double, toward active: Bool) -> Sap {
        Sap(phase:position(now),start:now,rising:active)
    }
}

struct Blade: View {
    let c: SkinContext
    var body: some View {
        let leaf = Leaf(c:c)
        ZStack {
            Canvas { g,_ in leaf.paint(&g) }
            // Keep the exiting cell alive while its neighbour starts climbing.
            ForEach(c.tiles.indices, id: \.self) { index in
                CellLight(leaf:leaf,index:index)
            }
        }
    }
}

struct CellLight: View {
    let leaf: Leaf
    let index: Int
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var sap = Sap()
    @State private var moving = false
    var c: SkinContext { leaf.c }
    enum Mode { case idle, hover, pressed, preview, steady, off }
    var mode: Mode {
        if c.pressedIndex == index { return .pressed }
        let active = c.hoveredIndex == index
        if c.isPreview { return active ? .preview : .off }
        if reduced { return active ? .steady : .off }
        return active ? .hover : .idle
    }
    var body: some View {
        ZStack {
            Color.clear
            if mode == .preview { light(0.79) }
            else if mode == .pressed || mode == .steady { light(1) }
            else if mode != .off {
                if moving {
                    DMAnimation(c, fps:30) { _ in
                        light(sap.reach(Date.timeIntervalSinceReferenceDate))
                    }
                } else if sap.phase == 1 { light(1) }
            }
        }
        .task(id:mode) {
            guard !Task.isCancelled else { return }
            guard mode == .idle || mode == .hover else {
                moving = false
                sap = Sap(phase:mode == .off ? 0 : 1,start:Date.timeIntervalSinceReferenceDate,rising:mode != .off)
                return
            }
            let flow = sap.turning(at:Date.timeIntervalSinceReferenceDate,toward:mode == .hover)
            sap = flow
            moving = flow.duration > 0
            guard moving else { return }
            do { try await Task.sleep(for:.seconds(flow.duration)) } catch { return }
            guard !Task.isCancelled else { return }
            sap = Sap(phase:flow.rising ? 1 : 0,rising:flow.rising)
            moving = false
        }
    }
    func light(_ amount: Double) -> some View {
        Canvas { g,_ in leaf.illuminate(&g,index,amount) }
    }
}

// Draw in blade coordinates, with the rib along the lower margin.
struct Leaf {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var w: CGFloat { side ? c.size.height : c.size.width }
    var h: CGFloat { side ? c.size.width : c.size.height }
    var rib: CGFloat { h - (side ? 4.1 : 4.4) }
    func rect(_ r: CGRect) -> CGRect {
        guard side else { return r }
        return CGRect(x:r.minY,y:c.edge == .left ? h-r.maxX : r.minX,width:r.height,height:r.width)
    }
    func orient(_ g: inout GraphicsContext) {
        if side {
            g.concatenate(CGAffineTransform(a:0,b:1,c:c.edge == .left ? -1 : 1,d:0,tx:c.edge == .left ? h : 0,ty:0))
        }
    }
    func line(_ g: inout GraphicsContext,_ path: Path,_ width: CGFloat,_ color: Color,_ dy: CGFloat = 0) {
        g.stroke(path.offsetBy(dx:0,dy:dy),with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    func wash(_ g: inout GraphicsContext,_ path: Path,_ shades: [Int],_ a: CGPoint,_ b: CGPoint) {
        g.fill(path,with:.linearGradient(Gradient(colors:shades.map(green)),startPoint:a,endPoint:b))
    }
    var apex: CGPoint { CGPoint(x:w,y:h*(side ? 0.54 : 0.58)) }
    var shoulder: CGFloat { max(0,w-(side ? 37 : 51)) }
    func outline() -> Path {
        var p = Path()
        p.move(to:CGPoint(x:0,y:h*0.54))
        p.addCurve(to:CGPoint(x:36,y:0),control1:CGPoint(x:0,y:h*0.21),control2:CGPoint(x:12,y:0))
        p.addLine(to:CGPoint(x:shoulder,y:0))
        p.addCurve(to:apex,control1:CGPoint(x:w-(side ? 7 : 10),y:0),control2:CGPoint(x:w-(side ? 14 : 18),y:h*0.40))
        p.addCurve(to:CGPoint(x:shoulder,y:h),control1:CGPoint(x:w-(side ? 8 : 15),y:h*0.76),control2:CGPoint(x:w-(side ? 5 : 8),y:h))
        p.addLine(to:CGPoint(x:30,y:h))
        p.addCurve(to:CGPoint(x:0,y:h*0.54),control1:CGPoint(x:17,y:h),control2:CGPoint(x:0,y:h*0.72))
        p.closeSubpath()
        return p
    }

    func midrib(_ g: inout GraphicsContext) {
        var axis = Path()
        axis.move(to:CGPoint(x:0,y:rib))
        axis.addLine(to:CGPoint(x:shoulder,y:rib))
        axis.addCurve(to:apex,control1:CGPoint(x:w-(side ? 8 : 10),y:rib),control2:CGPoint(x:w-(side ? 10 : 16),y:h*0.75))
        let stem = Vein(axis,rib:rib,crown:2*rib-h,trunk:true)
        g.fill(stem.ribbon(1),with:.color(green(0x42722b)))
        g.fill(stem.ribbon(0.77),with:.color(green(0x97c353)))
        g.fill(stem.ribbon(0.32).offsetBy(dx:0,dy:-1),with:.color(green(0xd9f58c)))
    }

    // Both halves run from the trunk to the crown. Adjacent cells share a lateral.
    func halves(_ i: Int) -> [Path] {
        let r = rect(c.tiles[i])
        let pad: CGFloat = side ? 2.8 : 4.3
        let crown: CGFloat = r.width < 62 ? 3.6 : (side ? 7 : 8)
        let root = r.midX - min(9,r.width*0.08)
        let tip: CGFloat = r.midX + min(10,r.width*0.09)
        return [CGFloat(-1),CGFloat(1)].map { sign in
            let x: CGFloat = r.midX + sign*(r.width/2+pad)
            let j = i + (sign > 0 ? 1 : 0)
            // Share the slight bulge around compact gauges with both neighbours.
            let before = j > 0 && rect(c.tiles[j-1]).width < 61
            let after = j < c.tiles.count && rect(c.tiles[j]).width < 61
            let bulge: CGFloat = side && before != after ? (before ? 2.8 : -2.8) : 0
            let bend: CGFloat = 1.15 + 0.72*sin(Double(j)*4.17)
            let span: CGFloat = min(r.width*(sign < 0 ? 0.34 : 0.245),(side ? 20 : 15)+5*bend)
            let curl = min(r.width*0.34,span*(sign < 0 ? 0.65 : 1.6))
            var p = Path()
            p.move(to:CGPoint(x:root,y:rib))
            p.addLine(to:CGPoint(x:x-sign*span,y:rib))
            p.addCurve(to:CGPoint(x:x-bend,y:h*0.67),
                       control1:CGPoint(x:x-sign*span*0.28,y:rib),
                       control2:CGPoint(x:x-bend-1,y:h*0.87))
            p.addCurve(to:CGPoint(x:x+bend,y:h*0.31),
                       control1:CGPoint(x:x+bulge,y:h*0.54),
                       control2:CGPoint(x:x+bulge,y:h*0.45))
            p.addCurve(to:CGPoint(x:x-sign*curl,y:crown),
                       control1:CGPoint(x:x+bend+1,y:h*0.12),
                       control2:CGPoint(x:x-sign*curl*0.42,y:crown))
            let bow: CGFloat = r.width > 110 ? 5.8*sin(Double(j)*3.7+1) : -1.0
            p.addCurve(to:CGPoint(x:tip,y:crown),
                       control1:CGPoint(x:x-sign*curl*1.12,y:crown),
                       control2:CGPoint(x:(x-sign*curl+tip)/2,y:crown+bow))
            return p
        }
    }
    func paint(_ g: inout GraphicsContext) {
        orient(&g)
        // Exposed petiole joins the rib below the rounded base.
        var stalk = Path()
        stalk.move(to:CGPoint(x:4,y:rib-7))
        stalk.addCurve(to:CGPoint(x:29,y:rib),control1:CGPoint(x:10,y:rib-1),control2:CGPoint(x:19,y:rib))
        line(&g,stalk,8,green(0x42722b))
        line(&g,stalk,6,green(0x97c353))
        line(&g,stalk,2.5,green(0xd9f58c),-1)
        let edge = outline()
        g.clip(to:edge)
        wash(&g,edge,[0x7dbd43,0x16874b,0x004831,0x08723b,0x173f17],.zero,CGPoint(x:0,y:h))
        // Broad folded lamina visible around the controls and shoulders.
        for (i,r) in c.occupied.map(rect).enumerated() {
            let x = r.minX
            let d = h*(0.27+0.16*cos(Double(i)*2.3))
            var fold = Path()
            fold.move(to:CGPoint(x:x-d,y:h))
            fold.addQuadCurve(to:CGPoint(x:x+d,y:0),control:CGPoint(x:x-5,y:h*0.21))
            fold.addLine(to:CGPoint(x:x+d+25,y:0))
            fold.closeSubpath()
            wash(&g,fold,[0x97ca4f,0x218b42,0x035333],CGPoint(x:x,y:0),CGPoint(x:x+26,y:16))
        }
        // Roots disappear under the face, leaving only the sweep out of the crown.
        for (i,tile) in c.tiles.enumerated() {
            let r = rect(tile)
            let count = max(1,Int(r.width/70))
            for j in 0..<count {
                let a = Double(i*7+j*3)
                let x: CGFloat = r.minX + r.width*(Double(j)+0.42+0.14*cos(a))/Double(count)
                let d: CGFloat = min(r.width*0.32,20+9*sin(a*1.5))
                var vein = Path()
                vein.move(to:CGPoint(x:x-9,y:13))
                vein.addCurve(to:CGPoint(x:x+d,y:-1),control1:CGPoint(x:x,y:5),
                              control2:CGPoint(x:x+d*0.57,y:6+2*cos(a)))
                line(&g,vein,1.9,green(0x07552b).opacity(0.55),0.6)
                line(&g,vein,1.1,green(0xafd968))
            }
        }
        var veins = [Vein]()
        for i in c.tiles.indices {
            let paths = halves(i)
            for p in paths {
                var half = p
                half.closeSubpath()
                g.fill(half,with:.color(green(0x032b20)))
                veins.append(Vein(p,rib:rib,crown:8))
            }
            let r = rect(c.tiles[i])
            let reach = min(10,r.width*0.09)+1
            g.fill(Path(CGRect(x:r.midX-reach,y:10,width:reach*2,height:h-20)),with:.color(green(0x032b20)))
        }
        // Flared bases grow from the midrib into each lateral vein.
        for i in c.tiles.indices {
            let x = rect(c.tiles[i]).minX - (side ? 2.8 : 4.3)
            let spread = min(29,rect(c.tiles[i]).width*0.32)*(0.84+0.16*cos(Double(i)*3.5))
            var base = Path()
            base.move(to:CGPoint(x:x-spread,y:rib))
            base.addQuadCurve(to:CGPoint(x:x,y:h*0.55),control:CGPoint(x:x-4,y:rib-3))
            base.addQuadCurve(to:CGPoint(x:x+spread*0.63,y:rib),control:CGPoint(x:x+1,y:rib-3))
            wash(&g,base,[0x084d27,0x58a739,0xbeea68],CGPoint(x:x,y:h*0.62),CGPoint(x:x-8,y:rib))
        }
        for (scale,shade,offset) in [(1.25,0x001e13,0.8),(1.0,0x397932,0.0),(0.74,0x87b851,-0.25),(0.32,0xc8e482,-0.56)] {
            for vein in veins {
                g.fill(vein.ribbon(scale).offsetBy(dx:0,dy:offset),with:.color(green(shade)))
            }
        }
        midrib(&g)
        for j in 0...c.tiles.count where !c.tiles.isEmpty {
            let x = j == c.tiles.count ? rect(c.tiles[j-1]).maxX + (side ? 2.8 : 4.3) : rect(c.tiles[j]).minX - (side ? 2.8 : 4.3)
            var joint = Path()
            joint.move(to:CGPoint(x:x-15,y:rib))
            joint.addQuadCurve(to:CGPoint(x:x-1,y:rib-16),control:CGPoint(x:x-3,y:rib-3))
            joint.addQuadCurve(to:CGPoint(x:x+10,y:rib),control:CGPoint(x:x+1,y:rib-4))
            joint.addQuadCurve(to:CGPoint(x:x-15,y:rib),control:CGPoint(x:x,y:rib+4))
            wash(&g,joint,[0x87b851,0xc5e878,0x91bc4e],CGPoint(x:x,y:rib-14),CGPoint(x:x,y:rib+2))
        }
        for (k,button) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
            guard let button else { continue }
            let r = rect(button).insetBy(dx:0.4,dy:0.4)
            let seat = Path(roundedRect:r,cornerRadius:r.height*0.42)
            let active = [c.hoveredControl == .add,c.hoveredControl == .settings,c.hoveredControl == .pin][k]
            let down = [c.pressedControl == .add,c.pressedControl == .settings,c.pressedControl == .pin][k]
            line(&g,seat,3,down ? green(0xf0ff55) : active ? green(0xbfff16) : green(0x96c950))
            wash(&g,seat,[0x001f14,0x075335],r.origin,CGPoint(x:r.midX,y:r.maxY))
        }
        clearGauges(&g)
        splits(&g)
    }
    func clearGauges(_ g: inout GraphicsContext, masking: Bool = false) {
        // Preserve the same quiet disc in the animated layer, even at peak glow.
        if masking { g.blendMode = .destinationOut }
        for tile in c.tiles {
            let r = rect(tile)
            guard r.width < 61 else { continue }
            let radius = min(28.6,h/2-3,r.width/2+1.1)
            let disc = CGRect(x:r.midX-radius,y:r.midY-radius,width:2*radius,height:2*radius)
            g.fill(Path(ellipseIn:disc),with:.color(green(0x032b20)))
        }
    }
    func splits(_ g: inout GraphicsContext, mask: Bool = false) {
        for i in SapTear.indices(c.tiles.count) {
            let x = rect(c.tiles[i]).minX - (side ? 2.8 : 4.3)
            let run: CGFloat = 7 + 2*cos(Double(i)*1.15)
            let depth: CGFloat = min(21,h*(0.265 + 0.035*sin(Double(i))))
            var cut = Path()
            cut.move(to:CGPoint(x:x+run,y:0))
            cut.addQuadCurve(to:CGPoint(x:x+0.1,y:depth-1),control:CGPoint(x:x+1,y:depth*0.43))
            cut.addQuadCurve(to:CGPoint(x:x+1.5,y:depth-0.7),control:CGPoint(x:x-0.1,y:depth+1.6))
            cut.addQuadCurve(to:CGPoint(x:x+run+6.4,y:0),control:CGPoint(x:x+5.5,y:depth*0.43))
            if !mask { line(&g,cut,1.2,green(0xc8e482)) }
            cut.addLine(to:CGPoint(x:x+run+7,y:-2))
            cut.addLine(to:CGPoint(x:x+run,y:-2))
            cut.closeSubpath()
            var hole = g
            hole.blendMode = .destinationOut
            if mask { line(&hole,cut,1.2,.black) }
            hole.fill(cut,with:.color(.black))
        }
    }
    func illuminate(_ g: inout GraphicsContext,_ i: Int,_ progress: Double) {
        guard progress > 0 else { return }
        orient(&g)
        g.clip(to:outline())
        var lit = Path()
        var tips = Path()
        for p in halves(i) {
            lit.addPath(p.trimmedPath(from:0,to:progress))
            tips.addPath(p.trimmedPath(from:max(0,progress-0.055),to:progress))
        }
        let pressed = c.pressedIndex == i
        line(&g,lit,pressed ? 11 : 9,green(0x81ff00).opacity(pressed ? 0.40 : 0.19))
        var profile = Path()
        for p in halves(i) { profile.addPath(Vein(p,rib:rib,crown:8).ribbon(1.17)) }
        var core = g
        core.clip(to:profile)
        line(&core,lit,6,green(0x62ee02))
        line(&core,lit,4.4,green(0xcaff00))
        line(&core,lit,pressed ? 4 : 2,green(0xf6ff87),-0.65)
        line(&core,tips,4,green(0xfaff83))
        clearGauges(&g, masking:true)
        splits(&g, mask:true)
    }
}


enum SapTear {
    static func indices(_ count: Int) -> [Int] {
        guard count > 1 else { return [] }
        if count < 3 { return [1] }
        if count < 8 { return [1,max(2,count-2)] }
        return [1,count/2,count-2]
    }
}
