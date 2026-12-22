import DockMagicKit
import SwiftUI

private func ink(_ h: Int) -> Color {
    Color(red: Double(h >> 16)/255, green: Double(h >> 8 & 255)/255, blue: Double(h & 255)/255)
}
private let cream = ink(0xffedc7), honey = ink(0xf2b654), brick = ink(0xcf4931)

struct RosemalingChestSkin: DockSkin {
    let id = "rosemaling-chest"
    let name = "Rosemaling Chest"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .lagoon, hover: .clear, pressed: .clear, selected: honey.opacity(0.1),
                   text: cream, secondaryText: ink(0xe7dbbf), separator: honey)
    }
    func background(_ c: SkinContext) -> some View { Chest(c: c) }
}

private func dot(_ g: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
    g.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.color(color))
}

// A split red corolla, a pale turned petal and two gold sepals.
private func bloom(_ ctx: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ size: CGFloat, _ flip: Bool = false) {
    var g = ctx
    g.translateBy(x:x,y:y)
    g.scaleBy(x:size/20,y:(flip ? -size : size)/20)
    var p = Path()
    p.move(to: .init(x:0,y:8))
    p.addCurve(to:.init(x:-10,y:-6), control1:.init(x:-10,y:6),control2:.init(x:-8,y:0))
    p.addQuadCurve(to:.init(x:-4,y:-4),control:.init(x:-6,y:-7))
    p.addQuadCurve(to:.init(x:4,y:-4),control:.init(x:0,y:-16))
    p.addQuadCurve(to:.init(x:10,y:-6),control:.init(x:6,y:-7))
    p.addCurve(to:.init(x:0,y:8),control1:.init(x:8,y:0),control2:.init(x:10,y:6))
    g.fill(p,with:.color(brick))
    g.stroke(p,with:.color(ink(0xff9870)),lineWidth:1)
    dot(&g,0,-3,2.4,honey)
    for sign: CGFloat in [-1,1] {
        var a = g
        a.scaleBy(x:sign,y:1)
        var l = Path()
        l.move(to:.init(x:0,y:5))
        l.addQuadCurve(to:.init(x:6,y:-3),control:.init(x:1,y:-2))
        l.addQuadCurve(to:.init(x:0,y:5),control:.init(x:6,y:3))
        a.fill(l,with:.color(cream))
        var s = Path()
        s.move(to:.init(x:0,y:10))
        s.addQuadCurve(to:.init(x:10,y:3),control:.init(x:9,y:10))
        s.addQuadCurve(to:.init(x:0,y:10),control:.init(x:5,y:4))
        a.fill(s,with:.color(honey))
    }
}

// A pair of tapering leaf strokes following a C scroll.
private func scroll(_ ctx: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ sx: CGFloat, _ sy: CGFloat) {
    var g = ctx
    g.translateBy(x:x,y:y)
    g.scaleBy(x:sx,y:sy)
    var p = Path()
    p.move(to:.zero)
    p.addCurve(to:.init(x:22,y:4),control1:.init(x:7,y:10),control2:.init(x:12,y:0))
    p.addCurve(to:.init(x:15,y:8),control1:.init(x:34,y:10),control2:.init(x:15,y:18))
    p.addQuadCurve(to:.init(x:21,y:9),control:.init(x:18,y:4))
    g.stroke(p,with:.color(honey),style:StrokeStyle(lineWidth:2.9,lineCap:.round))
    var leaf = Path()
    leaf.move(to:.init(x:4,y:5))
    leaf.addQuadCurve(to:.init(x:15,y:14),control:.init(x:5,y:15))
    leaf.addQuadCurve(to:.init(x:4,y:5),control:.init(x:10,y:6))
    g.fill(leaf,with:.color(cream))
    var petal = Path()
    petal.move(to:.init(x:9,y:4))
    petal.addQuadCurve(to:.init(x:21,y:1),control:.init(x:14,y:-3))
    petal.addQuadCurve(to:.init(x:9,y:4),control:.init(x:17,y:4))
    g.fill(petal,with:.color(ink(0xf06847)))
}

// Fit each spray to the open strip and the rounded shoulders of adjacent plates.
enum Painting {
    static func diameter(_ gap: CGFloat, _ span: CGFloat) -> CGFloat {
        min(22, gap + 11, span * 0.35)
    }

    static func wear(_ g: GraphicsContext, length: CGFloat, breadth: CGFloat) {
        var x: CGFloat = 37
        var i = 0
        while x < length - 32 {
            let seed = CGFloat(i)*7.91
            var patch = g
            patch.translateBy(x:x,y:i%3 == 1 ? 0 : breadth)
            patch.scaleBy(x:0.8+0.38*cos(seed),y:(i%3 == 1 ? 1 : -1)*(1.28+0.34*sin(seed)))
            var shape = Path()
            shape.move(to:.init(x:-21,y:-1))
            for j in -20...20 {
                let u = CGFloat(j)
                let height = (1-u*u/410)*(4+sin(u*0.48+seed)+0.62*cos(u*2+seed))
                shape.addLine(to:.init(x:u,y:height))
            }
            shape.addLine(to:.init(x:21,y:-1))
            shape.closeSubpath()
            patch.clip(to:shape)
            patch.fill(shape,with:.color(ink(0xbd9064)))
            for k in 0...3 {
                var line = Path()
                let y = CGFloat(k)*1.3
                line.move(to:.init(x:-20,y:y))
                line.addQuadCurve(to:.init(x:20,y:y-1),control:.init(x:3,y:y+2))
                patch.stroke(line,with:.color(k%2 == 0 ? ink(0x835638) : ink(0xe1bc88)),lineWidth:0.65)
            }
            i += 1
            x += 128 + 62*sin(seed+2)
        }
    }
}

// Long tapered bindings with a forged shoulder and two rivets.
private func strap(_ ctx: GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ dx: CGFloat, _ dy: CGFloat) {
    var g = ctx
    g.translateBy(x:x,y:y)
    g.scaleBy(x:dx,y:dy)
    var p = Path()
    p.move(to:.zero)
    p.addLine(to:.init(x:34,y:0))
    p.addQuadCurve(to:.init(x:23,y:7),control:.init(x:30,y:8))
    p.addLine(to:.init(x:14,y:7))
    p.addQuadCurve(to:.init(x:8,y:13),control:.init(x:9,y:7))
    p.addLine(to:.init(x:0,y:19))
    p.closeSubpath()
    g.fill(p,with:.color(ink(0x090f12)))
    g.stroke(p,with:.color(ink(0x8e968a)),lineWidth:0.85)
    for u: CGFloat in [8,24] {
        let v: CGFloat = u == 8 ? 6 : 3.4
        dot(&g,u,v,2.1,ink(0x585b54))
        dot(&g,u-0.35,v-0.45,1.35,ink(0xd2c7a9))
    }
}

private struct Chest: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var active: CGRect? {
        if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { return c.tiles[i] }
        switch c.pressedControl ?? c.hoveredControl {
        case .add: return c.addButton
        case .settings: return c.settingsButton
        case .pin: return c.pinButton
        default: return nil
        }
    }
    var body: some View {
        ZStack {
            Canvas { g,size in
                let w = size.width, h = size.height
                let bounds = CGRect(origin:.zero,size:size)
                let lid = UnevenRoundedRectangle(topLeadingRadius: side ? 20 : 29, bottomLeadingRadius: 5,
                    bottomTrailingRadius: 5, topTrailingRadius: side ? 20 : 29).path(in:bounds)
                g.clip(to:lid)
                g.fill(lid,with:.linearGradient(Gradient(colors:[ink(0x639e92),ink(0x397a77),ink(0x225554),ink(0x346965),ink(0x163c40)]),startPoint:.zero,endPoint:.init(x:0,y:h)))
                let length = side ? h : w
                let breadth = side ? w : h
                var wood = g
                if side { wood.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                for i in 0..<Int(breadth/2) {
                    let y = CGFloat(i)*2+1
                    var grain = Path()
                    grain.move(to:.init(x:0,y:y))
                    grain.addCurve(to:.init(x:length,y:y),control1:.init(x:length*0.35,y:y+sin(y)*5),control2:.init(x:length*0.7,y:y-3))
                    wood.stroke(grain,with:.color((i%3 == 0 ? Color.black : cream).opacity(0.12)),lineWidth:0.7)
                }
                Painting.wear(wood,length:length,breadth:breadth)
                g.stroke(lid,with:.color(honey.opacity(0.8)),lineWidth:2)
                var arch = Path()
                arch.move(to:.init(x:1,y:min(24,h*0.43)))
                arch.addQuadCurve(to:.init(x:min(w*0.5,48),y:4),control:.init(x:9,y:4))
                arch.addLine(to:.init(x:max(w*0.5,w-48),y:4))
                arch.addQuadCurve(to:.init(x:w-1,y:min(24,h*0.43)),control:.init(x:w-9,y:4))
                g.stroke(arch,with:.color(ink(0x153839)),lineWidth:3)
                g.stroke(arch,with:.color(cream.opacity(0.8)),lineWidth:1.2)

                let tiles = c.tiles.sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
                for r in tiles {
                    var frame = r.insetBy(dx:side ? 6 : 2,dy:side ? 2 : 6)
                    if !side && r == tiles.first {
                        frame.origin.x += 2
                        frame.size.width -= 2
                    }
                    let plate = Path(roundedRect:frame,cornerRadius:min(15,min(frame.width,frame.height)*0.29))
                    g.fill(plate,with:.color(ink(0x061e23).opacity(0.79)))
                    g.stroke(plate,with:.color(cream.opacity(0.22)),lineWidth:0.85)
                }
                for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    g.fill(Path(roundedRect:r,cornerRadius:6),with:.color(ink(0x061e23).opacity(0.85)))
                }
                for (a,b) in zip(tiles,tiles.dropFirst()) {
                    let start = side ? a.maxY : a.maxX
                    let end = side ? b.minY : b.minX
                    let mid = (start+end)/2
                    let d = Painting.diameter(end-start,breadth)
                    guard d >= 10 else { continue }
                    for far in [false,true] {
                        var border = wood
                        border.translateBy(x:mid,y:far ? breadth : 0)
                        border.scaleBy(x:1,y:far ? -1 : 1)
                        for sign: CGFloat in [-1,1] {
                            let room = side ? (sign < 0 ? a.height : b.height) : (sign < 0 ? a.width : b.width)
                            scroll(border,sign*3,1,sign*min(1.35,room/54),0.65)
                        }
                        let v = far ? breadth-d/2-1 : d/2+1
                        bloom(g,side ? v : mid,side ? mid : v,d,!side && !far)
                    }
                    var stem = Path()
                    stem.move(to:.init(x:mid,y:d))
                    stem.addCurve(to:.init(x:mid,y:breadth-d),control1:.init(x:mid-10,y:breadth*0.48),control2:.init(x:mid+10,y:breadth*0.52))
                    wood.stroke(stem,with:.color(honey),lineWidth:2.3)
                }
                let first = tiles.first.map { side ? $0.minY : $0.minX } ?? length
                let pair = [c.addButton,c.settingsButton].compactMap{$0}.reduce(CGRect.null){$0.union($1)}
                for sign: CGFloat in [-1,1] {
                    let y: CGFloat = sign == 1 ? 0 : h
                    if side {
                        if sign > 0 {
                            var binding = g
                            binding.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
                            let run = min(1.55,h/100)
                            strap(binding,0,0,run,1.15)
                            strap(binding,0,w,run,-1.15)
                        } else {
                            strap(g,0,y,min(0.8,w/65),sign)
                            strap(g,w,y,-min(0.8,w/65),sign)
                        }
                    } else {
                        strap(g,0,y,min(1.55,w/90),sign*min(1.55,h/42))
                        strap(g,w,y,-min(0.76,(w-pair.maxX)/20),sign*min(1.55,h/42))
                    }
                }
                if side {
                    let pin = c.pinButton ?? CGRect(x:w/2,y:0,width:0,height:0)
                    for x in [(pin.minX+8)/2,(pin.maxX+w-8)/2] {
                        let d = min(24,pin.minX-9,first-3)
                        if d >= 10 { bloom(g,x,first-d/2-1,d) }
                    }
                    if !pair.isNull {
                        let free = pair.minY - (c.separator?.maxY ?? pair.minY)
                        if free >= 7 {
                            for sign: CGFloat in [-1,1] { scroll(g,w/2,pair.minY-1,sign*min(1.2,w/60),-min(1,(free-1)/15)) }
                        }
                        let flank = min(20,pair.minX,w-pair.maxX)-1
                        if flank >= 10 {
                            bloom(g,pair.minX-flank/2-0.5,pair.midY,flank)
                            bloom(g,pair.maxX+flank/2+0.5,pair.midY,flank)
                        }
                        let d = min(20,h-pair.maxY-1,w/4)
                        if d >= 9 { bloom(g,w/2,h-d/2-1,d) }
                    }
                } else {
                    let d = min(22,first+3,h*0.32)
                    if d >= 9 {
                        var end = g
                        end.translateBy(x:d/2+0.5,y:h/2)
                        end.scaleBy(x:1,y:1.24)
                        bloom(end,0,0,d)
                    }
                    if !pair.isNull {
                        let left = c.separator?.maxX ?? (tiles.last?.maxX ?? 0)
                        let space = pair.minX-left
                        let x = left+space/2
                        let flower = min(23,space-2,h*0.36)
                        if flower >= 10 {
                            bloom(g,x,h*0.25,flower)
                            var vine = g
                            vine.translateBy(x:x+flower*0.42,y:h*0.38)
                            vine.rotate(by:.degrees(90))
                            scroll(vine,0,0,min(1.3,h/48),flower/16)
                        }
                        let tip = min(19,w-pair.maxX-1,h*0.31)
                        if tip >= 10 { bloom(g,pair.maxX+tip/2,h/2,tip) }
                    }
                }
            }
            if let r = active {
                Brush(rect:c.tiles.contains(r) ? r.insetBy(dx:side ? 4 : 1,dy:side ? 1 : 4) : r, pressed:c.pressedIndex != nil || c.pressedControl != nil).id(r.debugDescription)
            }
        }
    }
}

struct Brush: View {
    let rect: CGRect
    let pressed: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    static let duration = 0.55
    @State private var traced = false
    static func stroke(_ rect: CGRect) -> Path {
        let r = rect.insetBy(dx:-0.5,dy:-0.5)
        let k = min(11,min(r.width,r.height)*0.25)
        let x = r.minX, y = r.minY, a = r.maxX, b = r.maxY
        var p = Path()
        p.move(to:.init(x:x+k*0.56,y:y+k*0.48))
        p.addCurve(to:.init(x:x+k,y:y),control1:.init(x:x+k*1.15,y:y+k*1.08),control2:.init(x:x+k*1.84,y:y))
        p.addQuadCurve(to:.init(x:x,y:y+k),control:.init(x:x,y:y))
        p.addLine(to:.init(x:x,y:b-k))
        p.addQuadCurve(to:.init(x:x+k,y:b),control:.init(x:x,y:b))
        p.addQuadCurve(to:.init(x:a-k,y:b),control:.init(x:r.midX,y:b-1.6))
        p.addCurve(to:.init(x:a-k*0.55,y:b-k*0.48),control1:.init(x:a-k*1.95,y:b),control2:.init(x:a-k*1.05,y:b-k*1.12))
        p.move(to:.init(x:a-k*1.35,y:b))
        p.addQuadCurve(to:.init(x:a,y:b-k),control:.init(x:a,y:b))
        p.addLine(to:.init(x:a,y:y+k))
        p.addQuadCurve(to:.init(x:a-k,y:y),control:.init(x:a,y:y))
        p.addCurve(to:.init(x:x+k,y:y),control1:.init(x:a-k*1.5,y:y-3),control2:.init(x:x+2*k,y:y+4))
        return p
    }
    var body: some View {
        let p = Self.stroke(rect)
        ZStack {
            let k = min(11,(min(rect.width,rect.height)+1)*0.25)
            let x = rect.minX, y = rect.minY
            Path { tip in
                tip.move(to:.init(x:x+k,y:y))
                tip.addQuadCurve(to:.init(x:rect.midX,y:y+0.5),control:.init(x:x+2*k,y:y+6))
                tip.addQuadCurve(to:.init(x:x+k,y:y),control:.init(x:x+2*k,y:y-4))
            }.fill(brick)
            p.stroke(brick,style:StrokeStyle(lineWidth:4.4,lineCap:.round))
            p.stroke(pressed ? cream : honey,style:StrokeStyle(lineWidth:2.7,lineCap:.round))
            p.trim(from:0,to:traced ? 1 : 0).stroke(cream,style:StrokeStyle(lineWidth:1.5,lineCap:.round))
        }
        .onAppear {
            withAnimation(reduce ? nil : .easeInOut(duration:Self.duration)) { traced = true }
        }
    }
}
