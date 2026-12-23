import DockMagicKit
import SwiftUI

private func dye(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct PearlStrandSkin: DockSkin {
    let id = "pearl-strand"
    let name = "Pearl Strand"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .rosewood, hover: .clear, pressed: .clear, selected: dye(0xaa5269).opacity(0.09),
                   text: dye(0x402532), secondaryText: dye(0x633947), separator: dye(0x763948).opacity(0.65))
    }
    func background(_ c: SkinContext) -> some View { Bed(c: c) }
}

// Clockwise arclength, with the seam at the middle of the upper-right bend.
struct Strand {
    let box: CGRect
    let d, r, w, h, arc, length, pitch: CGFloat
    let count: Int
    init(_ tile: CGRect, diameter: CGFloat, lift: CGFloat) {
        d = diameter
        box = tile.insetBy(dx: d*0.22, dy: d*0.22).offsetBy(dx: 0, dy: -lift)
        r = min(d*1.8, box.width/2, box.height/2)
        w = box.width-2*r
        h = box.height-2*r
        arc = r * .pi/2
        length = 2*(w+h)+4*arc
        count = max(4,Int((length/(d*1.14)).rounded()))
        pitch = length/CGFloat(count)
    }
    func point(_ distance: CGFloat) -> CGPoint {
        var s = (distance + arc/2).truncatingRemainder(dividingBy: length)
        let x = box.maxX-r, y = box.minY+r
        for i in 0..<4 {
            let cx = i < 2 ? x : box.minX+r
            let cy = i == 0 || i == 3 ? y : box.maxY-r
            if s < arc {
                let a = CGFloat(i-1) * .pi/2 + s/r
                return CGPoint(x: cx+r*cos(a), y: cy+r*sin(a))
            }
            s -= arc
            let span = i%2 == 0 ? h : w
            if s <= span {
                switch i {
                case 0: return CGPoint(x: box.maxX, y: cy+s)
                case 1: return CGPoint(x: cx-s, y: box.maxY)
                case 2: return CGPoint(x: box.minX, y: cy-s)
                default: return CGPoint(x: cx+s, y: box.minY)
                }
            }
            s -= span
        }
        return CGPoint(x: x, y: box.minY)
    }
}

private struct Bed: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let breadth = side ? c.size.width : c.size.height
        let d = min(8.5,max(4,breadth * (side ? 0.098 : 0.091)))
        let rings = c.tiles.enumerated().map { i, tile in
            let compact = tile.width < tile.height*1.15 && tile.height < tile.width*1.15
            let shortSide = side && tile.height < tile.width
            let insetY = side ? (shortSide ? -0.14 : 0.11) : (compact ? 0.12 : 0.38)
            let frame = tile.insetBy(dx: side ? d*0.38 : -0.45, dy: d*insetY)
            let lift: CGFloat = c.pressedIndex == i ? -0.4 : c.hoveredIndex == i ? 0.75 : 0
            return Strand(frame, diameter: d, lift: lift)
        }
        ZStack {
            Canvas { g, size in
                satin(&g,size,side)
                for (i,b) in rings.enumerated() {
                    let hot = c.hoveredIndex == i
                    let down = c.pressedIndex == i
                    let plate = Path(roundedRect: b.box, cornerRadius: b.r)
                    var shadow = g
                    shadow.addFilter(.shadow(color: dye(0x54142e).opacity(0.88),radius: hot && !down ? 2 : 1,y: down ? 0 : hot ? 2 : 1))
                    shadow.fill(plate,with:.color(dye(0x915264)))
                    let tones = down ? [0xe7b6b1,0xffe5d9,0xf0c3bc] : [0xf2d9c7,0xfffaf0,0xfff6e9,0xfffbf2,0xf6e2d5]
                    g.fill(plate,with:.linearGradient(Gradient(colors:tones.map(dye)),startPoint:b.box.origin,endPoint:CGPoint(x:b.box.minX+d*0.36,y:b.box.maxY)))
                    g.stroke(plate,with:.color(dye(hot ? 0xc24b6d : 0x98605a)),lineWidth:d*0.69)
                    if !hot { necklace(&g,b,nil) }
                }
            }
            DMAnimation(c, fps: 10) { time in
                Canvas { g, _ in
                    for (i,b) in rings.enumerated() {
                        if i == c.hoveredIndex {
                            necklace(&g,b,time)
                        } else {
                            let phase = (time/14+Double(i)*0.177).truncatingRemainder(dividingBy:1)
                            let p = b.point(phase*b.length)
                            let area = CGRect(x:p.x-4*d,y:p.y-4*d,width:8*d,height:8*d)
                            var gleam = g
                            gleam.clip(to:Path(roundedRect:b.box,cornerRadius:b.r),style:FillStyle())
                            gleam.fill(Path(ellipseIn:area),with:.radialGradient(Gradient(colors:[.white.opacity(0.55),.white.opacity(0)]),center:p,startRadius:0,endRadius:4*d))
                        }
                    }
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:breadth*0.32))
    }

    func necklace(_ g: inout GraphicsContext,_ b: Strand,_ time: Double?) {
        let t = time ?? 0
        let shift = (t*1.35).truncatingRemainder(dividingBy:1)
        let head = (t/5+0.08).truncatingRemainder(dividingBy:1)
        let a = b.d/2
        let white = Gradient(colors:[.white,dye(0xfffdf4),dye(0xffebdb),dye(0xd4b8be),dye(0x795c70),dye(0xffe4da)])
        let rose = Gradient(colors:[.white,dye(0xffeded),dye(0xffb7bb),dye(0xf16c8e),dye(0xa42d58),dye(0xffc1bd)])
        for j in 0..<b.count {
            let s = (CGFloat(j)+shift)*b.pitch
            let p = b.point(s)
            let delta = abs(s/b.length-head)
            let shine = time == nil ? 0 : max(0,1-min(delta,1-delta)*7)
            let circle = Path(ellipseIn:CGRect(x:p.x-a,y:p.y-a,width:2*a,height:2*a))
            g.fill(circle.offsetBy(dx:0.25,dy:0.65),with:.color(dye(0x5a2036).opacity(0.78)))
            let light = CGPoint(x:p.x-a*0.28,y:p.y-a*0.35)
            g.fill(circle,with:.radialGradient(white,center:light,startRadius:0,endRadius:1.4*a))
            if shine > 0 {
                var tint = g
                tint.opacity = min(1,shine*1.7)
                tint.fill(circle,with:.radialGradient(rose,center:light,startRadius:0,endRadius:1.4*a))
            }
            g.fill(Path(ellipseIn:CGRect(x:light.x-a*0.34,y:light.y-a*0.34,width:a*0.63,height:a*0.56)),with:.color(.white))
        }
        let p = b.point(0)
        var clasp = g
        clasp.translateBy(x:p.x,y:p.y)
        clasp.rotate(by:.degrees(45))
        let gold = Gradient(colors:[0x784011,0xffc440,0xfffabe,0xe89819,0x924910,0xffda72].map(dye))
        let lock = Path(roundedRect:CGRect(x:-1.55*a,y:-1.14*a,width:3.1*a,height:2.28*a),cornerRadius:a*0.66)
        clasp.stroke(lock,with:.color(dye(0x763817)),lineWidth:0.85)
        clasp.fill(lock,with:.linearGradient(gold,startPoint:CGPoint(x:0,y:-a),endPoint:CGPoint(x:0,y:a)))
        clasp.fill(Path(CGRect(x:0,y:-a,width:0.65,height:2*a)),with:.color(dye(0x824000)))
    }

    func satin(_ g: inout GraphicsContext,_ size: CGSize,_ side: Bool) {
        var cloth = g
        if side {
            cloth.translateBy(x:size.width,y:0)
            cloth.rotate(by:.degrees(90))
        }
        let w = side ? size.height : size.width
        let h = side ? size.width : size.height
        let base = Gradient(colors:[0xa4556a,0xffd6c8,0xda8f98,0xf0b6b7,0xffd7cc,0xefafb0,0xc37786,0xf9b7af,0x8b435e].map(dye))
        cloth.fill(Path(CGRect(x:0,y:0,width:w,height:h)),with:.linearGradient(base,startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
        for edge in 0..<4 {
            var rim = cloth
            if edge >= 2 {
                rim.translateBy(x:w,y:h)
                rim.rotate(by:.degrees(180))
            }
            if edge%2 == 1 {
                rim.translateBy(x:w,y:0)
                rim.rotate(by:.degrees(90))
            }
            let span = edge%2 == 0 ? w : h
            var x: CGFloat = 0
            var i = CGFloat(edge)*3
            while x < span+h*0.2 {
                let scale = h*(0.18+0.05*sin(i*2.4))
                var crease = rim
                crease.translateBy(x:x,y:0)
                crease.concatenate(CGAffineTransform(a:1,b:0,c:0.85*cos(i*1.8),d:1,tx:0,ty:0))
                crease.scaleBy(x:scale,y:scale*(edge%2 == 0 ? 1.6 : 1.9))
                for k in 0...1 {
                    let color = k == 0 ? dye(0x802742) : dye(0xfff7e6)
                    let p = CGPoint(x:CGFloat(k)*0.83,y:0.1)
                    crease.fill(Path(ellipseIn:CGRect(x:p.x-1,y:p.y-1,width:2,height:2)),with:.radialGradient(Gradient(colors:[color.opacity(0.76),color.opacity(0.36),color.opacity(0)]),center:p,startRadius:0,endRadius:1))
                }
                x += scale*2
                i += 1
            }
        }
    }
}
