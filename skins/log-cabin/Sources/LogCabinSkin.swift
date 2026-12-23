import DockMagicKit
import SwiftUI

func pine(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct LogCabinSkin: DockSkin {
    let id = "log-cabin"
    let name = "Log Cabin"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: pine(0x351908), secondaryText: pine(0x63361b), separator: pine(0x51250e))
    }
    func background(_ c: SkinContext) -> some View { Cabin(c: c) }
}

struct Cabin: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let wall = Timber(c: c)
        Canvas { g,_ in wall.paint(&g) }
            .overlay {
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    if c.isPreview || reduce || c.pressedIndex != nil {
                        Canvas { g,_ in wall.light(&g,i,0.62) }
                    } else {
                        DMAnimation(c, fps: 30) { t in
                            Canvas { g,_ in wall.light(&g,i,Timber.phase(t)) }
                        }
                    }
                }
            }
    }
}

struct Timber {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    static func phase(_ t: Double) -> Double { (t/6).truncatingRemainder(dividingBy: 1) }
    static func pulse(_ p: Double,_ j: Int) -> Double {
        pow(0.5 + 0.5*cos(2 * .pi * (2*p - Double(j)*0.24)), 3)
    }
    func shade(_ g: inout GraphicsContext,_ path: Path,_ colors: [Int], across: Bool = false) {
        let r = path.boundingRect
        g.fill(path,with:.linearGradient(Gradient(colors:colors.map(pine)),startPoint:r.origin,
            endPoint:CGPoint(x:across ? r.maxX : r.minX,y:across ? r.minY : r.maxY)))
    }
    func paint(_ g: inout GraphicsContext) {
        var logs = g
        if side { logs.translateBy(x:depth,y:0); logs.rotate(by:.degrees(90)) }
        logs.fill(Path(CGRect(x:0,y:0,width:length,height:depth)),with:.color(pine(0xffe6bb)))
        let seam = depth*0.098
        let widths = [0.28,0.25,0.274]
        var y = 0.0
        for j in 0..<3 {
            let h = Double(depth)*widths[j]
            let r = CGRect(x:0,y:y,width:length,height:h)
            let log = Path(roundedRect:r,cornerRadius:h*0.26)
            shade(&logs,log,[0x925125,0xe8b373,0xe2a461,0xc7803e,0x975126,0x663214,0x371806])
            var grain = logs
            grain.clip(to:log)
            // Long planes left by a drawknife.
            var x = -35.0 * Double(j+1)
            while x < length {
                let v = sin(x*0.17+Double(j))
                let w = 128+v*49
                let top = y+h*(0.37+v*0.19)
                var plane = Path()
                plane.move(to:CGPoint(x:x,y:top))
                plane.addLine(to:CGPoint(x:x+w*0.65,y:top-h*0.11))
                plane.addLine(to:CGPoint(x:x+w,y:top+h*0.06))
                plane.addQuadCurve(to:CGPoint(x:x,y:top),control:CGPoint(x:x+w*0.38,y:top+h*0.45))
                let wash = pine(v > 0 ? 0xffda8c : 0x6a2a0c)
                grain.fill(plane,with:.linearGradient(Gradient(colors:[wash.opacity(0),wash.opacity(0.14),wash.opacity(0)]),
                    startPoint:CGPoint(x:x,y:top),endPoint:CGPoint(x:x+w,y:top)))
                x += w+34+24*cos(x*0.39)
            }
            let slots = c.tiles.map { side ? $0.maxY : $0.maxX }.sorted()
            for (index,edge) in slots.enumerated() where index%3 == j || (index == slots.count-1 && j == 0) {
                var knot = grain
                knot.translateBy(x:edge+(index == slots.count-1 ? (j == 0 ? 7 : 20) : 3),y:y+h*0.48)
                knot.rotate(by:.degrees(13*sin(edge)))
                for (w,ink) in [(10.0,0x853e16),(7.8,0xffc576),(5.8,0x8b421a),(3.7,0x4a1c08)] {
                    knot.fill(Path(ellipseIn:CGRect(x:-w,y:-w*0.52,width:w*2,height:w*1.04)),with:.color(pine(ink)))
                }
            }
            y += h
            if j < 2 {
                let bed = Path(CGRect(x:0,y:y,width:length,height:seam))
                logs.fill(bed,with:.color(pine(0xe7d5af)))
                var mortar = logs
                mortar.clip(to:bed)
                for k in 0..<Int(length/2)+1 {
                    let x = Double(k)*2
                    let v = sin(x*13.7+Double(j*83))
                    let fleck = CGRect(x:x,y:y+seam*(0.45+v*0.45),width:2.6+v,height:1.3+v*0.5)
                    mortar.fill(Path(ellipseIn:fleck),with:.color(pine(k%3 == 0 ? 0x977b55 : 0xfff1ce).opacity(0.65)))
                    mortar.fill(Path(CGRect(x:x,y:y,width:2,height:1+v*0.7)),with:.color(pine(0x8c663c).opacity(0.63)))
                }
                y += seam
            }
        }
        for (i,r) in c.tiles.enumerated() { plate(&g,r,i,nil) }
        ends(&g,nil)
        for b in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
            let hot = (b == c.addButton && (c.hoveredControl == .add || c.pressedControl == .add)) ||
                (b == c.settingsButton && (c.hoveredControl == .settings || c.pressedControl == .settings)) ||
                (b == c.pinButton && (c.hoveredControl == .pin || c.pressedControl == .pin))
            let p = Path(ellipseIn:b.insetBy(dx:-0.6,dy:-0.6))
            shade(&g,p,[0x421805,0x994714,0xffcc7b])
            shade(&g,Path(ellipseIn:b.insetBy(dx:1,dy:1)),[hot ? 0xffaf32 : 0xffedbd,0xf4c47d])
        }
    }

    // Each cut wanders along the grain, then turns across it at a hewn corner.
    static func cut(_ r: CGRect,_ seed: Int,_ bevel: CGFloat) -> Path {
        var p = Path()
        let corners = [r.origin,CGPoint(x:r.maxX,y:r.minY),CGPoint(x:r.maxX,y:r.maxY),CGPoint(x:r.minX,y:r.maxY)]
        for j in 0..<4 {
            let a = corners[j], b = corners[(j+1)%4]
            let d = hypot(b.x-a.x,b.y-a.y)
            var dist = bevel
            var k = 0
            while true {
                let u = dist/d
                let z = Double(seed*91+j*137+k*73)
                let w = (sin(z*1.71)+cos(z*0.73)*0.55) * (bevel == 6 ? 0.98 : 0.72)
                let q = CGPoint(x:a.x+(b.x-a.x)*u+(b.y-a.y)*w/d,y:a.y+(b.y-a.y)*u-(b.x-a.x)*w/d)
                if j+k == 0 { p.move(to:q) } else { p.addLine(to:q) }
                if dist >= d-bevel { break }
                dist = min(d-bevel,dist+3+13*abs(sin(z*4.17)))
                k += 1
            }
        }
        p.closeSubpath()
        return p
    }

    static func sample(_ t:Double,_ k:Int) -> CGFloat {
        let u = t+Double(k)*0.024
        return max(0.00001,u-floor(u))
    }

    func plate(_ g: inout GraphicsContext,_ r: CGRect,_ i: Int,_ phase: Double?) {
        let outer = Self.cut(r.insetBy(dx:-1.15,dy:-1.15),i,5)
        let face = Self.cut(r.insetBy(dx:side ? 5.25 : -0.4,dy:side ? -0.35 : 4.85),i+3,6)
        if let t = phase {
            var sap = g
            sap.clip(to:outer)
            sap.clip(to:face,options:.inverse)
            let pressed = c.pressedIndex != nil
            sap.fill(outer,with:.color(pine(pressed ? 0x380e01 : 0xe15000).opacity(pressed ? 0.68 : 0.26)))
            // Overlapping radial washes follow the cut through each corner.
            let reach = min(34.0,max(16.0,(r.width+r.height)*0.14))
            for k in -5...5 {
                let u = Self.sample(t,k)
                guard let point = outer.trimmedPath(from:0,to:u).currentPoint else { continue }
                let warmth = 0.5+0.5*cos(Double(k)*Double.pi/6)
                let amber = pine(0xff8300)
                let glow = Gradient(colors:[pine(0xffdc54).opacity(0.84*warmth),
                                            amber.opacity(0.58*warmth),amber.opacity(0)])
                sap.fill(outer,with:.radialGradient(glow,center:point,startRadius:3,endRadius:reach))
            }
            if pressed {
                pegs(&g,r,i,phase)
            }
            return
        } else {
            shade(&g,outer,[0x351506,0x86431c,0x401909,0x271005],across:side)
            g.stroke(outer,with:.color(pine(0x321506)),lineWidth:1)
        }
        var bark = g
        bark.clip(to:outer)
        bark.clip(to:face,style:FillStyle(),options:.inverse)
        for j in 0..<2 {
            let span = side ? r.height : r.width
            var x = 4.0
            while x < span-3 {
                let step = 15 + 7*cos(x*2+Double(i+j))
                let a = (j == 0 ? 0.0 : (side ? r.width : r.height))
                let s = j == 0 ? 1.0 : -1.0
                func pt(_ u:Double,_ v:Double) -> CGPoint {
                    CGPoint(x:r.minX+(side ? a+s*v : u),y:r.minY+(side ? u : a+s*v))
                }
                var shard = Path()
                shard.move(to:pt(x,-0.5)); shard.addLine(to:pt(x+step,0.25))
                let lift = sin(x+Double(i*7+j))
                shard.addLine(to:pt(x+step*0.82,2+lift))
                shard.addLine(to:pt(x+step*0.34,2.6+lift*1.6))
                shard.addLine(to:pt(x+1,1.4))
                shard.closeSubpath()
                bark.fill(shard,with:.color(pine(0xb06530).opacity(0.63)))
                bark.stroke(shard,with:.color(pine(0x361100).opacity(0.43)),lineWidth:0.8)
                if lift > 0.15 {
                    var lip = Path()
                    lip.move(to:pt(x+1,1.4))
                    lip.addLine(to:pt(x+step*0.34,2.6+lift*1.6))
                    lip.addLine(to:pt(x+step*0.68,1.15))
                    bark.fill(lip,with:.color(pine(0xd28a47)))
                }
                x += step + lift*3
            }
        }
        shade(&g,face,[0xffedbf,0xffe4b2,0xffe8bb,0xfbd599],across:side)
        bark.stroke(face,with:.color(pine(0xe49a4f)),lineWidth:1.8)
        pegs(&g,r,i,nil)
    }

    func pegs(_ g: inout GraphicsContext,_ r:CGRect,_ i:Int,_ phase:Double?) {
        for j in 0..<4 {
            let x = j%2 == 0 ? r.minX+2.6 : r.maxX-2.6
            let y = j<2 ? r.minY+2.45 : r.maxY-2.45
            stud(&g,CGPoint(x:x,y:y),side ? 4.55 : 4.15,i*4+j,phase,false)
        }
    }

    // Measure along the bar from the nearer end, regardless of tile order.
    static func room(_ tiles:[CGRect], _ side:Bool, _ far:Bool, _ length:CGFloat) -> CGFloat {
        let margin = tiles.reduce(length/2) { space,r in
            min(space, far ? length - (side ? r.maxY : r.maxX) : (side ? r.minY : r.minX))
        }
        return max(0,margin-3)
    }

    static func section(_ space:CGFloat,_ depth:CGFloat,_ side:Bool,_ far:Bool) -> (radius:CGFloat,scale:CGFloat) {
        let half = max(0,(space-0.5)/2)
        let r = min(half*(side ? 1 : 2.12),depth*(side && far ? 0.118 : 0.158),12)
        return (r,min(1,half/max(r,0.01)))
    }

    func ends(_ g: inout GraphicsContext,_ t:Double?) {
        for far in [false,true] {
            let room = Self.room(c.tiles,side,far,length)
            let buttons = [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }
            let space = side ? room : min(room,Self.room(buttons,false,far,length)+2)
            let (r,scale) = Self.section(space,depth,side,far)
            guard r > 1 else { continue }
            var joint = g
            if side { joint.translateBy(x:depth,y:0); joint.rotate(by:.degrees(90)) }
            if far { joint.translateBy(x:length,y:0); joint.scaleBy(x:-1,y:1) }
            joint.clip(to:Path(CGRect(x:0,y:0,width:room,height:depth)))
            // Oblique end grain keeps the full course height in narrow margins.
            joint.scaleBy(x:scale,y:1)
            let x = r+0.25/scale
            let offset = max(depth*(side && far ? 0.125 : 0.15),r+0.7)
            if t == nil {
                let beam = Path(roundedRect:CGRect(x:x-r*0.91,y:offset,width:r*1.82,height:depth-2*offset),cornerRadius:r*0.35)
                shade(&joint,beam,[0x4b210d,0xbc7435,0xe4ac65,0xa55222,0x53220b],across:true)
                for y in [offset,depth-offset] {
                    var saddle = joint
                    saddle.translateBy(x:x,y:y)
                    if y > depth/2 { saddle.scaleBy(x:1,y:-1) }
                    var cut = Path()
                    cut.move(to:CGPoint(x:-r*0.91,y:0))
                    cut.addLine(to:CGPoint(x:-r*0.91,y:r*1.45))
                    cut.addQuadCurve(to:CGPoint(x:r*0.91,y:r*1.45),control:CGPoint(x:0,y:r*0.83))
                    cut.addLine(to:CGPoint(x:r*0.91,y:0))
                    cut.closeSubpath()
                    shade(&saddle,cut,[0x290f05,0x401705,0x58230b,0xe4954b])
                }
            }
            for (j,y) in [offset,depth-offset].enumerated() {
                stud(&joint,CGPoint(x:x,y:y),r,j+(far ? 9 : 7),t,true)
            }
        }
    }
    func stud(_ g: inout GraphicsContext,_ p:CGPoint,_ r:CGFloat,_ seed:Int,_ t:Double?,_ end:Bool) {
        var wood = g
        wood.translateBy(x:p.x,y:p.y)
        func disc(_ scale:Double) -> Path {
            let d = r*scale
            return Path(ellipseIn:CGRect(x:-d,y:-d,width:2*d,height:2*d))
        }
        let down = c.pressedIndex != nil && t != nil
        if end, let t {
            let intensity = (0..<3).map { Self.pulse(t,$0) }.max() ?? 0
            let amber = pine(0xff7600).opacity(0.54+0.46*intensity)
            wood.fill(disc(1.85),with:.radialGradient(Gradient(colors:[amber,amber,amber.opacity(0)]),
                center:.zero,startRadius:r*0.35,endRadius:r*1.85))
        }
        if down { wood.scaleBy(x:0.83,y:0.83) }
        shade(&wood,disc(1),[0x371608,0x582110,0x321206,0xb87036])
        wood.translateBy(x:0,y:down ? 0.35 : -0.45)
        if end {
            shade(&wood,disc(0.84),t == nil ? [0xe1a968,0xb67a41,0x905128] : [0xbc7137,0x90461d,0x67270c])
        } else {
            shade(&wood,disc(0.79),t == nil ? [0xffdd94,0xe6a054,0xc37331] : [0xffdb39,0xff8500,0xe44e00])
        }
        wood.rotate(by:.radians(Double(seed)*2.37))
        wood.translateBy(x:r*0.045,y:r*0.035)
        for k in 0..<(end ? 3 : 1) {
            let f = end ? 0.64-Double(k)*0.235 : 0.39
            let glow = t.map { Self.pulse($0,2-k) } ?? 0
            var path = Path()
            for m in 0...24 {
                let u = Double(m)*Double.pi/12
                let d = r*f*(1 + 0.058*sin(u*3) + 0.045*cos(u*5))
                let q = CGPoint(x:d*cos(u),y:d*sin(u)*0.92)
                if m == 0 { path.move(to:q) } else { path.addLine(to:q) }
            }
            path.closeSubpath()
            wood.stroke(path,with:.color(pine(end ? 0x461905 : 0x723009)),lineWidth:end ? 1.15 : 1)
            if glow > 0.001 {
                wood.stroke(path,with:.color(pine(0xff6500).opacity(glow)),lineWidth:min(4.8,r*0.57))
                wood.stroke(path,with:.color(pine(0xffcc31).opacity(glow)),lineWidth:min(2.3,r*0.32))
            }
        }
        var check = Path()
        check.move(to:CGPoint(x:-r*0.8,y:0)); check.addLine(to:CGPoint(x:-r*0.18,y:r*0.13))
        check.addLine(to:CGPoint(x:-r*0.74,y:r*0.19))
        wood.fill(check,with:.color(pine(0x652906)))
    }
    func light(_ g: inout GraphicsContext,_ i:Int,_ t:Double) {
        plate(&g,c.tiles[i],i,t)
        for b in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
            g.clip(to:Path(ellipseIn:b.insetBy(dx:-0.6,dy:-0.6)),options:.inverse)
        }
        ends(&g,t)
    }
}
