import SwiftUI

struct Walnut: View {
    var body: some View {
        Canvas { c,size in
            let w = size.width, h = size.height
            let surface = Path(CGRect(origin:.zero,size:size))
            c.fill(surface,with:.linearGradient(Gradient(colors:[.dye(0x59301e),.dye(0x8a4b2b),.dye(0x62331e),.dye(0x401f16)]),startPoint:.zero,endPoint:CGPoint(x:0,y:h)))
            let large = h > 200
            let step: CGFloat = large ? 2.2 : 1.7
            for i in -5...Int(h/step)+6 {
                let seed = CGFloat(i)
                let y = seed*step
                let offset = sin(seed*8.462)
                let start = (offset-1)*w/2
                var grain = Path()
                for j in 0...48 {
                    let x = start + CGFloat(j)*w/24
                    let wave = sin(x*0.017+y*0.04)*2 + sin(x*0.065+seed*0.26)*0.8
                    let knot = large ? 18*sin(y*0.068)*exp(-pow((x-110)/60,2)) : 0
                    let pt = CGPoint(x:x,y:y+offset*0.8+wave+knot)
                    if j == 0 { grain.move(to:pt) } else { grain.addLine(to:pt) }
                }
                c.stroke(grain,with:.color(i.isMultiple(of:3) ? .cream.opacity(0.065) : .black.opacity(0.09)),lineWidth:0.85+offset*0.49)
            }
            if large {
                for y in stride(from:64.0,to:h,by:106) {
                    c.fill(Path(CGRect(x:0,y:y,width:w,height:2)),with:.color(.black.opacity(0.42)))
                    c.fill(Path(CGRect(x:0,y:y+2,width:w,height:1)),with:.color(.brass.opacity(0.38)))
                }
            }
            c.fill(surface, with:.radialGradient(Gradient(colors:[.clear,.black.opacity(0.33)]),center:CGPoint(x:w*0.42,y:h*0.37),startRadius:0,endRadius:max(w,h)*0.75))
        }
        .allowsHitTesting(false)
    }
}

struct Stud: View {
    var body: some View {
        Circle().fill(.linearGradient(colors:[.cream,.brass,.dye(0x814016)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Circle().strokeBorder(Color.ink.opacity(0.8),lineWidth:0.8))
            .shadow(color:.black.opacity(0.55),radius:0.7,y:1)
            .frame(width:7,height:7)
    }
}

struct Vellum: View {
    var radius: CGFloat = 10
    var body: some View {
        let panel = RoundedRectangle(cornerRadius:radius)
        panel.fill(.linearGradient(colors:[.dye(0xffefc9),.dye(0xf5deaf),.dye(0xe6c28a)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(panel.strokeBorder(Color.cream,lineWidth:1.4))
            .overlay(panel.inset(by:4).stroke(Color.lake.opacity(0.38),lineWidth:0.8))
            .shadow(color:.black.opacity(0.45),radius:3,y:3)
    }
}

// The tip is at (0,0). The ferrule, hairs, pigment and turned handle
// move together, with the handle leaning inward near the edges.
func drawBrush(_ context: GraphicsContext, tip: CGPoint, angle: CGFloat, paint: Color, size: CGFloat) {
    var c = context
    c.translateBy(x:tip.x,y:tip.y)
    c.rotate(by:.radians(angle))
    c.scaleBy(x:size,y:size)
    func finish(_ path: Path, _ colors: [Color], _ width: CGFloat) {
        c.stroke(path,with:.color(.ink.opacity(0.83)),style:StrokeStyle(lineWidth:1.3,lineJoin:.round))
        c.fill(path, with:.linearGradient(Gradient(colors:colors),startPoint:CGPoint(x:-width,y:0),endPoint:CGPoint(x:width,y:0)))
    }
    var handle = Path()
    handle.move(to:CGPoint(x:-4,y:-16))
    handle.addQuadCurve(to:CGPoint(x:-2,y:-47),control:CGPoint(x:-1.8,y:-24))
    handle.addCurve(to:CGPoint(x:2,y:-47),control1:CGPoint(x:-2,y:-51),control2:CGPoint(x:2,y:-51))
    handle.addQuadCurve(to:CGPoint(x:4,y:-16),control:CGPoint(x:1.8,y:-24))
    handle.closeSubpath()
    finish(handle,[.dye(0x381812),.dye(0xc6512d),.dye(0x862c1b),.dye(0x391912)],3)
    finish(polygon([(-5,-11),(5,-11),(6,0),(2,-0.6),(0,0.2),(-2,-0.3),(-6,0.6)]),[.ink,.brass,.cream,.dye(0x984d1e)],6)
    c.fill(polygon([(-6,0.6),(-5.6,-5),(-3,-3),(-1,-6),(1,-5),(3,-3),(5.7,-4),(6,0),(0,0.5)]),with:.color(paint))
    for i in -4...4 {
        let x = CGFloat(i)
        c.fill(polygon([(x,-11),(x+0.4,-11),(x*1.14,-1)]),with:.color(.white.opacity(0.44)))
    }
    finish(polygon([(-4,-21),(4,-21),(5,-10),(-5,-10)]),[.ink,.brass,.cream,.brass,.ink],5)
    for y: CGFloat in [-20,-18,-12] {
        c.fill(Path(CGRect(x:-4,y:y,width:8,height:0.7)),with:.color(.ink.opacity(0.78)))
    }
}

private struct WetPaint: View, Animatable {
    let current: Arms?
    let previous: Arms?
    let paint: Color
    var fraction: CGFloat
    var animatableData: CGFloat {
        get { fraction }
        set { fraction = newValue }
    }
    var body: some View {
        Canvas { c,s in
            let unit = min(s.width/132,s.height/132)
            c.translateBy(x:s.width/2-50*unit,y:s.height/2-58*unit)
            c.scaleBy(x:unit,y:unit)
            let moving = fraction < 1 && current != nil
            var back = c
            back.translateBy(x:0,y:3)
            back.stroke(Paint.shape,with:.color(.dye(0x2e160c)),style:StrokeStyle(lineWidth:8,lineJoin:.round))
            back.fill(Paint.shape,with:.color(.ink))
            if moving {
                Paint.layer(previous,in:c)
                var wet = c
                wet.clip(to:Paint.sweep(fraction))
                Paint.layer(current,in:wet)
            } else {
                Paint.layer(current,in:c)
            }
            Paint.rim(in:c,scale:unit)
            if moving {
                let x = 114*fraction - 7
                // Follow the band when painting an ordinary or its charges.
                var y = 54 + sin(fraction * .pi)*3
                if let current, previous?.ground == current.ground {
                    switch current.ordinary {
                    case .bend: y = min(84,max(20,x))
                    case .chevron: y = 40 + 0.74*abs(x-50)
                    case .fess: y = 51
                    case .none:
                        if current.count == 3 {
                            y = 31 + 44*exp(-pow((x-50)/14,2))
                        } else { y = 49 }
                    }
                }
                let tip = CGPoint(x:x,y:y)
                drawBrush(c,tip:tip,angle:0.51-fraction*1.02,paint:paint,size:min(1.1,(y+5)/51))
            }
        }
    }
}

struct OnBoard: View {
    let arms: Arms?
    var stroke: Stroke? = nil
    var hover = false
    var demonstration = false
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var fraction: CGFloat = 1
    @State private var pass: Stroke?

    private func start(_ newPass: Stroke?) {
        guard let newPass, !reduce else { return }
        pass = newPass
        withAnimation(nil) { fraction = 0 }
        Task { @MainActor in
            // Commit the unpainted first frame before animating the mask.
            try? await Task.sleep(for:.milliseconds(16))
            guard pass?.id == newPass.id else { return }
            withAnimation(.easeInOut(duration:0.6)) { fraction = 1 }
        }
    }
    var body: some View {
        WetPaint(current:arms,previous:demonstration ? nil : pass?.before,
                 paint:pass?.paint.color ?? arms?.field.color ?? .brass,
                 fraction:demonstration ? 0.52 : reduce ? 1 : fraction)
            .onChange(of:stroke?.id) { _,_ in start(stroke) }
            .onChange(of:hover) { _,isOver in
                if isOver, let arms { start(Stroke(before:nil,after:arms)) }
            }
            .accessibilityLabel(arms?.blazon ?? "Unpainted shield")
    }
}
