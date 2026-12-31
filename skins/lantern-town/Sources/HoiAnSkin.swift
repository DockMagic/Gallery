import DockMagicKit
import SwiftUI

private func pigment(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

struct HoiAnSkin: DockSkin {
    let id = "hoi-an"
    let name = "Lantern Town"
    private let ink = pigment(0x321d18)
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .white.opacity(0.28), pressed: ink.opacity(0.12),
                   selected: .white.opacity(0.2), text: ink, secondaryText: pigment(0x502916), separator: ink.opacity(0.6))
    }

    func background(_ c: SkinContext) -> some View {
        Canvas { g, s in
            let w = s.width, h = s.height
            let roof = min(11, min(w,h)*0.14)
            func band(_ y: CGFloat, _ height: CGFloat, _ colors: [Int]) {
                g.fill(Path(CGRect(x:0,y:y,width:w,height:height)), with: .linearGradient(
                    Gradient(colors:colors.map(pigment)),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+height)))
            }
            band(0,h,[0xd78728,0xffcf58,0xffdb78,0xf5b537])
            // Mottled lime plaster
            for i in 0..<Int(w*h/19) {
                let x = (CGFloat(i)*37.719).truncatingRemainder(dividingBy:w)
                let y = (CGFloat(i*i % 7919)*0.618).truncatingRemainder(dividingBy:h)
                let fleck = CGRect(x:x,y:y,width:CGFloat(i%5)+0.6,height:CGFloat(i%3)*0.45+0.4)
                g.fill(Path(ellipseIn:fleck),with:.color((i%2==0 ? Color.white : ink).opacity(0.065)))
            }
            band(h-3,3,[0x9a4821,0x602923,0x412125])
            band(roof*0.68,roof*0.75,[0x834020,0xeaa037,0xffcd55])
            band(0,roof*0.87,[0x271d23,0x935038,0x422022])
            // Concave pans and convex half-round caps
            let pitch = roof*1.18
            if pitch > 0 {
                for i in 0...Int(w/pitch)+1 {
                    let x = CGFloat(i)*pitch
                    let r = roof*0.34
                    let y = roof-r
                    let tone = [0xb45835,0xa14a30,0xc16840][i%3]
                    var pan = Path()
                    pan.move(to:CGPoint(x:x,y:y-1))
                    pan.addQuadCurve(to:CGPoint(x:x+pitch,y:y-1),control:CGPoint(x:x+pitch/2,y:y+r))
                    g.stroke(pan,with:.color(pigment(0xe59b60)),lineWidth:1)
                    let cap = CGRect(x:x-r,y:0,width:2*r,height:y+1)
                    g.fill(Path(cap),with:.linearGradient(Gradient(colors:[0x472129,tone,0xe09260,0x74352c,0x321c23].map(pigment)),startPoint:CGPoint(x:x-r,y:0),endPoint:CGPoint(x:x+r,y:0)))
                    let end = CGRect(x:x-r,y:y-r,width:r*2,height:r*2)
                    g.fill(Path(ellipseIn:end),with:.color(pigment(0x402026)))
                    g.stroke(Path(ellipseIn:end.insetBy(dx:0.65,dy:0.65)),with:.color(pigment(tone)),lineWidth:1.2)
                    g.fill(Path(ellipseIn:end.insetBy(dx:r*0.72,dy:r*0.72)),with:.color(pigment(0xf9ae68)))
                }
            }
        }
    }

    private func lamps(_ c: SkinContext) -> [Lantern] {
        let s = c.size
        let side = s.height > s.width
        let roof = min(11,min(s.width,s.height)*0.14)
        let blocks = c.occupied + [c.separator].compactMap { $0 }
        var result = [Lantern]()
        func row(_ top: CGFloat, _ bottom: CGFloat) {
            let height = bottom-top
            guard height > 10 else { return }
            let taken = blocks.filter { $0.maxY >= top && $0.minY <= bottom }.sorted { $0.minX < $1.minX }
            var left: CGFloat = 0
            for box in taken + [CGRect(x:s.width,y:0,width:0,height:0)] {
                let gap = box.minX-left
                let count = max(1,Int(gap/34))
                let space = gap/CGFloat(count)
                let d = min(19,(space-1.3)/1.28,height/2.5)
                if d >= 4 {
                    for k in 0..<count {
                        let i = result.count
                        let drop = min(height-2*d, min(height*0.48, max(d,10) * [0.65,1.85,1.15,2.25][i%4]))
                        result.append(Lantern(x:left+space*(CGFloat(k)+0.5),y:top,width:d,drop:drop,index:i))
                    }
                }
                left = max(left,box.maxX)
            }
        }
        if side {
            let first = c.tiles.map(\.minY).min() ?? min(48,s.height)
            row(roof-2,first-1)
            if let last = c.tiles.map(\.maxY).max() { row(last+1,s.height-3) }
        } else {
            row(roof-2,s.height-3)
        }
        return result
    }

    func foreground(_ c: SkinContext) -> some View {
        let items = lamps(c)
        return DMAnimation(c, fps: 10) { t in
            Canvas { g, _ in
                for lamp in items { lamp.paint(g, time: t) }
            }
        }
    }
}

private struct Lantern {
    let x, y, width, drop: CGFloat
    let index: Int
    func paint(_ context: GraphicsContext, time: Double) {
        var g = context
        g.translateBy(x:x,y:y)
        let phase = time*(1.35+Double(index%3)*0.09)+Double(index)*1.72
        g.rotate(by:.radians(0.032*sin(phase)))
        let d = width
        let silk = [0xc31729,0x007e79,0xe43519,0x983671,0x1665a2,0xc01235][index%6]
        let light = [0xff8651,0x60edc4,0xffbf38,0xff8bb0,0x81e2ff,0xff8357][index%6]
        func strip(_ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Int) {
            g.fill(Path(CGRect(x:-w/2,y:y,width:w,height:h)),with:.color(pigment(color)))
        }
        strip(0,0.7,drop+1,0x482324)
        g.translateBy(x:0,y:drop)
        let h = d*(index%2==0 ? 1.13 : 1.35)
        strip(h,d*0.08,d*0.5,0x952024)
        strip(h+d*0.23,d*0.16,d*0.32,0xb62b1e)
        strip(h+d*0.2,d*0.18,d*0.07,0xffdf80)
        func rib(_ f: CGFloat) -> Path {
            var p = Path()
            p.move(to:CGPoint(x:0,y:0))
            p.addCurve(to:CGPoint(x:0,y:h),control1:CGPoint(x:d*f,y:h*0.08),control2:CGPoint(x:d*f,y:h*0.83))
            return p
        }
        var body = rib(0.666)
        body.addCurve(to:.zero,control1:CGPoint(x:-d*0.666,y:h*0.83),control2:CGPoint(x:-d*0.666,y:h*0.08))
        g.fill(body,with:.radialGradient(Gradient(colors:[pigment(light),pigment(silk),pigment(0x50132a)]),center:CGPoint(x:-d*0.06,y:h*0.44),startRadius:0,endRadius:d*0.69))
        for f in [-0.43,0,0.43] {
            g.stroke(rib(f),with:.color(pigment(0xffde8a).opacity(0.62)),lineWidth:d*0.046)
        }
        for pos in [CGFloat.zero,h] {
            strip(pos-d*0.06,d*0.35,d*0.12,0x592323)
            strip(pos,d*0.31,d*0.04,0xffcc64)
        }
    }
}
