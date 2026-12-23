import DockMagicKit
import SwiftUI

struct MeteoriteLatticeSkin: DockSkin {
    let id = "meteorite-lattice"
    let name = "Meteorite Lattice"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .black.opacity(0.05),
                   text: metal(0x151a21), secondaryText: metal(0x38404a), separator: metal(0x222934))
    }
    func background(_ c: SkinContext) -> some View { Slab(c: c) }
}

private func metal(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

enum Etch {
    static func glint(_ seconds: Double) -> Double? {
        let phase = seconds.truncatingRemainder(dividingBy: 32)
        return phase < 9 ? phase / 9 : nil
    }
    static func scale(_ thickness: CGFloat, side: Bool) -> CGFloat {
        min(1.2, max(1, thickness / 62)) * (side ? 1.15 : 1)
    }
    static func width(_ base: CGFloat,_ scale: CGFloat) -> CGFloat {
        min(6,max(3,base*scale))
    }
}

// Stable fractures around an octagonal cut.
private func crust(_ r: CGRect, _ depth: CGFloat, _ seed: CGFloat) -> Path {
    let k = min(7, min(r.width,r.height)*0.17)
    let l = r.minX, t = r.minY, b = r.maxY, h = r.maxX
    let points = [CGPoint(x:l+k,y:t),CGPoint(x:h-k,y:t),CGPoint(x:h,y:t+k),
                  CGPoint(x:h,y:b-k),CGPoint(x:h-k,y:b),CGPoint(x:l+k,y:b),
                  CGPoint(x:l,y:b-k),CGPoint(x:l,y:t+k)]
    var p = Path()
    for i in points.indices {
        let a = points[i], z = points[(i+1)%8]
        let dx = z.x-a.x, dy = z.y-a.y
        let d = max(0.1,hypot(dx,dy))
        let n = max(1,Int(d/(depth > 1.5 ? 4.5 : 2.3)))
        for j in 0..<n {
            let f = CGFloat(j)/CGFloat(n)
            let wave = sin(CGFloat(j)*1.27 + CGFloat(i)*34.8 + seed)*357.2
            let v = depth * abs(wave.truncatingRemainder(dividingBy: 1))
            let q = CGPoint(x:a.x+dx*f-dy*v/d,y:a.y+dy*f+dx*v/d)
            if i+j == 0 { p.move(to:q) } else { p.addLine(to:q) }
        }
    }
    p.closeSubpath()
    return p
}

private func shade(_ r: CGRect,_ colors: [Int]) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors:colors.map(metal)),startPoint:CGPoint(x:r.midX,y:r.minY),endPoint:CGPoint(x:r.midX,y:r.maxY))
}

// Stable irregular spacing keeps the etch fixed when the Dock grows.
func variation(_ i: Int) -> CGFloat {
    let n = sin(CGFloat(i)*19.327+0.71)*4924.6
    return n-floor(n)
}

func plateLine(_ x: CGFloat, _ slope: CGFloat, _ thickness: CGFloat, index: Int = 0) -> (CGPoint,CGPoint) {
    let trim = thickness*(0.22+0.36*variation(index+71))
    let a: CGFloat = index%7 == 2 ? trim : -8
    let b = index%7 == 5 ? thickness-trim : thickness+8
    return (CGPoint(x:x+a*slope,y:a),CGPoint(x:x+b*slope,y:b))
}

private func brush(_ context: GraphicsContext,_ r: CGRect,_ side: Bool, field: Bool) {
    var g = context
    g.translateBy(x:r.minX,y:r.minY)
    if side { g.translateBy(x:r.width,y:0); g.rotate(by:.degrees(90)) }
    let len = side ? r.height : r.width
    let depth = side ? r.width : r.height
    for j in 0...1 {
        var grain = Path()
        let count = Int(len*depth/(field ? 34 : 48))
        for i in 0..<count {
            let k = 3*i+j*791
            let x = variation(k)*(len+12)-12, y = variation(k+1)*depth
            grain.move(to:CGPoint(x:x,y:y))
            grain.addLine(to:CGPoint(x:x+2+variation(k+2)*(field ? 8 : 26),y:y))
        }
        let ink: Color = j == 0 ? .white : .black
        g.stroke(grain,with:.color(ink.opacity(field ? 0.19 : 0.065)),lineWidth:0.42)
    }
}

private func crystals(_ context: GraphicsContext, _ bar: CGRect, _ side: Bool, gleam: Bool = false, trace: Bool = false) {
    var g = context
    let length = side ? bar.height : bar.width
    let thickness = side ? bar.width : bar.height
    let s = Etch.scale(thickness,side:side)
    if side {
        g.translateBy(x:bar.width,y:0)
        g.rotate(by:.degrees(90))
    }
    let families: [(CGFloat,CGFloat,[Int])] = [
        (0.29,21,[0x949698,0x51555c,0x707780,0x393c42]),
        (-1.13,27,[0xc2c6c7,0x858c93,0xa9adaf,0x555f69]),
        (2.5,44,[0xf3f2eb,0xb1b8be,0xdedfdc,0x818890])
    ]
    for (family,(slope,pitch,tones)) in families.enumerated() {
        let run = slope*thickness
        var x = -max(0,run)-12
        var i = family*93
        while x < length-min(0,run)+12 {
            let (a,b) = plateLine(x,slope,thickness,index:i)
            let w = Etch.width(3+2.8*variation(i),s)
            var plate = g
            plate.translateBy(x:a.x,y:a.y)
            plate.rotate(by:.radians(atan2(1.0,Double(slope))))
            let span = hypot(b.x-a.x,b.y-a.y)
            let rect = CGRect(x:0,y:-w/2,width:span,height:w)
            let tip = b.y < thickness ? w*1.6 : 0
            let root = a.y > 0 ? w*1.6 : 0
            var band = Path()
            band.move(to:CGPoint(x:root,y:-w/2))
            band.addLine(to:CGPoint(x:span,y:-w/2))
            band.addLine(to:CGPoint(x:span-tip,y:w/2))
            band.addLine(to:CGPoint(x:0,y:w/2))
            band.closeSubpath()
            if trace {
                plate.stroke(band,with:.color(metal(0x303337).opacity(0.13)),lineWidth:0.65)
            } else {
                plate.stroke(band,with:.color(metal(0x151619)),lineWidth:1.25)
                plate.fill(band,with:shade(rect,gleam ? [0xffffff,0xdee6eb,0xffffff,0xafbdc7] : tones))
                for offset in [-0.26,0.19] {
                    let line = CGRect(x:root,y:w*offset,width:max(0,span-root-tip),height:0.38)
                    let ink: Color = offset < 0 ? .white : .black
                    plate.fill(Path(line),with:.color(ink.opacity(gleam ? 0.14 : 0.4)))
                }
            }
            x += pitch*s*(0.55+0.9*variation(i+37))
            i += 1
        }
    }
}

private struct Slab: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var bar: CGRect { CGRect(origin:.zero,size:c.size) }
    var thickness: CGFloat { side ? bar.width : bar.height }
    var cut: Path { crust(bar.insetBy(dx:3.55,dy:3.55),2,5) }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                let r = bar
                let rock = crust(r,2.25,5)
                g.clip(to:rock)
                g.fill(rock,with:shade(r,[0x351f19,0x1c1616,0x291916]))
                g.fill(crust(r.insetBy(dx:1.25,dy:1.25),2.3,5),with:shade(r,[0x994f29,0x52291b,0x803d1e]))
                g.fill(crust(r.insetBy(dx:2.5,dy:2.5),1.85,3),with:.color(metal(0x37231c)))
                var lattice = g
                lattice.clip(to:cut)
                lattice.fill(cut,with:shade(r,[0x292c31,0x535860,0x34383e,0x23262a]))
                brush(lattice,r,side,field:true)
                crystals(lattice,r,side)
                for (i,tile) in c.tiles.enumerated() {
                    plate(&lattice,tile,i)
                }
                var etching = lattice
                var margins = Path()
                for tile in c.tiles {
                    let edge = facePath(tile).strokedPath(.init(lineWidth:7))
                    margins.addPath(edge)
                }
                etching.clip(to:margins)
                var faces = Path()
                for tile in c.tiles { faces.addPath(facePath(tile)) }
                etching.clip(to:faces)
                crystals(etching,r,side,trace:true)
                for (frame,hot,down) in [(c.addButton,c.hoveredControl == .add,c.pressedControl == .add),
                                         (c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings),
                                         (c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)] {
                    if let f = frame {
                        let p = Path(roundedRect:f,cornerRadius:5)
                        var button = g
                        button.opacity = 0.89
                        button.fill(p,with:shade(f,down ? [0xb1bfca,0xdde1e5] : [0xe2e5e7,0xb6bfc7]))
                        g.stroke(p,with:.color(hot ? .white : metal(0x333943)),lineWidth:1)
                    }
                }
                if let f = c.separator {
                    g.fill(Path(f.insetBy(dx:side ? 0 : -2,dy:side ? -2 : 0)),with:.color(.white.opacity(0.72)))
                }
            }
            if let i = c.hoveredIndex, c.tiles.indices.contains(i), c.pressedIndex != i {
                wash(c.tiles[i]).clipShape(cut).id(i)
            }
            if !reduced {
                DMAnimation(c,fps:10) { time in
                    Canvas { g,_ in
                        if let f = Etch.glint(time) {
                            let len = side ? bar.height : bar.width
                            let w = max(thickness, len*0.13)
                            let x = (len+2*w)*f-w
                            g.clip(to:Path(roundedRect:bar.insetBy(dx:2,dy:2),cornerRadius:7))
                            for rect in [c.addButton,c.settingsButton,c.pinButton,c.separator].compactMap({ $0 }) {
                                g.clip(to:Path(rect),options:.inverse)
                            }
                            if side { g.rotate(by:.degrees(90)); g.translateBy(x:0,y:-bar.width) }
                            let start = CGPoint(x:x-w,y:0), end = CGPoint(x:x+w,y:w*0.55)
                            let light = Gradient(colors:[.clear,.white.opacity(0.08),.white.opacity(0.36),.white.opacity(0.08),.clear])
                            g.fill(Path(CGRect(x:x-w*1.5,y:0,width:w*3,height:thickness)),with:.linearGradient(light,startPoint:start,endPoint:end))
                        }
                    }
                }
            }
        }
    }

    func faceRect(_ r: CGRect) -> CGRect {
        r.insetBy(dx:side ? 4.5 : 3.6,dy:side ? 3.6 : 4.5)
    }
    func facePath(_ r: CGRect) -> Path {
        Path(roundedRect:faceRect(r),cornerRadius:3)
    }

    func plate(_ g: inout GraphicsContext,_ r: CGRect,_ i: Int) {
        let down = c.pressedIndex == i
        let border = crust(r.insetBy(dx:-0.9,dy:-0.9),1.25,CGFloat(i)+4)
        g.stroke(border,with:.color(metal(0x311c14).opacity(0.49)),lineWidth:2.35)
        if down { g.stroke(border,with:.color(metal(0xa45a1e)),lineWidth:2.4) }
        let face = faceRect(r)
        let p = facePath(r)
        var rim = g
        rim.clip(to:border)
        rim.opacity = down ? 0.94 : 0.58
        rim.stroke(p,with:shade(face,down ? [0x6f3109,0xd69743] : [0x343a40,0x727a83,0x24272a,0x101318]),lineWidth:4.5)
        let tones = down ? [0xb6c2cd,0xc4cbd1] : [0xbac3ca,0xe1e5e6,0xcbd1d5,0xd5dadd,0xb7c0c7]
        g.fill(p,with:shade(face,tones))
        var polish = g
        polish.clip(to:p)
        brush(polish,face,side,field:false)
        g.stroke(p,with:shade(face,[0xffffff,0xaeb6bd,0x616c75]),lineWidth:1.1)
    }

    func wash(_ r: CGRect) -> some View {
        let outer = r.insetBy(dx:-1.6,dy:-1.6)
        let ring = Path(roundedRect:outer,cornerRadius:7)
        let face = facePath(r)
        return ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                g.clip(to:ring)
                g.clip(to:face,options:.inverse)
                g.fill(ring,with:shade(r,[0xf4ac44,0x793605,0xbf6416,0xffbd55]))
                g.stroke(face,with:.color(metal(0xffe5a8)),lineWidth:2)
            }
            Canvas { g,_ in
                g.clip(to:ring)
                g.clip(to:face,options:.inverse)
                g.fill(ring,with:.color(metal(0x414349)))
                crystals(g,bar,side,gleam:true)
                g.stroke(face,with:.color(.white),lineWidth:2.6)
                g.stroke(ring,with:.color(metal(0xffbf63)),lineWidth:2)
            }
            .mask {
                Wash(side:side,reduced:reduced)
                    .frame(width:outer.width,height:outer.height)
                    .position(x:r.midX,y:r.midY)
            }
            if !reduced {
                Wash(side:side,reduced:false,front:true)
                    .frame(width:outer.width,height:outer.height)
                    .position(x:r.midX,y:r.midY)
                    .mask(Canvas { g,_ in
                        g.clip(to:face,options:.inverse)
                        g.fill(ring,with:.color(.white))
                    })
            }
        }
    }
}

private struct Wash: View {
    let side: Bool
    let reduced: Bool
    var front = false
    @State private var swept = false
    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let distance = side ? size.height : size.width
            let span = max(20,distance*0.31)
            let x = swept || reduced ? distance+span : 0
            let length = front ? span : distance+span
            let origin = front ? x : x-length
            let colors: [Color] = front ? [.white,metal(0xffb642),metal(0x592701),.clear] : [.white,.white]
            LinearGradient(colors:colors,startPoint:side ? .top : .leading,endPoint:side ? .bottom : .trailing)
                .frame(width:side ? size.width : length,height:side ? length : size.height)
                .offset(x:side ? 0 : origin,y:side ? origin : 0)
                .onAppear {
                    if !reduced { withAnimation(.easeInOut(duration:1.65)) { swept = true } }
                }
        }
    }
}
