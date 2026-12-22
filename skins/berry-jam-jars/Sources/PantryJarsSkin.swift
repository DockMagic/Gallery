import DockMagicKit
import SwiftUI

private func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double((n >> 8)&255)/255, blue: Double(n&255)/255)
}

struct PantryJarsSkin: DockSkin {
    let id = "pantry-jars"
    let name = "Pantry Jars"
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: ink(0xffdc99).opacity(0.09),
                   text: ink(0xfff5db), secondaryText: ink(0xffe3ba), separator: ink(0x7e3930))
    }
    var shell: SkinShell { SkinShell(cornerRadius: 5) }
    func background(_ c: SkinContext) -> some View { Pantry(c: c) }
}

struct Preserve {
    static func glow(_ phase: Double) -> Double { min(1,phase*3) }
    static let fruits = [(0xcd103c,0xff4860,0x620528),(0xe05b0d,0xffb528,0x842606),
                         (0x4146a5,0x8994ff,0x201648),(0x8d2269,0xf05ca3,0x430d39)]
    // Transmitted light, brightest reflection and stained label for each preserve.
    static let lit = [(0xff0738,0xff8661,0x890020),(0xff7900,0xffdf47,0x833000),
                      (0x434aff,0xba9aff,0x321478),(0xe40980,0xff8caa,0x790345)]
    static func margins(_ w: CGFloat, _ h: CGFloat) -> (CGFloat,CGFloat) {
        (min(w > h * 1.35 ? 6.5 : 9,w*0.126),min(10,h*0.155))
    }
    static func tilt(_ phase: Double, width: CGFloat, height: CGFloat) -> Double {
        sin(phase * 3 * .pi) * (1-phase) * min(0.065, 3.6/max(width,height))
    }
    static func frame(_ r: CGRect, side: Bool) -> CGRect {
        r.insetBy(dx: side ? -1 : -2, dy: side ? -1.25 : -4)
    }
}

private struct Pantry: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                let bounds = CGRect(origin: .zero, size: size)
                g.fill(Path(bounds), with: .color(ink(0xffedca)))
                func check(_ rect: CGRect) {
                    g.fill(Path(rect), with: .color(ink(0xfff3dc)))
                    let dye = GraphicsContext.Shading.color(ink(0xc52130).opacity(0.56))
                    for x in stride(from: rect.minX, to: rect.maxX, by: 8) {
                        g.fill(Path(CGRect(x:x,y:rect.minY,width:min(4,rect.maxX-x),height:rect.height)),with:dye)
                    }
                    for y in stride(from: rect.minY, to: rect.maxY, by: 8) {
                        g.fill(Path(CGRect(x:rect.minX,y:y,width:rect.width,height:min(4,rect.maxY-y))),with:dye)
                    }
                }
                if side {
                    for r in c.tiles {
                        g.fill(Path(CGRect(x:0,y:r.maxY,width:size.width,height:3)),with:.color(ink(0xd7a279)))
                    }
                    if let pin = c.pinButton {
                        check(CGRect(x:0,y:0,width:max(0,pin.minX-4),height:pin.maxY))
                        check(CGRect(x:pin.maxX+4,y:0,width:max(0,size.width-pin.maxX-4),height:pin.maxY))
                    }
                }
                check(CGRect(x:0,y:size.height-(side ? 8 : 5),width:size.width,height:side ? 8 : 5))
                if !side, let line = c.separator {
                    check(CGRect(x:line.maxX+3,y:0,width:max(0,size.width-line.maxX-3),height:size.height))
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                jar(Preserve.frame(c.tiles[i],side:side),i,c.hoveredIndex == i,c.pressedIndex == i)
            }
            if let a = c.addButton, let b = c.settingsButton, !side {
                jar(a.union(b).insetBy(dx:-8,dy:-4),2,c.hoveredControl != nil,c.pressedControl != nil)
            } else {
                if let a = c.addButton { jar(a.insetBy(dx:-1,dy:-2),0,c.hoveredControl == .add,c.pressedControl == .add,true) }
                if let b = c.settingsButton { jar(b.insetBy(dx:-1,dy:-2),2,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
            }
            if let p = c.pinButton { jar(p.insetBy(dx:-3,dy:-1),3,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
        }.frame(width:c.size.width,height:c.size.height)
    }
    func jar(_ r: CGRect,_ index:Int,_ hot:Bool,_ down:Bool,_ small:Bool = false) -> some View {
        Jar(index:index,small:small,down:down,phase: hot || down ? 1 : 0)
            .frame(width:r.width,height:r.height)
            .position(x:r.midX,y:r.midY)
            .animation(reduce || !hot ? nil : .easeOut(duration:0.65),value:hot)
    }
}

private struct Jar: View, Animatable {
    let index:Int
    let small:Bool
    let down:Bool
    var phase:Double
    var animatableData: Double {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let angle = Preserve.tilt(phase,width:w,height:h)
            g.translateBy(x:w/2,y:h/2 + abs(sin(angle))*w/2)
            g.rotate(by:.radians(angle))
            g.translateBy(x:-w/2,y:-h/2)
            draw(&g,w,h)
        }
    }
    func draw(_ g: inout GraphicsContext,_ w:CGFloat,_ h:CGFloat) {
        let (fruit,light,dark) = Preserve.fruits[index%4]
        let glow = Preserve.glow(phase)
        let cap = min(small ? 3 : 9,h*0.2)
        let foot:CGFloat = small ? 1 : 2
        let rad = min(9,w*0.2,h*0.2)
        func shape(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ radius:CGFloat) -> Path {
            Path(roundedRect:CGRect(x:x,y:y,width:width,height:height),cornerRadius:radius)
        }
        let (beam,flare,stain) = Preserve.lit[index%4]
        let neck = min(w*0.19,24)
        let y0 = cap + min(2,h*0.04)
        let shoulder = y0 + min(6,h*0.10)
        let base = h-foot
        var glass = Path()
        glass.move(to:CGPoint(x:neck,y:cap*0.7))
        glass.addLine(to:CGPoint(x:neck,y:y0))
        glass.addCurve(to:CGPoint(x:0.6,y:shoulder),control1:CGPoint(x:neck,y:shoulder-4),control2:CGPoint(x:0.6,y:y0))
        glass.addLine(to:CGPoint(x:0.6,y:base-rad))
        glass.addQuadCurve(to:CGPoint(x:rad,y:base),control:CGPoint(x:0.6,y:base))
        glass.addLine(to:CGPoint(x:w-rad,y:base))
        glass.addQuadCurve(to:CGPoint(x:w-0.6,y:base-rad),control:CGPoint(x:w-0.6,y:base))
        glass.addLine(to:CGPoint(x:w-0.6,y:shoulder))
        glass.addCurve(to:CGPoint(x:w-neck,y:y0),control1:CGPoint(x:w-0.6,y:y0),control2:CGPoint(x:w-neck,y:shoulder-4))
        glass.addLine(to:CGPoint(x:w-neck,y:cap*0.7))
        glass.closeSubpath()
        if small { glass = shape(0.6,cap*0.65,w-1.2,h-foot-cap*0.65,rad) }
        let shine = ink(0xfff6cc)
        func fillJam(_ colors:[Int],_ alpha:Double) {
            let gradient = Gradient(colors:colors.map { ink($0).opacity(alpha) })
            g.fill(glass,with:.linearGradient(gradient,startPoint:CGPoint(x:0,y:cap),endPoint:CGPoint(x:0,y:base)))
        }
        fillJam([dark,fruit,light,fruit,dark,fruit,light,fruit],1)
        fillJam([beam,flare,beam,beam,fruit,beam,flare,beam],glow)
        g.stroke(glass,with:.color(ink(dark)),lineWidth:1.1)
        let (horizontal,vertical) = Preserve.margins(w,h)
        let edge = small ? 1.4 : horizontal
        let top = small ? cap : min(shoulder,h*0.26,w > h*1.35 ? 13 : 16)
        let bottom = small ? 2.4 : vertical
        let label = shape(edge,top,w-2*edge,h-top-bottom,rad*0.58)
        g.fill(label,with:.color(ink(0x170919).opacity(0.79)))
        g.fill(label,with:.linearGradient(Gradient(colors:[0.96,0.58,0.93].map { ink(stain).opacity(glow*$0) }),startPoint:CGPoint(x:0,y:top),endPoint:CGPoint(x:w,y:h-bottom)))
        if down { g.fill(label,with:.color(.black.opacity(0.23))) }
        g.stroke(label,with:.color(shine.opacity(0.35+0.57*glow)),lineWidth:0.9+0.55*glow)
        if !small {
            for x in [2.9,w-2.9] {
                g.fill(shape(x-1,shoulder+1,2,(base-shoulder)*0.47,1),with:.color(.white.opacity(0.78)))
            }
            g.fill(shape(w*0.18,base-3,w*0.64,1.3,1),with:.color(shine.opacity(0.54+0.4*glow)))
            g.fill(shape(neck+1,cap,w-2*neck-2,1.2,0.6),with:.color(shine.opacity(0.65)))
        }
        // Gathered fabric, flared hem and a two-loop twine bow.
        let hem = small ? 1.5 : neck*0.62
        let inset = hem + min(7,w*0.12)
        var cloth = Path()
        cloth.move(to:CGPoint(x:inset,y:0.6))
        cloth.addLine(to:CGPoint(x:w-inset,y:0.6))
        cloth.addLine(to:CGPoint(x:w-hem,y:cap*0.84))
        let folds = max(2,Int(w/10))
        let step = (w-2*hem)/CGFloat(folds)
        for i in 0..<folds {
            let x = w-hem-CGFloat(i)*step
            cloth.addQuadCurve(to:CGPoint(x:x-step,y:cap*0.84),control:CGPoint(x:x-step/2,y:cap*1.2))
        }
        cloth.closeSubpath()
        g.fill(cloth,with:.color(ink(0xffedc8)))
        var printLayer = g
        printLayer.clip(to:cloth)
        for x in stride(from: CGFloat(1),to:w,by:10) {
            printLayer.fill(Path(CGRect(x:x,y:0,width:5,height:cap+1)),with:.color(ink(fruit).opacity(0.64)))
        }
        printLayer.fill(Path(CGRect(x:0,y:cap*0.5,width:w,height:cap)),with:.color(ink(fruit).opacity(0.37)))
        g.stroke(cloth,with:.color(ink(0x783d25)),lineWidth:0.8)
        if small { return }
        var tie = Path()
        let y = cap*0.48
        tie.move(to:CGPoint(x:(hem+inset)*0.5,y:y))
        tie.addLine(to:CGPoint(x:w-(hem+inset)*0.5,y:y))
        let m = w/2
        for d:CGFloat in [-1,1] {
            tie.move(to:CGPoint(x:m,y:y))
            tie.addCurve(to:CGPoint(x:m,y:y),control1:CGPoint(x:m+d*13,y:y-8),control2:CGPoint(x:m+d*15,y:y+6))
            tie.addLine(to:CGPoint(x:m+d*6,y:cap))
        }
        g.stroke(tie,with:.color(ink(0x562415)),style:StrokeStyle(lineWidth:3,lineCap:.round,lineJoin:.round))
        g.stroke(tie,with:.color(ink(0xffcf80)),style:StrokeStyle(lineWidth:1.45,lineCap:.round,lineJoin:.round))
    }
}
