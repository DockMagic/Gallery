import DockMagicKit
import SwiftUI

let cobalt = Color(red: 0.015, green: 0.18, blue: 0.65)
let azure = Color(red: 0.13, green: 0.48, blue: 0.83)
let navy = Color(red: 0.025, green: 0.09, blue: 0.24)

struct AzulejoBlueSkin: DockSkin {
    let id = "azulejo-blue"
    let name = "Azulejo Blue"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: azure.opacity(0.09), selected: azure.opacity(0.08),
                   text: navy, secondaryText: Color(red: 0.09, green: 0.2, blue: 0.37), separator: cobalt)
    }
    func background(_ c: SkinContext) -> some View { Wall(c: c) }
}

enum Kiln {
    static func count(_ length: CGFloat, _ depth: CGFloat) -> Int {
        max(1, Int((length / max(1, depth)).rounded()))
    }
    static func impressions(_ length: CGFloat, _ depth: CGFloat, side: Bool) -> Int {
        side && length < depth * 2.5 ? 1 : count(length,depth)
    }
    static func flip(_ t: Double) -> Double { abs(cos(.pi * t)) }
    static func sun(_ t: Double) -> Double? {
        let phase = t.truncatingRemainder(dividingBy: 8)
        return phase < 3.6 ? phase / 3.6 : nil
    }

    // Paint one quadrant at a time in a 100-unit square.
    static func flower(_ context: GraphicsContext, _ box: CGRect, _ seed: Int, _ reverse: Bool) {
        var g = context
        let unit = min(box.width, box.height) / 100
        g.translateBy(x: box.midX, y: box.midY)
        g.scaleBy(x: unit, y: unit)
        g.rotate(by: .degrees(Double(seed % 5 - 2) * 0.83))
        func disk(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
            g.fill(Path(ellipseIn: CGRect(x:x-r,y:y-r,width:2*r,height:2*r)), with:.color(color))
        }
        // Short, broad strokes keep small end tiles legible.
        if unit < 0.19 {
            for _ in 0..<4 {
                g.fill(Path(ellipseIn:CGRect(x:-15,y:-47,width:30,height:38)),with:.color(cobalt))
                g.rotate(by:.degrees(90))
            }
            disk(0,0,11,azure)
            return
        }
        let style = (seed + (reverse ? 1 : 0)) % 3
        if style == 2 { g.rotate(by:.degrees(45)) }
        for i in 0..<4 {
            let tip = CGFloat(-42 + (seed + i * 3) % 5)
            var leaf = Path()
            leaf.move(to: CGPoint(x:0,y:-5))
            leaf.addCurve(to: CGPoint(x:0,y:tip), control1: CGPoint(x:-19,y:-18), control2: CGPoint(x:-12,y:-32))
            leaf.addCurve(to: CGPoint(x:0,y:-5), control1: CGPoint(x:13,y:-31), control2: CGPoint(x:18,y:-20))
            g.fill(leaf, with: .linearGradient(Gradient(colors:[cobalt,azure]),startPoint:.init(x:0,y:tip),endPoint:.zero))
            disk(0,-26,4.5,.white)
            if style == 1 {
                var petal = Path()
                petal.move(to:.init(x:6,y:-6))
                petal.addQuadCurve(to:.init(x:39,y:-39),control:.init(x:34,y:-9))
                petal.addQuadCurve(to:.init(x:6,y:-6),control:.init(x:9,y:-34))
                g.fill(petal,with:.color(cobalt))
                disk(26,-26,5,.white)
            } else if style == 2 {
                disk(20,-20,9,cobalt)
                disk(20,-20,4,.white)
            } else {
                var curl = Path()
                curl.move(to: .init(x:8,y:-9))
                curl.addCurve(to:.init(x:35,y:-35),control1:.init(x:24,y:-10),control2:.init(x:42,y:-15))
                curl.addCurve(to:.init(x:21,y:-25),control1:.init(x:22,y:-50),control2:.init(x:10,y:-31))
                g.stroke(curl,with:.color(cobalt),style:StrokeStyle(lineWidth:7,lineCap:.round))
                disk(23,-26,5,azure)
            }
            g.rotate(by:.degrees(90))
        }
        disk(0,0,13,.white)
        disk(0,0,10,cobalt)
        disk(0,0,5,azure)
    }
    static func band(_ depth: CGFloat) -> CGFloat {
        min(11,depth * 0.135)
    }

    // A row of paired, tapered brush strokes with a lozenge between pairs.
    static func vine(_ context: GraphicsContext, _ rect: CGRect, vertical: Bool, border: Bool) {
        let width = vertical ? rect.width : rect.height
        let length = vertical ? rect.height : rect.width
        guard width >= 3, length >= width else { return }
        var g = context
        g.translateBy(x:rect.midX,y:rect.midY)
        if vertical { g.rotate(by:.degrees(90)) }
        let n = max(1,Int((length/(width*3.3)).rounded()))
        let step = length / CGFloat(n)
        if border {
            let bounds = CGRect(x:-length/2,y:-width/2,width:length,height:width)
            g.fill(Path(bounds),with:.linearGradient(Gradient(colors:[cobalt,Color(red:0.01,green:0.1,blue:0.48),cobalt]),startPoint:.init(x:0,y:-width/2),endPoint:.init(x:0,y:width/2)))
        }
        for i in 0..<n {
            var pen = g
            pen.translateBy(x:(CGFloat(i)+0.5)*step-length/2,y:0)
            pen.scaleBy(x:step/32,y:width/10)
            let bend = CGFloat(i%3)-1
            for _ in 0..<2 {
                var leaf = Path()
                leaf.move(to:.init(x:3,y:0))
                leaf.addCurve(to:.init(x:15,y:-3),control1:.init(x:6,y:-5+bend),control2:.init(x:10,y:-4))
                leaf.addQuadCurve(to:.init(x:3,y:0),control:.init(x:9,y:3))
                pen.fill(leaf,with:.color(border ? .white : cobalt))
                pen.rotate(by:.degrees(180))
            }
            var jewel = Path()
            jewel.addLines([.init(x:-3,y:0),.init(x:0,y:-4),.init(x:3,y:0),.init(x:0,y:4)])
            pen.fill(jewel,with:.color(border ? Color(red:0.44,green:0.81,blue:1) : azure))
        }
    }
}

struct Porcelain: View, Animatable {
    let side: Bool
    let index: Int
    var turn: Double
    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }
    var body: some View {
        Canvas { g, s in
            let length = side ? s.height : s.width
            let depth = side ? s.width : s.height
            let n = Kiln.impressions(length,depth,side:side)
            let pitch = length / CGFloat(n)
            let back = turn >= 0.5
            let frame = CGRect(origin:.zero,size:s)
            let rim = Path(roundedRect:frame.insetBy(dx:1,dy:1),cornerRadius:4)
            var tile = g
            tile.translateBy(x:s.width/2,y:0)
            tile.scaleBy(x:max(0.015,Kiln.flip(turn)),y:1)
            tile.translateBy(x:-s.width/2,y:0)
            let glaze = back ? Color(red:0.68,green:0.86,blue:1) : Color(red:0.95,green:0.98,blue:1)
            tile.fill(rim,with:.linearGradient(Gradient(colors:[.white,glaze,.white]),startPoint:.zero,endPoint:.init(x:s.width,y:s.height)))
            // Multiple impressions may share one face. Grout only follows widget boundaries.
            for j in 0..<n {
                let x = CGFloat(j)*pitch
                let box = side ? CGRect(x:0,y:x,width:depth,height:pitch) : CGRect(x:x,y:0,width:pitch,height:depth)
                var ink = tile
                ink.opacity = back ? 0.24 : 0.115
                let seed = index*7+j
                Kiln.flower(ink,box.insetBy(dx:1,dy:1),seed,back)
            }
            tile.stroke(rim,with:.color(cobalt.opacity(back ? 1 : 0.52)),lineWidth:back ? 2 : 1)
            if back {
                tile.stroke(Path(roundedRect:frame.insetBy(dx:3,dy:3),cornerRadius:2),with:.color(azure),lineWidth:1)
            }
        }
    }
}

struct Wall: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var body: some View {
        let length = side ? c.size.height : c.size.width
        let depth = side ? c.size.width : c.size.height
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(.white))
                let band = Kiln.band(depth)
                func rect(_ u:CGFloat,_ v:CGFloat,_ l:CGFloat,_ d:CGFloat) -> CGRect {
                    side ? CGRect(x:v,y:u,width:d,height:l) : CGRect(x:u,y:v,width:l,height:d)
                }
                let buttons = [c.pinButton,c.addButton,c.settingsButton].compactMap { $0 }
                let hardware = buttons + [c.separator].compactMap { $0 }
                let inner = depth-2*band
                var cursor: CGFloat = 0
                let frames = (c.tiles + hardware).sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
                for r in frames + [rect(length,0,0,0)] {
                    let stop = side ? r.minY : r.minX
                    let gap = stop-cursor
                    if gap >= 14 {
                        let count = Kiln.count(gap,inner)
                        let step = gap/CGFloat(count)
                        for i in 0..<count {
                            Kiln.flower(g,rect(cursor+CGFloat(i)*step,band,step,inner),i+1,false)
                        }
                    } else if gap >= 4 {
                        Kiln.vine(g,rect(cursor+0.4,band,gap-0.8,inner),vertical:!side,border:false)
                    }
                    cursor = max(cursor,side ? r.maxY : r.maxX)
                }
                // Paint the exposed shoulders of the button group.
                for r in buttons {
                    let lo = side ? r.minX : r.minY
                    let hi = side ? r.maxX : r.maxY
                    let u = side ? r.minY : r.minX
                    let l = side ? r.height : r.width
                    for (v,d) in [(band,lo-band),(hi,depth-band-hi)] where d >= 5 {
                        let region = rect(u,v,l,d)
                        if d >= 12 {
                            Kiln.flower(g,region,1,false)
                        } else {
                            Kiln.vine(g,region,vertical:side,border:false)
                        }
                    }
                }
                for edge in [CGFloat(0),depth-band] {
                    Kiln.vine(g,rect(0,edge,length,band),vertical:side,border:true)
                }
                if let r = c.separator {
                    g.fill(Path(r.insetBy(dx:-0.5,dy:-0.5)),with:.color(.white))
                }
                for (button,active) in [(c.addButton,c.hoveredControl == .add),(c.settingsButton,c.hoveredControl == .settings),(c.pinButton,c.hoveredControl == .pin)] {
                    if let r = button {
                        let disc = Path(ellipseIn:r.insetBy(dx:1,dy:1))
                        g.fill(disc,with:.color(.white.opacity(active ? 1 : 0.93)))
                        g.stroke(disc,with:.color(cobalt.opacity(active ? 1 : 0.38)),lineWidth:active ? 2 : 1)
                    }
                }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let band = Kiln.band(depth)
                let area = CGRect(origin:.zero,size:c.size).insetBy(dx:side ? band : 0,dy:side ? 0 : band)
                let r = c.tiles[i].intersection(area)
                let active = c.hoveredIndex == i || c.pressedIndex == i
                Porcelain(side:side,index:i,turn:active ? 1 : 0)
                    .frame(width:r.width,height:r.height)
                    .animation(reduce ? nil : .easeInOut(duration:0.46),value:active)
                    .offset(x:r.minX,y:r.minY)
            }
            if !reduce {
                DMAnimation(c,fps:10) { t in
                    Canvas { g,s in
                        guard let progress = Kiln.sun(t) else { return }
                        let w = min(130,length*0.3)
                        let x = (length+2*w)*progress-w
                        let center = side ? CGPoint(x:depth/2,y:x) : CGPoint(x:x,y:depth/2)
                        let dx = side ? -w*0.24 : w
                        let dy = side ? w : w*0.24
                        g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[.clear,.white.opacity(0.16),.white.opacity(0.38),.white.opacity(0.12),.clear]),startPoint:.init(x:center.x-dx,y:center.y-dy),endPoint:.init(x:center.x+dx,y:center.y+dy)))
                    }
                }
            }
        }.frame(width:c.size.width,height:c.size.height).clipped()
    }
}
