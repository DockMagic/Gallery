import SwiftUI
import DockMagicKit

private let ink = Color(red:0.025, green:0.105, blue:0.22)
private let cream = Color(red:1, green:0.965, blue:0.855)
private let blue = Color(red:0.038, green:0.36, blue:0.69)
private let dark = Color(red:0.24, green:0.085, blue:0.026)
private let honey = Color(red:0.84, green:0.44, blue:0.16)
private let sun = Color(red:1, green:0.79, blue:0.45)

struct BeachLoungersSkin: DockSkin {
    let id = "beach-loungers"
    let name = "Beach Loungers"
    var shell: SkinShell { SkinShell(material:false, cornerRadius:9) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:ink.opacity(0.06), text:ink,
                   secondaryText:Color(red:0.13,green:0.24,blue:0.37), separator:ink.opacity(0.78))
    }
    func background(_ c: SkinContext) -> some View { Beach(c:c) }
}

struct Drape {
    static func breeze(_ t: Double) -> Double {
        let p = t.truncatingRemainder(dividingBy:17)
        return p < 6 ? pow(sin(p * .pi / 6),2) : 0
    }
    static func bend(_ width: CGFloat, _ load: CGFloat, _ sway: CGFloat, _ side: Bool) -> CGFloat {
        let depth = min(7,max(5,width*0.035))
        return min(side ? 10 : 11, (depth + 1.95*sway)*load + max(0,load-1)*6)
    }
}

private struct Beach: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var body: some View {
        ZStack {
            DMAnimation(c,fps:8) { t in
                let strength = Drape.breeze(t)
                Stripes(side:side, phase:strength == 0 ? 0 : t, strength:strength).equatable()
            }
            Canvas { g,s in
                if side { g.translateBy(x:s.width,y:0); g.rotate(by:.degrees(90)) }
                let w = side ? s.height : s.width
                let h = side ? s.width : s.height
                for y in [3.5,h-3.5] {
                    var line = Path()
                    line.move(to:CGPoint(x:0,y:y)); line.addLine(to:CGPoint(x:w,y:y))
                    g.stroke(line,with:.color(ink.opacity(0.45)),lineWidth:2)
                    g.stroke(line,with:.color(cream),style:StrokeStyle(lineWidth:1.2,dash:[5,3]))
                }
                for x in [5,w-5] { spindle(&g,x:x,y:h/2,length:h,width:10,roll:0) }
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let down = c.pressedIndex == i
                let over = c.hoveredIndex == i || down
                let load: CGFloat = down ? 1.32 : over ? 1 : 0
                Sling(rect:r, side:side, index:i, load:load, moving:over && !reduced, c:c)
                    .zIndex(over ? 1 : 0)
                    .animation(reduced || c.isPreview ? nil : .spring(response:down ? 0.28 : 0.64,dampingFraction:0.62),value:load)
            }
            Canvas { g,_ in
                for (i,box) in [c.addButton,c.settingsButton,c.pinButton].enumerated() {
                    guard let r = box else { continue }
                    let hit = c.pressedControl == (i == 0 ? .add : i == 1 ? .settings : .pin)
                    let hot = c.hoveredControl == (i == 0 ? .add : i == 1 ? .settings : .pin)
                    let d = max(i == 2 ? 18 : 0,min(r.width,r.height)) * (hit ? 0.81 : hot ? 1 : 0.92)
                    let circle = Path(ellipseIn:CGRect(x:r.midX-d/2,y:r.midY-d/2,width:d,height:d))
                    g.fill(circle,with:.color(hit ? sun : cream))
                    g.stroke(circle,with:.color(hot ? honey : ink.opacity(0.65)),lineWidth:2)
                }
            }
        }
    }
}

private struct Stripes: View, Equatable {
    let side: Bool
    let phase, strength: Double
    var body: some View {
        Canvas { g,s in
            if side { g.translateBy(x:s.width,y:0); g.rotate(by:.degrees(90)) }
            let w = side ? s.height : s.width
            let h = side ? s.width : s.height
            g.fill(Path(CGRect(x:0,y:0,width:w,height:h)),with:.color(.white))
            let edges = [0.0,0.081,0.139,0.36,0.64,0.861,0.919,1.0]
            for j in [0,2,4,6] {
                var band = Path()
                for k in [j,j+1] {
                    let n = Int(ceil(w/12))
                    for a in 0...n {
                        let x = CGFloat(k == j ? a : n-a)*12
                        let wave = strength*2.8*sin(x/65-phase*1.65+Double(k)*0.24)
                        let pt = CGPoint(x:x,y:h*edges[k]+(k == 0 || k == 7 ? 0 : wave))
                        if a == 0 && k == j { band.move(to:pt) } else { band.addLine(to:pt) }
                    }
                }
                g.fill(band,with:.color(blue))
            }
            let box = Path(CGRect(x:0,y:0,width:w,height:h))
            g.fill(box,with:.linearGradient(Gradient(colors:[ink.opacity(0.42),.white.opacity(0.14),.clear,ink.opacity(0.18),.clear,ink.opacity(0.42)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            var weave = Path()
            for x in stride(from:0.0,to:w,by:2) {
                weave.move(to:CGPoint(x:x,y:0)); weave.addLine(to:CGPoint(x:x+1,y:h))
            }
            g.stroke(weave,with:.color(ink.opacity(0.09)),lineWidth:0.7)
        }
    }
}

private func spindle(_ g: inout GraphicsContext,x:CGFloat,y:CGFloat,length:CGFloat,width:CGFloat,roll:CGFloat) {
    let top = y-length/2
    func wood(_ cy:CGFloat,_ h:CGFloat,_ d:CGFloat) {
        let r = CGRect(x:x-d/2,y:cy-h/2,width:d,height:h)
        let p = Path(roundedRect:r,cornerRadius:min(d*0.36,h*0.42))
        let u = 0.36+0.215*max(-1,min(1,roll))
        let grad = Gradient(stops:[.init(color:dark,location:0),.init(color:honey,location:u*0.55),
            .init(color:sun,location:u),.init(color:honey,location:u+0.21),.init(color:dark,location:1)])
        g.fill(p,with:.linearGradient(grad,startPoint:CGPoint(x:r.minX,y:0),endPoint:CGPoint(x:r.maxX,y:0)))
        g.stroke(p,with:.color(dark.opacity(0.85)),lineWidth:0.8)
    }
    wood(y,length-2,width*0.79)
    let cap = min(length*0.12,width*0.94)
    for sign in [-1.0,1.0] {
        let end = sign < 0 ? top : top+length
        wood(end-sign*cap/2,cap,width*1.14)
        wood(end-sign*cap*1.29,cap*0.46,width)
        let strap = CGRect(x:x-width*0.47,y:end-sign*cap*1.91-cap*0.35,width:width*0.94,height:cap*0.7)
        g.fill(Path(roundedRect:strap,cornerRadius:1),with:.linearGradient(Gradient(colors:[ink,blue,ink]),startPoint:CGPoint(x:strap.minX,y:0),endPoint:CGPoint(x:strap.maxX,y:0)))
    }
}

private struct Sling: View, Animatable {
    let rect: CGRect
    let side: Bool
    let index: Int
    var load: CGFloat
    let moving: Bool
    let c: SkinContext
    var animatableData: CGFloat {
        get { load }
        set { load = newValue }
    }
    var body: some View {
        Group {
            if moving && !c.isPreview {
                DMAnimation(c,fps:12) { t in draw(sin(t*1.85)) }
            } else { draw(c.isPreview ? 0.74 : 0) }
        }
        .frame(width:rect.width+24,height:rect.height+24)
        .position(x:rect.midX,y:rect.midY)
    }
    func draw(_ sway:Double) -> some View {
        Canvas { g,s in
            g.translateBy(x:s.width/2,y:s.height/2)
            if side { g.rotate(by:.degrees(90)) }
            let w = side ? rect.height : rect.width
            let h = side ? rect.width : rect.height
            let axle = w/2 + (side ? 2 : 5)
            let a = axle - (side ? 2.6 : 2.1)
            let b = h/2 - (side ? 9 : 7)
            let swing: CGFloat = sway*load
            let bend: CGFloat = Drape.bend(w,load,sway,side)
            let lift = min(7,bend*0.83)
            let offset = a*0.54*swing
            func edge(_ y:CGFloat,_ reverse:Bool) -> Path {
                var p = Path()
                let dir:CGFloat = reverse ? -1 : 1
                p.move(to:CGPoint(x:-dir*a,y:y))
                p.addQuadCurve(to:CGPoint(x:dir*a,y:y),control:CGPoint(x:offset,y:y+2*bend))
                return p
            }
            var face = edge(-b-lift,false)
            face.addLine(to:CGPoint(x:a,y:b))
            face.addQuadCurve(to:CGPoint(x:-a,y:b),control:CGPoint(x:offset,y:b+2*bend))
            face.closeSubpath()
            var shadow = g
            shadow.translateBy(x:0,y:2.4)
            shadow.fill(face,with:.color(ink.opacity(0.46)))
            let fold = min(0.24,9/w)
            let shade = Color(red:0.8,green:0.66,blue:0.46)
            let cloth = Gradient(stops:[.init(color:shade,location:0),.init(color:cream,location:fold),
                .init(color:cream,location:1-fold),.init(color:shade,location:1)])
            g.fill(face,with:.linearGradient(cloth,startPoint:CGPoint(x:-a,y:0),endPoint:CGPoint(x:a,y:0)))
            var hem = g
            hem.clip(to:face)
            hem.stroke(edge(b,false),with:.color(dark.opacity(0.10)),lineWidth:9)
            hem.stroke(edge(-b-lift,false),with:.color(.white.opacity(0.58)),lineWidth:9)
            for y in [b-3,-b-lift+3] {
                hem.stroke(edge(y,false),with:.color(dark.opacity(0.34)),style:StrokeStyle(lineWidth:0.8,dash:[3,2]))
            }
            g.stroke(edge(b-1,false),with:.color(dark.opacity(0.32)),lineWidth:2)
            g.stroke(edge(-b-lift+1,false),with:.color(.white.opacity(0.92)),lineWidth:2)
            for sign in [-1.0,1.0] {
                if sign < 0 && index > 0 && load == 0 && !moving && c.hoveredIndex != index && c.pressedIndex != index { continue }
                if sign > 0 && (c.hoveredIndex == index+1 || c.pressedIndex == index+1) { continue }
                var rod = g
                rod.translateBy(x:axle*sign,y:sign*1.7*swing)
                rod.rotate(by:.degrees((side ? 2.8 : 0.65)*load*sign + swing*0.65))
                let length = h + (side ? -7 : 5) + sin(Double(index)*2.3)*1.6
                spindle(&rod,x:0,y:0,length:length,width:side ? 11 : 8,roll:sign*load*0.8+swing*0.35)
            }
        }
    }
}
