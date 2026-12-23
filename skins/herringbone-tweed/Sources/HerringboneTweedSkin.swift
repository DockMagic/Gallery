import DockMagicKit
import SwiftUI

func dye(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct HerringboneTweedSkin: DockSkin {
    let id = "herringbone-tweed"
    let name = "Herringbone Tweed"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .white.opacity(0.045),
                   text: dye(0xfff6df), secondaryText: dye(0xf6e1c4), separator: dye(0xe8c193))
    }
    func background(_ c: SkinContext) -> some View { Cloth(c: c) }
}

struct Cloth: View {
    let c: SkinContext
    var body: some View {
        let side = c.edge != .bottom
        let s = scaleForBar(c.size, side)
        ZStack {
            Band(size: c.size, side: side, controls: controlTabs(c.pinButton,c.settingsButton,c.addButton)).equatable()
            Canvas { g,_ in
                for (i,r) in c.tiles.enumerated() {
                    var local = g
                    local.translateBy(x:r.midX,y:r.midY)
                    pocket(&local,r.width,r.height,s,side,
                           i == c.hoveredIndex,i == c.pressedIndex)
                }
            }
            DMAnimation(c, fps: 6) { t in
                Canvas { g,size in
                    let u = 0.5+0.49*sin(t*0.076)
                    let p = CGPoint(x:size.width*(side ? 0.5 : u),y:size.height*(side ? u : 0.5))
                    g.fill(Path(CGRect(origin:.zero,size:size)),with:.radialGradient(
                        Gradient(colors:[dye(0xffb752).opacity(0.082),.clear]),center:p,
                        startRadius:0,endRadius:max(90,max(size.width,size.height)*0.32)))
                }
            }
        }
    }
}

func scaleForBar(_ size: CGSize,_ side: Bool) -> CGFloat {
    min(1.85,max(side ? 1.18 : 1,(side ? size.width : size.height)/50))
}

func seam(_ g: inout GraphicsContext,_ line: Path,_ s: CGFloat) {
    g.stroke(line,with:.color(.black.opacity(0.55)),lineWidth:1.6*s)
    g.stroke(line,with:.color(dye(0xf4ce91).opacity(0.87)),style:StrokeStyle(lineWidth:0.8*s,lineCap:.round,dash:[3*s,2*s]))
}

func pocketRect(_ w: CGFloat,_ h: CGFloat,_ s: CGFloat,_ side: Bool) -> CGRect {
    CGRect(x:-w/2,y:-h/2,width:w,height:h).insetBy(dx:side ? 1.6*s : 0.55,dy:2*s)
}

func flapScale(_ s: CGFloat,_ h: CGFloat,_ side: Bool) -> CGFloat {
    min(s, h/7.4*0.19, side ? 1.02 : 1.4)
}

func pocket(_ g: inout GraphicsContext,_ w: CGFloat,_ h: CGFloat,_ s: CGFloat,_ side: Bool,_ hot: Bool,_ down: Bool) {
    let r = pocketRect(w,h,s,side)
    let shape = Path(roundedRect:r,cornerRadius:5*s)
    var cast = g
    cast.addFilter(.shadow(color:.black.opacity(0.88),radius:hot ? 3 : 1.4,x:0,y:hot ? 2 : 1))
    cast.fill(shape,with:.color(.black.opacity(0.16)))
    let top = CGPoint(x:0,y:r.minY), foot = CGPoint(x:0,y:r.maxY)
    let cloth = down ? [0x291a15,0x40261a] : [0x39231a,0x51372b,0x37221b]
    g.fill(shape,with:.linearGradient(Gradient(colors:cloth.map{ dye($0).opacity(0.87) }),startPoint:top,endPoint:foot))
    g.stroke(shape,with:.color(dye(0x28130e)),lineWidth:2.5*s)
    g.stroke(shape,with:.linearGradient(Gradient(colors:[dye(0xffd69c),dye(0xa86332),dye(0xe1a065)]),startPoint:top,endPoint:foot),lineWidth:1.24*s)
    var stitching = Path()
    if side {
        stitching = Path(roundedRect:r.insetBy(dx:1.65*s,dy:1.65*s),cornerRadius:3.6*s)
    } else {
        let end = r.maxX-5*s
        stitching.move(to:CGPoint(x:-end,y:r.maxY-1.65*s))
        stitching.addLine(to:CGPoint(x:end,y:r.maxY-1.65*s))
    }
    seam(&g,stitching,0.78*s)

    let x = r.maxX-0.4*s
    let f = flapScale(s,h,side)
    let y = r.minY-2*s
    func flap(_ lift: CGFloat) -> Path {
        var p = Path()
        p.move(to:CGPoint(x:-x,y:y))
        p.addLine(to:CGPoint(x:x,y:y))
        p.addLine(to:CGPoint(x:x-s,y:y+2.4*f-lift*0.48))
        p.addLine(to:CGPoint(x:0,y:y+5.9*f-lift))
        p.addLine(to:CGPoint(x:-x+s,y:y+2.4*f-lift*0.48))
        p.closeSubpath()
        return p
    }
    let raised = hot && !down
    let edge = flap(raised ? 4.1*f : down ? -0.45*f : 0)
    let base = flap(raised ? -0.55*f : 0)
    var shade = g
    shade.addFilter(.shadow(color:.black.opacity(0.85),radius:raised ? 2 : 1,x:0,y:raised ? 1.8 : 1))
    shade.fill(base,with:.color(dye(0x341904)))
    if raised {
        let silk = [0xa35605,0xf2a90a,0xffe17a,0xe69907,0xffcb33,0x9e5106]
        g.fill(base,with:.linearGradient(Gradient(colors:silk.map(dye)),startPoint:CGPoint(x:-x,y:y),endPoint:CGPoint(x:x,y:y)))
    }
    g.fill(edge,with:.linearGradient(Gradient(colors:[dye(0x996548),dye(0x512e20)]),startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+5*f)))
    g.stroke(edge,with:.color(dye(0x2f160d)),style:StrokeStyle(lineWidth:1.9*f,lineJoin:.round))
    g.stroke(edge,with:.color(dye(0xe1a569)),style:StrokeStyle(lineWidth:0.95*f,lineJoin:.round))
    if !raised {
        var stitch = Path()
        stitch.move(to:CGPoint(x:-x+3*f,y:y+1.3*f))
        stitch.addLine(to:CGPoint(x:0,y:y+4.2*f))
        stitch.addLine(to:CGPoint(x:x-3*f,y:y+1.3*f))
        seam(&g,stitch,0.74*f)
    }
}

func weave(_ g: inout GraphicsContext, _ box: CGRect, _ s: CGFloat) {
    g.fill(Path(box), with: .color(dye(0x452d22)))
    let pitch = 9*s
    var yarn = [Path](repeating: Path(), count: 6)
    var nap = [Path](repeating:Path(), count:4)
    var seed: UInt32 = 229
    func random() -> CGFloat {
        seed = seed &* 1664525 &+ 1013904223
        return CGFloat(seed >> 8)/16777216
    }
    for col in 0...Int(box.width/pitch) {
        let dir: CGFloat = col%2 == 0 ? 1 : -1
        let x = CGFloat(col)*pitch
        for row in -4...Int(box.height/(4*s))+4 {
            let y = CGFloat(row)*4*s + (dir < 0 ? 2*s : 0)
            let i = Int(random()*3) + (dir < 0 ? 0 : 1)
            yarn[i].move(to: CGPoint(x:x,y:y))
            yarn[i].addLine(to: CGPoint(x:x+pitch,y:y+dir*pitch))
            if random() < 0.39 {
                let u = random()*(pitch-1.45*s)
                let length = (0.75+random()*0.7)*s
                let k = 2+Int(random()*2)
                nap[k].move(to:CGPoint(x:x+u,y:y+dir*u))
                nap[k].addLine(to:CGPoint(x:x+u+length,y:y+dir*(u+length)))
            }
            for j in 0..<5 {
                let u = (CGFloat(j)+0.5)*pitch/5
                let v = y+dir*u+random()*s*0.6
                let k = random()<0.6 ? 4 : 5
                yarn[k].move(to: CGPoint(x:x+u,y:v-s))
                yarn[k].addLine(to: CGPoint(x:x+u,y:v+s))
            }
        }
    }
    for (i,n) in [0x805237,0xa26f49,0xbb8961,0xc19a77,0xffdeaa,0x241711].enumerated() {
        g.stroke(yarn[i], with:.color(dye(n).opacity(i<4 ? 0.87 : 0.44)), lineWidth:(i<4 ? 1.95 : 0.65)*s)
    }
    for _ in 0..<Int(box.width*box.height/(s*s)*0.28) {
        let x = random()*box.width, y = random()*box.height
        let k = Int(random()*2)
        nap[k].move(to: CGPoint(x:x,y:y))
        nap[k].addLine(to: CGPoint(x:x+(random()*3-1.5)*s,y:y+random()*2*s))
    }
    for (i,n) in [0xffe8c4,0x20100a,0x768046,0xa44e2c].enumerated() {
        g.stroke(nap[i], with:.color(dye(n).opacity(i<2 ? 0.29 : 0.85)), style: StrokeStyle(lineWidth:(i<2 ? 0.45 : 0.9)*s,lineCap:.round))
    }
}

func controlTabs(_ pin: CGRect?,_ settings: CGRect?,_ add: CGRect?) -> [CGRect] {
    let pair = (settings ?? .null).union(add ?? .null)
    return [pin,pair.isNull ? nil : pair].compactMap { $0 }
}

struct Band: View, Equatable {
    let size: CGSize
    let side: Bool
    let controls: [CGRect]
    var body: some View {
        let s = scaleForBar(size,side)
        return Canvas { g,size in
                let box = CGRect(origin:.zero,size:size)
                weave(&g,box,s)
                for r in controls {
                    let tab = Path(roundedRect:r.insetBy(dx:0.45,dy:0.45),cornerRadius:4)
                    g.fill(tab,with:.linearGradient(Gradient(colors:[dye(0x704029),dye(0x432317)]),
                        startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.maxX,y:r.maxY)))
                    g.stroke(tab,with:.color(dye(0x30190c)),lineWidth:1.6)
                    g.stroke(tab,with:.color(dye(0xd79c61)),lineWidth:0.75)
                }
                if side {
                    g.translateBy(x:size.width,y:0)
                    g.rotate(by:.degrees(90))
                }
                let length = side ? size.height : size.width
                let depth = side ? size.width : size.height
                for y in [CGFloat(0),depth] {
                    for d in [0.65,2.25] {
                        let h = y==0 ? d : y-d
                        var line = Path()
                        line.move(to:CGPoint(x:0,y:h))
                        line.addLine(to:CGPoint(x:length,y:h))
                        seam(&g,line,0.85)
                    }
                }
            }
    }
}
