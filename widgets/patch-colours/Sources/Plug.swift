import SwiftUI
import DockMagicKit

struct Plug: View {
    let w: Wiring
    let select: (Int)->Void
    @Environment(\.dmTheme) var t
    @Environment(\.accessibilityReduceMotion) var reduced
    var trigger: [String] { [w.active,String(w.clip),String(w.crossover),String(w.second)] }

    var body: some View {
        ZStack(alignment:.top) {
            housing
            ForEach(Array(w.wires().enumerated()),id:\.offset) { i,wire in
                conductor(wire,i)
            }
            jacket
            HStack(spacing:0) {
                ForEach(w.wires()) { wire in
                    lane(wire)
                }
            }
        }.frame(width:464,height:390,alignment:.top)
    }

    private var outline: Path {
        Path { p in
            p.move(to:CGPoint(x:11,y:70))
            for (x,y) in [(453,70),(461,78),(461,192),(454,200),(454,223),
                          (440,237),(410,237),(327,311),(327,325),(137,325),
                          (137,311),(54,237),(24,237),(10,223),(10,200),(3,192),(3,78)] {
                p.addLine(to:CGPoint(x:x,y:y))
            }
            p.closeSubpath()
        }
    }
    private var housing: some View {
        Canvas { ctx,_ in
            let glass = Color(red:0.68,green:0.91,blue:1)
            func wash(_ path:Path,_ stops:[Double],_ x:CGFloat,_ end:CGFloat) {
                ctx.fill(path,with:.linearGradient(Gradient(colors:stops.map { glass.opacity($0) }),
                         startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:end,y:0)))
            }
            wash(outline,[0.48,0.14,0.24,0.1,0.16,0.35,0.12,0.42],3,461)
            ctx.stroke(outline,with:.color(glass.opacity(0.8)),lineWidth:1.5)
            let inner = outline.applying(CGAffineTransform(a:0.965,b:0,c:0,d:0.951,tx:8.12,ty:10))
            ctx.stroke(inner,with:.color(glass.opacity(0.36)),lineWidth:2)
            for i in 0..<8 {
                let x = CGFloat(36+i*56)
                let slot = Path(roundedRect:CGRect(x:x-19,y:74,width:38,height:138),cornerRadius:5)
                ctx.fill(slot,with:.color(.black.opacity(0.55)))
                ctx.stroke(slot,with:.color(glass.opacity(0.64)),lineWidth:1)
                if i < 7 {
                    let rib = Path(roundedRect:CGRect(x:x+22,y:78,width:12,height:123),cornerRadius:4)
                    wash(rib,[0.06,0.58,0.15,0.04],x+22,x+34)
                }
            }
            for x in [28,416] {
                let recess = Path(roundedRect:CGRect(x:x,y:217,width:20,height:9),cornerRadius:3)
                ctx.fill(recess,with:.color(.black.opacity(0.5)))
                ctx.stroke(recess,with:.color(glass.opacity(0.56)))
            }
        }.frame(width:464,height:390)
    }

    private func conductor(_ wire:Wire,_ i:Int) -> some View {
        let x = CGFloat(36+56*i)
        let foot = CGFloat(162+20*i)
        let route = Path { p in
            p.move(to:CGPoint(x:x,y:97))
            p.addLine(to:CGPoint(x:x,y:197))
            p.addCurve(to:CGPoint(x:foot,y:304),control1:CGPoint(x:x,y:243),control2:CGPoint(x:foot,y:261))
            p.addLine(to:CGPoint(x:foot,y:314))
        }
        return ZStack(alignment:.topLeading) {
            route.stroke(.black.opacity(0.45),lineWidth:20)
            Color.clear.keyframeAnimator(initialValue:CGFloat(0),trigger:trigger) { _,fraction in
                Canvas { ctx,_ in
                    let visible = route.trimmedPath(from:reduced ? 0 : min(1,max(0,fraction)),to:1)
                    ctx.stroke(visible,with:.color(wire.striped ? .white : wire.pair.colour),lineWidth:17)
                    if wire.striped {
                        ctx.stroke(visible,with:.color(wire.pair.colour),style:StrokeStyle(lineWidth:17,dash:[7,16]))
                    }
                    ctx.stroke(visible.applying(.init(translationX:-4,y:0)),with:.color(.white.opacity(0.27)),lineWidth:3)
                    ctx.stroke(visible.applying(.init(translationX:6,y:0)),with:.color(.black.opacity(0.16)),lineWidth:3)
                }
            } keyframes: { _ in
                LinearKeyframe(CGFloat(1),duration:0)
                LinearKeyframe(CGFloat(1),duration:0.063*Double(i))
                CubicKeyframe(CGFloat(0),duration:0.29)
            }
            RoundedRectangle(cornerRadius:2)
                .fill(LinearGradient(colors:[.brown,.yellow,.white,.yellow,.brown],startPoint:.leading,endPoint:.trailing))
                .frame(width:21,height:42)
                .overlay(alignment:.top) {
                    RoundedRectangle(cornerRadius:1).fill(.white.opacity(0.64)).frame(height:4).padding(.top,3)
                }
                .opacity(w.clip ? 0.34 : 1).offset(x:x-10.5,y:73)
        }.frame(width:464,height:390)
    }

    private var jacket: some View {
        ZStack(alignment:.top) {
            RoundedRectangle(cornerRadius:6)
                .fill(LinearGradient(colors:[.black,t.hue(.cyan,.dim),t.hue(.cyan,.mark),t.hue(.cyan,.dim),.black],startPoint:.leading,endPoint:.trailing))
                .frame(width:166,height:88)
            RoundedRectangle(cornerRadius:5)
                .fill(LinearGradient(colors:[.white.opacity(0.48),.black.opacity(0.34),.white.opacity(0.22)],startPoint:.top,endPoint:.bottom))
                .frame(width:190,height:24)
                .overlay(RoundedRectangle(cornerRadius:5).stroke(.white.opacity(0.48)))
            if w.clip {
                Path { p in
                    p.move(to:CGPoint(x:0,y:0))
                    for (x,y) in [(86,0),(86,11),(74,16),(71,51),(15,51),(12,16),(0,11)] {
                        p.addLine(to:CGPoint(x:x,y:y))
                    }
                    p.closeSubpath()
                }.fill(LinearGradient(colors:[t.raised,t.hue(.cyan,.track),t.raised],startPoint:.leading,endPoint:.trailing))
                .stroke(.white.opacity(0.8),lineWidth:1.5)
                .frame(width:86,height:51)
                .overlay {
                    VStack(spacing:5) {
                        Capsule().fill(.white.opacity(0.8)).frame(width:78,height:4)
                        ForEach(0..<3,id:\.self) { _ in Capsule().fill(.white.opacity(0.5)).frame(width:44,height:3) }
                    }
                }.offset(y:9).shadow(radius:3,y:3)
            }
        }.offset(y:302)
    }

    private func lane(_ wire:Wire) -> some View {
        let lit = w.step == wire.id
        return Button { select(wire.id) } label: {
            VStack(spacing:0) {
                Text(String(wire.id)).font(.system(size:17,weight:.bold)).frame(width:32,height:25)
                    .foregroundStyle(lit ? t.surface : t.primaryText)
                    .background(lit ? t.hue(.cyan,.text) : .clear,in:Capsule())
                Text(wire.striped ? "White/" : " ").font(.system(size:12,weight:.medium)).foregroundStyle(t.secondaryText)
                Text(wire.pair.rawValue).font(.system(size:13,weight:.semibold)).foregroundStyle(t.primaryText)
            }.padding(.top,4).frame(width:56,height:198,alignment:.top)
            .background(alignment:.top) { RoundedRectangle(cornerRadius:9).fill(lit ? t.hue(.cyan,.tint) : .clear).frame(height:66) }
            .overlay(RoundedRectangle(cornerRadius:9).stroke(lit ? t.hue(.cyan,.text) : .clear,lineWidth:2))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Pin \(wire.id), \(wire.name)")
    }
}
