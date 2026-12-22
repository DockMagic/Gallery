import DockMagicKit
import SwiftUI

func pigment(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
}

struct SpiceTraysSkin: DockSkin {
    let id = "spice-trays"
    let name = "Spice Trays"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: pigment(0xffce73).opacity(0.08),
                   text: pigment(0xfff5db), secondaryText: pigment(0xffe3b6), separator: pigment(0xe3ad66))
    }
    func background(_ c: SkinContext) -> some View { Counter(c: c) }
}

enum Spice {
    static let frames = 15
    static let interval = 60
    static let hues = [0xff7811,0xf53117,0xffc309,0x635aff]
    static func hue(_ i: Int) -> Int { hues[i % hues.count] }
    static func bounds(_ r: CGRect, side: Bool) -> CGRect {
        r.insetBy(dx: side ? -1 : 0, dy: side ? 0 : -1)
    }
    static func cloud(_ r: CGRect, _ t: Double) -> (center: CGPoint, radius: Double, opacity: Double) {
        let s = min(r.width,r.height)
        let wide = r.width > 2*r.height
        let rise = wide ? 0.48-0.31*t : 0.26-0.14*t
        let p = CGPoint(x:r.midX + (t-0.5)*s*0.24, y:r.minY+s*rise)
        return (p,s*(wide ? 0.12+0.118*t : 0.078+0.075*t),min(1,t*5)*(1-t*t))
    }
}

struct Counter: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            Canvas { g, size in
                wood(&g,size)
                for (i,r) in c.tiles.enumerated() {
                    let active = c.hoveredIndex == i || c.pressedIndex == i
                    tray(&g,Spice.bounds(r,side:side),i,active,c.pressedIndex == i)
                }
                if let r = c.addButton { stud(&g,r,c.hoveredControl == .add || c.pressedControl == .add) }
                if let r = c.settingsButton { stud(&g,r,c.hoveredControl == .settings || c.pressedControl == .settings) }
                if let r = c.pinButton { stud(&g,r,c.hoveredControl == .pin || c.pressedControl == .pin) }
            }
            Puff(c:c)
        }
    }

    func wood(_ g: inout GraphicsContext,_ size: CGSize) {
        let w = size.width, h = size.height
        let length = side ? h : w, depth = side ? w : h
        func point(_ u:Double,_ v:Double) -> CGPoint {
            side ? CGPoint(x:c.edge == .left ? v : w-v,y:u) : CGPoint(x:u,y:h-v)
        }
        g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[0x210f0b,0x69361f,0x341711,0x512819,0x25110d].map(pigment)),startPoint:point(0,0),endPoint:point(0,depth)))
        for i in 0..<19 {
            var grain = Path()
            let base = Double(i)*depth/19
            grain.move(to:point(0,base))
            for j in stride(from:0.0,to:length,by:66) {
                let d = sin(j*0.12+Double(i))*3
                grain.addCurve(to:point(j+66,base),control1:point(j+17,base+d),control2:point(j+44,base-d))
            }
            g.stroke(grain,with:.color(pigment(i%3 == 0 ? 0xe48c45 : 0x140702).opacity(0.29)),lineWidth:i%3 == 1 ? 1.4 : 0.65)
        }
        for edge in [false,true] {
            func rail(_ x:Double,_ y:Double)->CGPoint { point(x,edge ? depth-y : y) }
            var cuts = Path()
            for u in stride(from:7.0,through:length-7,by:12) {
                cuts.move(to:rail(u-5,2))
                cuts.addLine(to:rail(u,0.5))
                cuts.addLine(to:rail(u+5,2))
                cuts.addLine(to:rail(u,3.5))
                cuts.closeSubpath()
            }
            g.stroke(cuts,with:.color(pigment(0x190704)),lineWidth:1.6)
            g.stroke(cuts,with:.color(pigment(0xc27a42)),lineWidth:0.65)
        }
    }

    func metal(_ r:CGRect) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors:[0x874819,0xffda80,0xac5c1b,0xffed9b,0xe39835,0x884115,0xffd276].map(pigment)),startPoint:CGPoint(x:r.minX,y:r.minY),endPoint:CGPoint(x:r.maxX,y:r.midY))
    }
    func stud(_ g:inout GraphicsContext,_ r:CGRect,_ hot:Bool) {
        let s = min(r.width,r.height)-1
        guard s>2 else { return }
        let b = CGRect(x:r.midX-s/2,y:r.midY-s/2,width:s,height:s)
        g.fill(Path(ellipseIn:b),with:metal(b))
        g.fill(Path(ellipseIn:b.insetBy(dx:1,dy:1)),with:.color(pigment(hot ? 0x974111 : 0x36180d)))
    }
    func tray(_ g:inout GraphicsContext,_ r:CGRect,_ i:Int,_ hot:Bool,_ down:Bool) {
        let hue = pigment(Spice.hue(i))
        let radius = min(9,min(r.width,r.height)*0.2)
        func shape(_ inset:Double) -> Path {
            Path(roundedRect:r.insetBy(dx:inset,dy:inset),cornerRadius:max(1,radius-inset))
        }
        g.fill(shape(0),with:metal(r))
        if hot {
            g.fill(shape(0),with:.color(pigment(down ? 0xffab34 : 0xfff0a3)))
        }
        let lip = hot ? 1.9 : 1.55
        var powder = g
        powder.clip(to:shape(lip))
        let base = pigment([0xbe3500,0x970716,0xe88600,0x271195][i%4])
        let light = pigment([0xffac32,0xff6840,0xffea39,0x9987ff][i%4])
        let top = CGPoint(x:r.midX,y:r.minY)
        let bottom = CGPoint(x:r.midX,y:r.maxY)
        powder.fill(Path(r),with:.linearGradient(Gradient(colors:[hue,light,hue,base,hue]),startPoint:top,endPoint:bottom))
        // Irregular banks of loose powder on the two long lips.
        var seed = UInt64(i+52)
        func sample() -> Double {
            seed = seed &* 6364136223846793005 &+ 1
            return Double(seed >> 40)/16777216
        }
        var bright = Path(), dark = Path()
        for _ in 0..<Int((r.width+r.height)*2.4) {
            let x = sample()*r.width
            let y = sample()*min(13,r.height*0.19)
            let pt:CGPoint
            if sample() < r.width/(r.width+r.height) {
                pt = CGPoint(x:r.minX+x,y:sample()<0.5 ? r.minY+y : r.maxY-y)
            } else {
                pt = CGPoint(x:sample()<0.5 ? r.minX+y : r.maxX-y,y:r.minY+sample()*r.height)
            }
            let d = 0.8+sample()*1.5
            let grain = CGRect(origin:pt,size:CGSize(width:d,height:d*0.8))
            if sample()<0.5 { bright.addEllipse(in:grain) } else { dark.addEllipse(in:grain) }
        }
        powder.fill(dark,with:.color(base.opacity(0.85)))
        powder.fill(bright,with:.color(light.opacity(0.95)))
        let plate = Path(roundedRect:r.insetBy(dx:3.45,dy:min(12,r.height*0.158)),cornerRadius:radius*0.68)
        let shade = pigment(0x100710)
        powder.fill(plate,with:.linearGradient(Gradient(colors:[shade.opacity(0.78),shade.opacity(0.87),shade.opacity(0.76)]),startPoint:top,endPoint:bottom))
        powder.stroke(plate,with:.color(shade.opacity(0.52)),lineWidth:1)
        if hot {
            g.stroke(shape(0.95),with:.color(pigment(down ? 0xffba46 : 0xfffac5)),lineWidth:1.8)
        }
    }
}

struct Puff: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var source: Int?
    @State private var frame = Spice.frames
    var phase: Double { Double(frame) / Double(Spice.frames) }
    var body: some View {
        ZStack {
            if let i = source, c.tiles.indices.contains(i), phase < 1, !reduced {
                Canvas { g,_ in
                    let r = c.tiles[i]
                    let puff = Spice.cloud(r,phase)
                    g.clip(to:Path(roundedRect:r,cornerRadius:7))
                    let hue = pigment(Spice.hue(i))
                    let glint = pigment([0xffce7a,0xff9673,0xfff592,0xbcb2ff][i%4])
                    g.opacity = puff.opacity * (i % 4 == 2 ? 0.55 : 0.91)
                    let a = puff.radius
                    let core = CGRect(x:puff.center.x-1.65*a,y:puff.center.y-0.48*a,width:3.3*a,height:1.12*a)
                    g.fill(Path(ellipseIn:core),with:.color(hue.opacity(0.83)))
                    for (x,y,k) in [(-1.38,0.16,0.72),(1.26,0.1,0.86),(0.38,-0.42,1.06),(-0.55,-0.18,0.92),(-0.12,0.32,0.95)] {
                        let p = CGPoint(x:puff.center.x+x*puff.radius,y:puff.center.y+y*puff.radius*0.82)
                        let a = k*puff.radius*0.88
                        let disc = CGRect(x:p.x-a,y:p.y-a,width:a*2,height:a*2)
                        g.fill(Path(ellipseIn:disc),with:.radialGradient(Gradient(colors:[glint.opacity(0.52),hue,hue.opacity(0)]),center:p,startRadius:a*0.32,endRadius:a))
                    }
                }
            }
        }
        .task(id:c.hoveredIndex) {
            guard !reduced else { return }
            if let i = c.hoveredIndex {
                source = i
                frame = 0
            }
            while phase < 1 && !Task.isCancelled {
                do { try await Task.sleep(for:.milliseconds(Spice.interval)) } catch { return }
                frame += 1
            }
        }
    }

}
