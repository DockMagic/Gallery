import DockMagicKit
import SwiftUI

private func dye(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct CrocEmbossSkin: DockSkin {
    let id = "croc-emboss"
    let name = "Croc Emboss"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .evergreen, hover: .clear, pressed: .clear, selected: dye(0xc9ffd7).opacity(0.07),
                   text: dye(0xfff8df), secondaryText: dye(0xebe4ca), separator: dye(0xd6ba78))
    }
    func background(_ c: SkinContext) -> some View { Leather(c: c) }
}

enum Buff {
    static func width(_ length: CGFloat, _ cross: CGFloat) -> CGFloat {
        max(0.61*cross,0.265*length)
    }
    static func position(_ seconds: Double) -> Double {
        0.5 - 0.5 * cos(.pi * min(2,max(0,seconds)))
    }
    static func glow(_ seconds: Double) -> Double {
        min(1,max(0,(3.2-seconds)/1.2))
    }
}

enum PanelGeometry {
    static func plate(_ tile: CGRect, side: Bool) -> CGRect {
        let short = min(tile.width,tile.height)
        let square = max(tile.width,tile.height) < 1.12*short
        let trim = min(short*0.14, square ? 6.4 : (side ? 8.6 : 8.9))
        let end = side ? min(short*0.08,5) : (square ? 0.6 : -1.6)
        return tile.insetBy(dx:side ? trim : end,dy:side ? end : trim)
    }
    static func outline(_ r: CGRect, _ inset: CGFloat, side: Bool) -> Path {
        // Shoulder and heel follow the same shallow bends on every level of the emboss.
        // Compress the ridge toward the edge while retaining the outer crease.
        let dx: CGFloat = inset <= 0 ? 0.77 : (side ? 0.56 : 0.39)
        let dy: CGFloat = inset <= 0 ? 0.8 : (side ? 0.5 : 0.8)
        let box = r.insetBy(dx:inset*dx,dy:inset*dy)
        let w = box.width, h = box.height
        let t = max(2,min(15,min(r.width,r.height)*0.26)-inset)
        let phase = sin(r.midX*0.27 + r.midY*0.19)
        let a = 0.9+phase*0.75, b = 0.9-phase*0.75
        func pt(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            CGPoint(x:box.minX+x,y:box.minY+y)
        }
        var p = Path()
        p.move(to:pt(t,a))
        p.addCurve(to:pt(w-t,b),control1:pt(w*0.31,-1.8),control2:pt(w*0.65,2.7))
        p.addQuadCurve(to:pt(w-0.6,t),control:pt(w,b-0.7))
        p.addCurve(to:pt(w-a,h-t),control1:pt(w-2,h*0.4),control2:pt(w+1,h*0.65))
        p.addQuadCurve(to:pt(w-t,h-1),control:pt(w-a,h))
        p.addCurve(to:pt(t,h-b),control1:pt(w*0.62,h+1.6),control2:pt(w*0.36,h-2.5))
        p.addQuadCurve(to:pt(1,h-t),control:pt(0,h-b))
        p.addCurve(to:pt(b,t),control1:pt(-1,h*0.6),control2:pt(2,h*0.47))
        p.addQuadCurve(to:pt(t,a),control:pt(b,0))
        p.closeSubpath()
        return p
    }

}

private struct Leather: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var start: Date?
    var side: Bool { c.edge != .bottom }

    var body: some View {
        ZStack {
            Canvas { g, size in
                hide(&g, size)
            }
            Canvas { g, size in
                for control in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                    let d = min(side ? size.width : size.height, 78) * 0.35
                    let w = side ? d*0.96 : d*1.46
                    let h = side ? d*1.03 : d
                    let seat = CGRect(x:control.midX-w/2,y:control.midY-h/2,width:w,height:h)
                    g.stroke(outline(seat,0),with:.color(dye(0x001007)),lineWidth:3)
                    g.fill(outline(seat,0),with:.linearGradient(Gradient(colors:[0x51855e,0x215439,0x0c3824,0x052014].map(dye)),startPoint:seat.origin,endPoint:CGPoint(x:seat.minX+2,y:seat.maxY)))
                    g.stroke(outline(seat,1),with:.color(dye(0x86b689).opacity(0.38)),lineWidth:1)
                }
                for (i,tile) in c.tiles.enumerated() {
                    panel(&g, PanelGeometry.plate(tile, side: side), c.pressedIndex == i, c.hoveredIndex == i)
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i), c.pressedIndex == nil {
                let r = PanelGeometry.plate(c.tiles[i], side: side)
                if c.isPreview || reduce {
                    polish(r, c.isPreview ? 0.5 : 2.2)
                } else if let start {
                    DMAnimation(c, fps: 18) { _ in
                        polish(r, Date().timeIntervalSince(start))
                    }
                }
            }
        }
        .task(id: c.hoveredIndex) {
            start = nil
            guard c.hoveredIndex != nil, !reduce, !c.isPreview else { return }
            start = Date()
            do { try await Task.sleep(for: .seconds(3.25)) } catch { return }
            start = nil
        }
    }

    func polish(_ r: CGRect, _ time: Double) -> some View {
        Canvas { g, _ in
            let rim = outline(r, 1.7)
            g.clip(to: rim)
            let length = side ? r.height : r.width
            let cross = side ? r.width : r.height
            let width = Buff.width(length,cross)
            let offset = (length + 2.6*width) * (Buff.position(time)-0.5)
            func point(_ d: CGFloat) -> CGPoint {
                let a = offset + d*width
                let b = a * 0.18
                return CGPoint(x:r.midX + (side ? b : a), y:r.midY + (side ? a : b))
            }
            let milk = dye(0xfff8d6)
            let honey = dye(0xffc669)
            let band = Gradient(colors:[.clear,honey.opacity(0.11),milk.opacity(0.24),milk.opacity(0.35),honey.opacity(0.23),honey.opacity(0.08),.clear])
            g.fill(rim,with:.linearGradient(band,startPoint:point(-1),endPoint:point(1)))
            clipHighlights(&g,r)
            g.stroke(outline(r,2.4),with:.color(dye(0xffeab5).opacity((0.12 + 0.66*min(1,time/2)) * Buff.glow(time))),lineWidth:1.9)
            let flash = Gradient(colors:[.clear,honey.opacity(0.48),milk,.white,milk,honey.opacity(0.48),.clear])
            g.stroke(outline(r,2.8),with:.linearGradient(flash,startPoint:point(-0.68),endPoint:point(0.68)),lineWidth:3.7)
        }
    }

    func outline(_ r: CGRect, _ inset: CGFloat) -> Path {
        PanelGeometry.outline(r, inset, side: side)
    }

    func clipHighlights(_ g: inout GraphicsContext, _ r: CGRect) {
        var band = Path(r.insetBy(dx:-2,dy:-2))
        band.addPath(outline(r,4.4))
        g.clip(to:band,style:FillStyle(eoFill:true))
    }

    func panel(_ g: inout GraphicsContext, _ r: CGRect, _ down: Bool, _ active: Bool) {
        func layer(_ inset: CGFloat, _ colors: [Int]) {
            g.fill(outline(r,inset),with:.linearGradient(Gradient(colors:colors.map(dye)),
                startPoint:CGPoint(x:r.midX,y:r.minY+inset),endPoint:CGPoint(x:r.midX,y:r.maxY-inset)))
        }
        layer(-1,[0x00120c,0x020d08,0x427a59])
        layer(-0.2,[0x000904,0x001109,0x000904])
        layer(1.3,down ? [0x001a11,0x326349] : [0x9bcc9f,0x49896b,0x17563c,0x062419,0x00140e])
        layer(2.6,[0x226448,0x12452e,0x0b3022,0x397558])
        layer(3.6,[0x092d20,0x0e3c29,0x0b281c])
        layer(4.4,down ? [0x031b13,0x0a3424] : [0x397757,0x104430,0x0b3b29,0x093522,0x07291d])
        if !down {
            var g = g
            clipHighlights(&g,r)
            let light = dye(0xe0ffce)
            g.stroke(outline(r,2),with:.linearGradient(Gradient(colors:[light.opacity(0.94),.clear,light.opacity(0.34),.clear,.clear,light.opacity(0.48),.clear]),
                startPoint:r.origin,endPoint:CGPoint(x:r.maxX,y:r.maxY)),lineWidth:1.55)
            if active {
                g.stroke(outline(r,2.5),with:.color(light.opacity(0.25)),lineWidth:2)
            }
        }
    }

    func hide(_ g: inout GraphicsContext, _ size: CGSize) {
        let length = side ? size.height : size.width
        let depth = side ? size.width : size.height
        if side {
            g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0))
        }
        let bounds = CGRect(x:0,y:0,width:length,height:depth)
        g.fill(Path(bounds),with:.color(dye(0x01160e)))
        var seed: UInt32 = 783
        func random() -> CGFloat {
            seed = seed &* 1664525 &+ 1013904223
            return CGFloat(seed >> 8)/16777216
        }
        let rows: [CGFloat] = [0,0.081,0.242,0.746,0.919,1]
        for row in 0..<5 {
            let h = depth*(rows[row+1]-rows[row])
            var x = -h*random()
            while x < length {
                let w = h*(row == 2 ? 0.84+random()*0.7 : 1.08+random()*1.42)
                let y = depth*rows[row]
                let skew = (random()-0.5)*h*0.19
                let bend = (random()-0.5)*h*0.16
                let radius = h*(0.19+random()*0.19)
                func cell(_ k: CGFloat) -> Path {
                    var p = Path()
                    let a = x+k, b = x+w-k, u = y+k, v = y+h-k
                    let t = max(0.6,radius-k)
                    p.move(to:CGPoint(x:a+t,y:u))
                    p.addQuadCurve(to:CGPoint(x:b-t,y:u+bend),control:CGPoint(x:x+w*0.58,y:u-bend))
                    p.addQuadCurve(to:CGPoint(x:b,y:u+t),control:CGPoint(x:b,y:u+bend))
                    p.addLine(to:CGPoint(x:b+skew,y:v-t))
                    p.addQuadCurve(to:CGPoint(x:b+skew-t,y:v),control:CGPoint(x:b+skew,y:v))
                    p.addQuadCurve(to:CGPoint(x:a+t+skew,y:v-bend),control:CGPoint(x:x+w*0.45,y:v+bend))
                    p.addQuadCurve(to:CGPoint(x:a+skew,y:v-t),control:CGPoint(x:a+skew,y:v-bend))
                    p.addLine(to:CGPoint(x:a,y:u+t))
                    p.addQuadCurve(to:CGPoint(x:a+t,y:u),control:CGPoint(x:a,y:u))
                    return p
                }
                let top = CGPoint(x:x+w*0.32,y:y)
                let bottom = CGPoint(x:x+w*0.36,y:y+h)
                let gloss = random()
                let shade = gloss > 0.72 ? 0x76ac81 : (gloss > 0.34 ? 0x488460 : 0x214e35)
                let colors = [0x052015,shade,0x22593c,0x16422d,0x03190f]
                g.stroke(cell(0.55),with:.color(dye(0x000b06)),lineWidth:2.2)
                g.fill(cell(0.87),with:.linearGradient(Gradient(colors:colors.map(dye)),startPoint:top,endPoint:bottom))
                if gloss > 0.64 {
                    let crown = CGPoint(x:x+w*(0.2+random()*0.54),y:y+1.6)
                    g.stroke(cell(1.6),with:.radialGradient(Gradient(colors:[dye(0xfff7bd).opacity(gloss*0.8),.clear]),center:crown,startRadius:0,endRadius:w*0.52),lineWidth:1.5)
                }
                x += w
            }
        }
        // Batch the grain so the static hide takes just two extra paint passes.
        let pores = CGMutablePath()
        let pebbles = CGMutablePath()
        for _ in 0..<Int(length*depth/6) {
            let x = random()*length, y = random()*depth
            let d = 0.45 + random()*1.22
            pores.addRect(CGRect(x:x,y:y,width:d*1.28,height:d))
            pebbles.addRect(CGRect(x:x,y:y+d*0.58,width:d*1.17,height:d*0.65))
        }
        g.fill(Path(pores),with:.color(.black.opacity(0.32)))
        g.fill(Path(pebbles),with:.color(dye(0xc4dba0).opacity(0.16)))
        g.stroke(Path(roundedRect:bounds.insetBy(dx:0.7,dy:0.7),cornerRadius:9),with:.color(dye(0x00150e)),lineWidth:1.5)
        for end in [false,true] {
            for lower in [false,true] {
                var cap = g
                cap.translateBy(x:end ? length : 0,y:lower ? depth : 0)
                cap.scaleBy(x:end ? -1 : 1,y:lower ? -1 : 1)
                var p = Path()
                p.move(to:.zero)
                p.addLine(to:CGPoint(x:22,y:0))
                p.addQuadCurve(to:CGPoint(x:14,y:5),control:CGPoint(x:21,y:5))
                p.addQuadCurve(to:CGPoint(x:5,y:14),control:CGPoint(x:5,y:5))
                p.addQuadCurve(to:CGPoint(x:0,y:22),control:CGPoint(x:5,y:21))
                p.closeSubpath()
                cap.stroke(p,with:.color(dye(0x130f04)),lineWidth:2.5)
                let brass = [0x76501c,0xffdc84,0xa2702d,0xffeda7,0xab7325,0x5c3713,0xe6bb66]
                cap.fill(p,with:.linearGradient(Gradient(colors:brass.map(dye)),startPoint:CGPoint(x:0,y:17),endPoint:CGPoint(x:17,y:0)))
                cap.stroke(p,with:.color(dye(0xffe5a3)),lineWidth:0.7)
            }
        }
    }
}
