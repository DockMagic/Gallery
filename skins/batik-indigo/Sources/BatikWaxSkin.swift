import DockMagicKit
import SwiftUI

let cream = Color(red: 1, green: 0.94, blue: 0.79)
let gold = Color(red: 1, green: 0.74, blue: 0.19)
let ink = Color(red: 0.034, green: 0.05, blue: 0.12)
let soga = Color(red: 1, green: 0.49, blue: 0.12)

struct BatikWaxSkin: DockSkin {
    let id = "batik-wax"
    let name = "Batik Wax"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .midnight, hover: .clear, pressed: gold.opacity(0.13),
                   selected: cream.opacity(0.07), text: cream, secondaryText: Color(red: 0.96, green: 0.86, blue: 0.71), separator: cream)
    }
    func background(_ c: SkinContext) -> some View { Cloth(c: c) }
}

enum Wax {
    static func count(_ length: CGFloat, _ breadth: CGFloat) -> Int {
        max(1, Int((length / max(1, breadth * 1.46)).rounded()))
    }
    static func phase(_ p: CGFloat, _ order: Int) -> CGFloat {
        min(1, max(0, p * 2.65 - CGFloat(order) * 0.4))
    }
    static func progress(_ elapsed: Double) -> CGFloat {
        min(1,max(0,elapsed / 0.85))
    }
    static func sway(_ t: Double) -> Double { 0.85 * sin(t * 0.57) }
}

struct Cloth: View {
    let c: SkinContext
    @State private var entered = Date.distantPast
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let start = entered
        let still = reduce
        ZStack {
            Color(red: 0.115, green: 0.205, blue: 0.41)
            DMAnimation(c, fps: 8) { t in
                let shift = Wax.sway(t)
                let progress = still ? 1 : Wax.progress(Date().timeIntervalSince(start))
                PrintLayer(c:c,progress:progress).equatable().offset(x: side ? 0 : shift, y: side ? shift : 0)
                Folds(side:side,t:t)
            }
            Trim(c:c, side:side)
        }.clipped()
        .onChange(of: c.hoveredIndex) { _, index in
            entered = index == nil ? .distantPast : Date()
        }
    }
}

struct PrintLayer: View, Equatable {
    let c: SkinContext
    var progress: CGFloat
    static func == (a:Self,b:Self) -> Bool {
        a.progress == b.progress && a.c.tiles == b.c.tiles && a.c.size == b.c.size &&
        a.c.edge == b.c.edge && a.c.hoveredIndex == b.c.hoveredIndex &&
        a.c.pressedIndex == b.c.pressedIndex && a.c.separator == b.c.separator
    }
    var body: some View {
        Canvas { g, size in
            let side = c.edge != .bottom
            let width = side ? size.width : size.height
            let length = side ? size.height : size.width
            func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                side ? CGPoint(x:y,y:x) : CGPoint(x:x,y:y)
            }
            // Fine resist fractures with short, branching fissures.
            var cracks = Path()
            for i in 0...Int(length/21) {
                let x = CGFloat(i)*21
                let d: CGFloat = i.isMultiple(of:2) ? 1 : -1
                cracks.move(to:point(x,0))
                for j in 1...8 {
                    let u = x + d*CGFloat(j)*2.3 + 3*sin(CGFloat(i*41+j*7)*3.4)
                    let v = width*CGFloat(j)/8
                    cracks.addLine(to:point(u,v))
                    if j == 4 {
                        cracks.addLine(to:point(u-7,v+1))
                        cracks.addLine(to:point(u-13,v-4))
                        cracks.move(to:point(u,v))
                    }
                }
            }
            let end = c.tiles.map { side ? $0.maxY : $0.maxX }.max() ?? 0
            var repeatIndex = 0
            func printRun(_ start: CGFloat, _ span: CGFloat, _ hot: Bool) {
                guard span > 5 else { return }
                let n = Wax.count(span,width)
                let step = span/CGFloat(n)
                for i in 0..<n {
                    let motif = repeatIndex % 5
                    repeatIndex += 1
                    let origin = start+CGFloat(i)*step
                    let h = min(width-9,step*1.08)
                    let w = min(step, h*2.16)
                    func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                        let u = origin+step/2+(x-50)*w/100
                        let v = width/2+(y-32)*h/64 * (motif == 2 || motif == 3 ? -1 : 1)
                        return side ? CGPoint(x:v,y:origin+step-(u-origin)) : CGPoint(x:u,y:v)
                    }
                    func line(_ path: Path,_ order: Int,_ weight: CGFloat) {
                        let style = StrokeStyle(lineWidth:weight,lineCap:.round,lineJoin:.round)
                        g.stroke(path,with:.color(cream),style:style)
                        if hot {
                            let part = path.trimmedPath(from:0,to:Wax.phase(progress,order))
                            g.stroke(part,with:.color(gold),style:StrokeStyle(lineWidth:weight+0.85,lineCap:.round))
                        }
                    }
                    var stem = Path()
                    stem.move(to:p(0,32))
                    stem.addCurve(to:p(50,32),control1:p(14,61),control2:p(34,60))
                    stem.addCurve(to:p(100,32),control1:p(66,4),control2:p(86,3))
                    line(stem,0,2.25)
                    for k in 0...1 {
                        func q(_ x:CGFloat,_ y:CGFloat)->CGPoint {
                            k == 0 ? p(x,y) : p(100-x,64-y)
                        }
                        let flower = (k == 0 && (motif == 0 || motif == 3)) ||
                                     (k == 1 && motif == 1)
                        let scroll = motif == 2 && k == 0 || motif == 3 && k == 1
                        let center = q(25,24)
                        let radius = min(w*0.205,h*0.32)
                        func dot(_ at: CGPoint, _ r: CGFloat) {
                            let disk = Path(ellipseIn:CGRect(x:at.x-r,y:at.y-r,width:2*r,height:2*r))
                            g.fill(disk,with:.color(hot && Wax.phase(progress,4) > 0.5 ? gold : cream))
                        }
                        if flower || scroll {
                            // Work in screen coordinates so each bloom stays round and upright.
                            var bloom = Path()
                            let petals: CGFloat = motif == 1 ? 6 : 5
                            for j in 0...80 {
                                let f = CGFloat(j)/80
                                let angle = f * .pi * (scroll ? 3.4 : 2)
                                let scale = scroll ? 1-0.86*f : 0.84+0.16*cos(angle*petals)
                                let at = CGPoint(x:center.x+radius*scale*sin(angle),
                                                 y:center.y-radius*scale*cos(angle))
                                if j == 0 { bloom.move(to:at) } else { bloom.addLine(to:at) }
                            }
                            if !scroll {
                                bloom.closeSubpath()
                                g.fill(bloom,with:.color(soga))
                                dot(center,radius*0.26)
                            }
                            line(bloom,k+1,2.05)
                            for j in 0..<3 {
                                dot(q(6+CGFloat(j)*5, 5+CGFloat(2-j)*5),1.55)
                            }
                            var sprig = Path()
                            sprig.move(to:q(46,38))
                            sprig.addQuadCurve(to:q(34,35),control:q(42,31))
                            line(sprig,3+k,1.8)
                            continue
                        }
                        var leaf = Path()
                        func blade(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
                            if side && k == 0 { return p(52-x*1.04, y*0.93+4) }
                            return q(x,y)
                        }
                        leaf.move(to:blade(43,42))
                        leaf.addCurve(to:blade(4,6),control1:blade(12,46),control2:blade(19,17))
                        leaf.addCurve(to:blade(43,42),control1:blade(41,6),control2:blade(45,20))
                        g.fill(leaf,with:.color(soga))
                        line(leaf,k+1,2.05)
                        var ribs = Path()
                        ribs.move(to:blade(42,41))
                        ribs.addQuadCurve(to:blade(12,11),control:blade(31,21))
                        for j in (h < 34 ? [1] : [0,1,2]) {
                            let x = CGFloat(j)*6
                            ribs.move(to:blade(23+x,19+x))
                            ribs.addLine(to:blade(31+x*0.66,16+x))
                            ribs.move(to:blade(23+x,19+x))
                            ribs.addLine(to:blade(23+x,28+x*0.83))
                        }
                        line(ribs,3+k,1.35)
                        var curl = Path()
                        curl.move(to:q(47,36))
                        curl.addCurve(to:q(40,4),control1:q(61,14),control2:q(49,3))
                        curl.addCurve(to:q(44,10),control1:q(30,5),control2:q(38,16))
                        if !side || k == 1 { line(curl,2+k,1.7) }
                    }
                }
            }
            // Connect adjacent prints with a continuous wax stem.
            for (a,b) in zip(c.tiles,c.tiles.dropFirst()) {
                let x = side ? a.maxY : a.maxX
                let y = side ? b.minY : b.minX
                var link = Path()
                link.move(to:point(x,width/2))
                link.addLine(to:point(y,width/2))
                g.stroke(link,with:.color(cream.opacity(0.7)),lineWidth:1.4)
            }
            for (i,r) in c.tiles.enumerated() {
                let hot = i == (c.pressedIndex ?? c.hoveredIndex)
                printRun(side ? r.minY : r.minX,side ? r.height : r.width,hot)
            }
            let divider = c.separator.map { side ? $0.midY : $0.midX } ?? end
            let tail = min(length,max(end,divider+2))
            g.opacity = 0.62
            printRun(tail,length-tail,false)
            g.opacity = 1
            g.stroke(cracks,with:.color(cream.opacity(0.60)),lineWidth:0.95)
            for (i,r) in c.tiles.enumerated() {
                let hot = i == (c.pressedIndex ?? c.hoveredIndex)
                let edge = ink.opacity(hot ? 0.49 : (side ? 0.59 : 0.54))
                let middle = ink.opacity(hot ? 0.62 : (side ? 0.68 : 0.665))
                let shade = Gradient(colors:[edge,middle,middle,middle,middle,middle,middle,middle,edge])
                let from = side ? CGPoint(x:r.minX,y:r.midY) : CGPoint(x:r.midX,y:r.minY)
                let to = side ? CGPoint(x:r.maxX,y:r.midY) : CGPoint(x:r.midX,y:r.maxY)
                g.fill(Path(roundedRect:r,cornerRadius:min(r.width,r.height)*0.21),
                       with:.linearGradient(shade,startPoint:from,endPoint:to))
            }
        }
    }
}

struct Folds: View {
 let side: Bool
 let t: Double
 var body: some View {
                Canvas { g, size in
                    let length = side ? size.height : size.width
                    let width = side ? size.width : size.height
                    let folds = Gradient(colors: [.clear, .black.opacity(0.26), .white.opacity(0.085), .clear])
                    for i in 0...Int(length / 170) {
                        let x = CGFloat(i)*170 + 49 + CGFloat(9*sin(t*0.39 + Double(i)))
                        let a = CGPoint(x: x-32, y: width/2-10)
                        let b = CGPoint(x: x+32, y: width/2+10)
                        g.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(folds,
                            startPoint: side ? CGPoint(x:a.y,y:a.x) : a,
                            endPoint: side ? CGPoint(x:b.y,y:b.x) : b))
                    }
                }
 }
}
struct Trim: View {
 let c: SkinContext
 let side: Bool
 var body: some View {
            Canvas { g, size in
                let length = side ? size.height : size.width
                let width = side ? size.width : size.height
                let n = max(1, Int(length/12))
                let step = length/CGFloat(n)
                for y in [CGFloat(2), width-2] {
                    func point(_ x: CGFloat, _ dy: CGFloat) -> CGPoint {
                        side ? CGPoint(x:y+dy,y:x) : CGPoint(x:x,y:y+dy)
                    }
                    var band = Path()
                    band.move(to: point(0,0))
                    band.addLine(to: point(length,0))
                    g.stroke(band, with:.color(soga),lineWidth:3.7)
                    var diamonds = Path()
                    for i in 0..<n {
                        let x = (CGFloat(i)+0.5)*step
                        diamonds.move(to:point(x-4,0))
                        diamonds.addLine(to:point(x,-1.65))
                        diamonds.addLine(to:point(x+4,0))
                        diamonds.addLine(to:point(x,1.65))
                        diamonds.closeSubpath()
                    }
                    g.fill(diamonds,with:.color(cream))
                }
                for r in [c.pinButton,c.settingsButton,c.addButton,c.separator].compactMap({$0}) {
                    g.fill(Path(roundedRect:r,cornerRadius:4),with:.color(ink.opacity(0.68)))
                }
                let control = c.pressedControl ?? c.hoveredControl
                let button = control == .add ? c.addButton :
                    control == .settings ? c.settingsButton : control == .pin ? c.pinButton : nil
                if let button {
                    g.stroke(Path(roundedRect:button.insetBy(dx:0.8,dy:0.8),cornerRadius:4),
                             with:.color(gold),lineWidth:1.4)
                }
                if let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) {
                    let r = c.tiles[i].insetBy(dx:-0.35,dy:-0.35)
                    g.stroke(Path(roundedRect:r,cornerRadius:min(r.width,r.height)*0.22),with:.color(gold),lineWidth:1.9)
                }
            }
 }
}
