import SwiftUI

struct LabButton: ButtonStyle {
    var tint: Color
    var selected = false
    var filled = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius:10,style:.continuous)
        configuration.label
            .font(.system(size:13,weight:.medium))
            .foregroundStyle(filled ? Color(rgb:0x24151b) : selected ? tint : Color(rgb:0xf8efeb))
            .background {
                shape.fill(filled ? tint : selected ? tint.opacity(0.14) : .white.opacity(0.052))
                    .overlay(shape.fill(.white.opacity(configuration.isPressed ? 0.12 : 0)))
                    .overlay(shape.strokeBorder(selected ? tint.opacity(0.83) : .white.opacity(0.13),lineWidth:1))
            }.contentShape(shape)
            .opacity(enabled ? 1 : 0.43)
    }
}

struct Controls: View {
    @ObservedObject var model: Bench
    var body: some View {
        let tint = model.stain.light
        VStack(alignment:.leading,spacing:0) {
            HStack {
                Text("Pattern")
                Spacer()
                if model.rates.preset == nil { Text("Custom").foregroundStyle(tint).font(.system(size:12)) }
            }.padding(.bottom,10)
            LazyVGrid(columns:[GridItem(.flexible(),spacing:8),GridItem(.flexible())],spacing:8) {
                ForEach(Strain.allCases,id:\.self) { preset in
                    Button { model.choose(preset.pair) } label: {
                        HStack(spacing:6) {
                            Emblem(kind:preset,tint:tint).frame(width:24,height:24)
                            Text(preset.rawValue).lineLimit(1).minimumScaleFactor(0.9)
                            Spacer(minLength:0)
                        }.padding(.horizontal,7).frame(height:41)
                    }.buttonStyle(LabButton(tint:tint,selected:model.rates == preset.pair))
                }
            }
            Spacer()
            RatePlot(model:model)
            Spacer()
            HStack {
                Text("Stain")
                Spacer()
                Text(model.stain.rawValue).font(.system(size:13,weight:.medium)).foregroundStyle(tint)
            }
            HStack(spacing:0) {
                ForEach(Stain.allCases,id:\.self) { stain in
                    if stain != .carmine { Spacer(minLength:1) }
                    Button { model.tint(stain) } label: {
                        Circle().fill(RadialGradient(colors:[stain.light,stain.tone,Color(rgb:stain.ramp[1])],
                            center:UnitPoint(x:0.34,y:0.26),startRadius:0,endRadius:21))
                            .frame(width:25,height:25)
                            .overlay(Circle().strokeBorder(.white.opacity(0.3)))
                            .padding(4)
                            .overlay(Circle().strokeBorder(stain == model.stain ? stain.light : .clear,lineWidth:1.7))
                            .contentShape(Circle())
                    }.buttonStyle(.plain).help(stain.rawValue).accessibilityLabel(stain.rawValue)
                }
            }.padding(.top,9)
        }.font(.system(size:15,weight:.semibold))
    }
}

private struct Emblem: View {
    let kind: Strain
    let tint: Color
    var body: some View {
        Canvas { ctx,size in
            let rect = CGRect(origin:.zero,size:size)
            ctx.fill(Path(ellipseIn:rect),with:.color(.black.opacity(0.48)))
            ctx.clip(to:Path(ellipseIn:rect.insetBy(dx:1,dy:1)))
            var p = Path()
            switch kind {
            case .spots:
                for (x,y) in [(6,7),(14,4),(20,10),(12,12),(4,15),(10,20),(18,18)] {
                    p.addEllipse(in:CGRect(x:x-2,y:y-2,width:4,height:4))
                }
                ctx.fill(p,with:.color(tint))
                return
            case .stripes:
                for x in stride(from:-9,through:21,by:6) {
                    p.move(to:CGPoint(x:x,y:26))
                    p.addCurve(to:CGPoint(x:x+12,y:-2),control1:CGPoint(x:x-1,y:9),control2:CGPoint(x:x+13,y:17))
                }
            case .maze:
                p.move(to:CGPoint(x:0,y:11))
                p.addCurve(to:CGPoint(x:22,y:6),control1:CGPoint(x:7,y:11),control2:CGPoint(x:4,y:-2))
                p.move(to:CGPoint(x:0,y:16))
                p.addCurve(to:CGPoint(x:16,y:12),control1:CGPoint(x:12,y:18),control2:CGPoint(x:9,y:1))
                p.addCurve(to:CGPoint(x:24,y:10),control1:CGPoint(x:20,y:18),control2:CGPoint(x:20,y:10))
                p.move(to:CGPoint(x:6,y:23))
                p.addCurve(to:CGPoint(x:25,y:17),control1:CGPoint(x:17,y:13),control2:CGPoint(x:12,y:25))
            case .coral:
                // A curved stem with unequal forks and rounded, budding ends.
                p.move(to:CGPoint(x:11,y:20))
                p.addCurve(to:CGPoint(x:10,y:4),control1:CGPoint(x:13,y:14),control2:CGPoint(x:8,y:10))
                p.move(to:CGPoint(x:11,y:16))
                p.addQuadCurve(to:CGPoint(x:4,y:11),control:CGPoint(x:5,y:16))
                p.move(to:CGPoint(x:11,y:13))
                p.addQuadCurve(to:CGPoint(x:17,y:6),control:CGPoint(x:17,y:12))
                p.move(to:CGPoint(x:15,y:10))
                p.addQuadCurve(to:CGPoint(x:20,y:12),control:CGPoint(x:19,y:10))
                p.move(to:CGPoint(x:10,y:9))
                p.addQuadCurve(to:CGPoint(x:6,y:7),control:CGPoint(x:7,y:10))
            }
            ctx.stroke(p,with:.color(tint),style:StrokeStyle(lineWidth:2.6,lineCap:.round))
        }
    }
}

struct RatePlot: View {
    @ObservedObject var model: Bench
    var body: some View {
        let pair = model.rates
        let tint = model.stain.light
        VStack(spacing:9) {
            HStack(spacing:5) {
                Text("Feed")
                Text(Rates.label(pair.f)).monospacedDigit().foregroundStyle(tint)
                Spacer()
                Text(pair.preset == .coral ? "Base kill" : "Kill").lineLimit(1).fixedSize()
                Text(Rates.label(pair.k)).monospacedDigit().foregroundStyle(tint)
            }.font(.system(size:13,weight:.medium))
            GeometryReader { g in
                let w = g.size.width-24, h = g.size.height-24
                let x = 12+w*pair.position.x, y = 12+h*pair.position.y
                ZStack {
                    RoundedRectangle(cornerRadius:11).fill(.black.opacity(0.34))
                        .overlay(RoundedRectangle(cornerRadius:11).strokeBorder(.white.opacity(0.15)))
                    Canvas { ctx,size in
                        var grid = Path()
                        for i in 0...10 {
                            let xx = 12+w*Double(i)/10
                            grid.move(to:CGPoint(x:xx,y:12))
                            grid.addLine(to:CGPoint(x:xx,y:12+h))
                        }
                        for i in 0...6 {
                            let yy = 12+h*Double(i)/6
                            grid.move(to:CGPoint(x:12,y:yy))
                            grid.addLine(to:CGPoint(x:12+w,y:yy))
                        }
                        ctx.stroke(grid,with:.color(.white.opacity(0.12)),lineWidth:1)
                        var guide = Path()
                        guide.move(to:CGPoint(x:12,y:y))
                        guide.addLine(to:CGPoint(x:w+12,y:y))
                        guide.move(to:CGPoint(x:x,y:12))
                        guide.addLine(to:CGPoint(x:x,y:h+12))
                        ctx.stroke(guide,with:.color(tint.opacity(0.65)),style:StrokeStyle(lineWidth:1.5,dash:[3,3]))
                        for preset in Strain.allCases {
                            let pt = preset.pair.position
                            let dot = CGRect(x:9+w*pt.x,y:9+h*pt.y,width:6,height:6)
                            ctx.fill(Path(ellipseIn:dot),with:.color(.white.opacity(0.68)))
                        }
                    }
                    Circle().fill(tint).frame(width:15,height:15)
                        .overlay(Circle().strokeBorder(.white,lineWidth:2))
                        .shadow(color:.black,radius:2,y:1).position(x:x,y:y)
                }.contentShape(Rectangle())
                    .gesture(DragGesture(minimumDistance:0).onChanged { v in
                        if let rate = Rates.chart((v.location.x-12)/w,(v.location.y-12)/h) {
                            model.choose(rate,commit:false)
                        }
                    }.onEnded { _ in model.save() })
            }.frame(height:116)
            Text("Drag to set feed → and kill ↑")
                .font(.system(size:12,weight:.regular)).foregroundStyle(.white.opacity(0.72))
        }
    }
}
