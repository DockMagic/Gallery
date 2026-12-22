import DockMagicKit
import SwiftUI

func metal(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

struct HammeredCopperSkin: DockSkin {
    let id = "hammered-copper"
    let name = "Hammered Copper"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: metal(0xffefbb).opacity(0.32),
                   text: metal(0x220e07), secondaryText: metal(0x341609), separator: metal(0x592211))
    }

    func background(_ c: SkinContext) -> some View {
        let tray = Tray(c: c)
        let dents = Tray.marks(c.size)
        return ZStack {
            Canvas { g, _ in tray.draw(&g, dents) }
            DMAnimation(c, fps: 6) { time in
                Canvas { g, _ in tray.shine(&g, dents, time) }
            }
            Canvas { g, _ in tray.focus(&g) }
        }
    }
}

struct Dent {
    let p: CGPoint
    let radius, tilt, seed: Double
}

struct Tray {
    let c: SkinContext
    var rect: CGRect { CGRect(origin: .zero, size: c.size) }
    var side: Bool { c.edge != .bottom }
    var length: Double { max(rect.width, rect.height) }
    var depth: Double { min(rect.width, rect.height) }
    func point(_ x: Double, _ y: Double) -> CGPoint {
        side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
    }

    static func marks(_ size: CGSize) -> [Dent] {
        var state: UInt64 = 507
        func rand() -> Double {
            state = state &* 6364136223846793005 &+ 1
            return Double(state >> 40)/16777216
        }
        var result = [Dent]()
        for row in 0...Int(size.height/6.3)+1 {
            for col in 0...Int(size.width/8)+1 {
                let x = Double(col)*8 + Double(row%2)*4 + rand()*3-1.5
                let y = Double(row)*6.3 + rand()*3-1.5
                result.append(Dent(p: CGPoint(x:x,y:y), radius: 3.6+rand()*1.6,
                                   tilt: rand()*1.7-0.85, seed: rand()))
            }
        }
        return result
    }

    static func angle(_ time: Double) -> Double { 0.92*sin(time * .pi/17) }
    func shine(_ g: inout GraphicsContext, _ dents: [Dent], _ time: Double) {
        let a = Self.angle(time)
        let light = metal(0xfffbd5)
        g.clip(to: Path(roundedRect: rect.insetBy(dx:4,dy:4), cornerRadius:10))
        for d in dents where d.seed < 0.22 {
            let delta = (a - d.tilt)*3.6
            guard abs(delta) < 1 else { continue }
            let x = d.p.x + sin(a)*2
            let y = d.p.y + cos(a)*2
            let power = 1-delta*delta
            g.fill(Path(ellipseIn:CGRect(x:x-2,y:y-1.1,width:4,height:2.2)),
                   with:.color(light.opacity(0.56*power*power)))
        }
    }

    func draw(_ g: inout GraphicsContext, _ dents: [Dent]) {
        func band(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors:colors.map(metal)), startPoint:a, endPoint:b)
        }
        let outer = Path(roundedRect:rect,cornerRadius:13)
        g.clip(to:outer)
        g.fill(outer,with:band([0x62210e,0xe07536,0xffbc71,0xde712e,0x742610],.zero,point(0,depth)))
        let copper = Gradient(colors:[0x5b1b09,0xb94714,0xf68b47,0xffda94,0xb04919].map(metal))
        let oxide = Gradient(colors:[0x113735,0x186158,0x48ac96,0x9ad8b5,0x256759].map(metal))
        for d in dents {
            let x = d.p.x, y = d.p.y, r = d.radius
            let u = side ? y : x
            let v = side ? x : y
            let edge = min(x,y,rect.maxX-x,rect.maxY-y)
            let tide = 8 + 3.5*sin(u/32+v/23) + 2.5*cos(u/13-v/14)
            let green = edge < tide + 6*d.seed && d.seed > 0.12
            let path = Path(ellipseIn:CGRect(x:x-r,y:y-r*0.84,width:r*2,height:r*1.68))
            let a = CGPoint(x:x-r*d.tilt,y:y-r*0.82)
            let b = CGPoint(x:x+r*d.tilt,y:y+r*0.82)
            g.opacity = green ? 0.96 : 0.54+d.seed*0.36
            g.fill(path,with:.linearGradient(green ? oxide : copper,startPoint:a,endPoint:b))
        }
        g.opacity = 1
        let gloss = band([0x7c230c,0xffac5b,0xffedb3,0xff9d50,0x9e3412,0xffcf84,0xb74413],.zero,point(length,depth))
        for (offset,width,color) in [(2.3,4.6,0x501908),(2.0,3.0,0xd76222),(1.6,1.25,0xffcc89)] {
            let line = Path(roundedRect:rect.insetBy(dx:offset,dy:offset),cornerRadius:13-offset)
            g.stroke(line,with:width == 1.25 ? gloss : .color(metal(color)),lineWidth:width)
        }

        for frame in c.occupied {
            let r = min(10,min(frame.width,frame.height)*0.23)
            let plate = Path(roundedRect:frame,cornerRadius:r)
            g.opacity = 0.73
            g.fill(plate,with:band([0xffaa5c,0xffdfaa,0xffcc8e,0xffa350],
                                    CGPoint(x:frame.midX,y:frame.minY),CGPoint(x:frame.midX,y:frame.maxY)))
            g.opacity = 0.7
            g.stroke(plate,with:.color(metal(0xffe6ac)),lineWidth:1)
        }
        g.opacity = 1
        let blocked = c.occupied + [c.separator].compactMap { $0 }
        var placed = [CGRect]()
        for end in [false,true] {
            for far in [false,true] {
                search: for radius in [5.0,4.3,3.6,3.1] {
                    for offset in stride(from: 10.0, through: length*0.49, by: 0.5) {
                        let v = radius + 1.5
                        let p = point(end ? length-offset : offset,far ? depth-v : v)
                        let box = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
                        guard !blocked.contains(where: { $0.intersects(box) }) else { continue }
                        let corners = [CGPoint(x:box.minX,y:box.minY),CGPoint(x:box.maxX,y:box.minY),
                                       CGPoint(x:box.minX,y:box.maxY),CGPoint(x:box.maxX,y:box.maxY)]
                        guard corners.allSatisfy({ outer.contains($0) }),
                              !placed.contains(where: { $0.intersects(box) }) else { continue }
                        placed.append(box.insetBy(dx:-6,dy:-6))
                        g.fill(Path(ellipseIn:box),with:.color(metal(0x401908)))
                        let center = CGPoint(x:p.x-radius*0.3,y:p.y-radius*0.4)
                        g.fill(Path(ellipseIn:box.insetBy(dx:0.8,dy:0.8)),
                               with:.radialGradient(Gradient(colors:[0xfffee0,0xffb964,0x903710,0xffcc89].map(metal)),
                                                    center:center,startRadius:0,endRadius:radius*1.38))
                        break search
                    }
                }
            }
        }
    }

    static func ring(_ frame: CGRect, radius: Double) -> [CGPoint] {
        let w = frame.width-2*radius, h = frame.height-2*radius
        let arc = radius * .pi/2
        let total = 2*(w+h)+4*arc
        let count = max(6,Int(total/6.4))
        return (0..<count).map { i in
            var distance = total*Double(i)/Double(count)
            for k in 0..<4 {
                let angle = Double(k) * .pi/2
                let dx = cos(angle), dy = sin(angle)
                let span = k%2 == 0 ? w : h
                let cx = k < 2 ? frame.maxX-radius : frame.minX+radius
                let cy = k == 0 || k == 3 ? frame.minY+radius : frame.maxY-radius
                if distance <= span {
                    return CGPoint(x:cx+(distance-span)*dx+radius*dy,y:cy+(distance-span)*dy-radius*dx)
                }
                distance -= span
                if distance <= arc {
                    let t = angle+distance/radius
                    return CGPoint(x:cx+radius*sin(t),y:cy-radius*cos(t))
                }
                distance -= arc
            }
            return frame.origin
        }
    }

    func focus(_ g: inout GraphicsContext) {
        var target: CGRect?
        switch c.pressedControl ?? c.hoveredControl {
        case .add: target = c.addButton
        case .settings: target = c.settingsButton
        case .pin: target = c.pinButton
        default:
            if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) { target = c.tiles[i] }
        }
        guard let f = target else { return }
        for block in c.occupied + [c.separator].compactMap({ $0 }) where block != f {
            g.clip(to:Path(block),style:FillStyle(),options:.inverse)
        }
        let pressed = c.pressedIndex != nil || c.pressedControl != nil
        let small = min(f.width,f.height) < 32
        let r = min(10,min(f.width,f.height)*0.23)
        let outline = Path(roundedRect:f,cornerRadius:r)
        g.fill(outline,with:.color(metal(pressed ? 0xff922e : 0xfff5c4).opacity(0.54)))
        g.stroke(outline,with:.color(metal(0xffed84).opacity(0.48)),lineWidth:small ? 4 : 9)
        let emboss = Gradient(colors:[0xa74208,0xffae23,0xffffed,0xfffda9].map(metal))
        let s = small ? 2.1 : 3.3
        for p in Self.ring(f,radius:r) {
            let box = CGRect(x:p.x-s,y:p.y-s,width:2*s,height:2*s)
            g.fill(Path(ellipseIn:box),with:.linearGradient(emboss,startPoint:CGPoint(x:p.x-1,y:box.minY),
                                                            endPoint:CGPoint(x:p.x+1,y:box.maxY)))
        }
    }
}
