import SwiftUI

private let steel = [Color(white:0.33),Color(white:0.77),Color.white,Color(white:0.61),Color(white:0.32),Color(white:0.74)]
private let gold = [Color.brown,brass,Color(white:1),brass,Color.orange,brass]

enum DrillGeometry {
    static func start(_ selection: Screw?) -> Int {
        let index = selection.flatMap { Screw.chart.firstIndex(of:$0) } ?? 1
        return max(0,min(index-1,Screw.chart.count-3))
    }
    static func phase(_ lift: CGFloat) -> CGFloat { lift * 2 * .pi }
    static func pointHeight(_ width: CGFloat) -> CGFloat { width / (2 * tan(59 * .pi / 180)) }
    static func duration(reduce: Bool) -> Double { reduce ? 0 : 0.48 }
}

struct Rack: View {
    let selected: Screw?
    let mini: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let step = w / CGFloat(mini ? 3 : max(1,Screw.chart.count))
            let first = mini ? DrillGeometry.start(selected) : 0
            let seat = h * (mini ? 0.81 : 0.70)
            let duration = DrillGeometry.duration(reduce:reduce)
            ZStack(alignment:.topLeading) {
                Canvas { ctx,size in
                    if !mini {
                        var grid = Path()
                        for x in stride(from:0.0,through:w,by:13) {
                            grid.move(to:.init(x:x,y:0)); grid.addLine(to:.init(x:x,y:h))
                        }
                        for y in stride(from:0.0,through:h,by:13) {
                            grid.move(to:.init(x:0,y:y)); grid.addLine(to:.init(x:w,y:y))
                        }
                        ctx.stroke(grid,with:.color(.white.opacity(0.055)),lineWidth:0.6)
                    }
                    func slab(_ inset:CGFloat,_ y:CGFloat,_ bottom:CGFloat,_ shades:[CGFloat], vertical:Bool = false) {
                        let rect = CGRect(x:inset,y:y,width:w-2*inset,height:bottom-y)
                        ctx.fill(Path(roundedRect:rect,cornerRadius:mini ? 0.5 : 2),
                            with:.linearGradient(Gradient(colors:shades.map { Color(white:$0) }),
                            startPoint:.init(x:0,y:y),endPoint:.init(x:vertical ? 0 : w,y:vertical ? bottom : y)))
                    }
                    let lip = seat+h*0.062
                    slab(0,lip,h,[0.24,0.54,0.35,0.19])
                    slab(0,h*0.95,h,[0.8,0.48,0.2],vertical:true)
                    slab(w*0.012,seat-h*0.075,lip+1,[0.44,0.93,0.63],vertical:true)
                    slab(0,lip,h*0.945,[0.49,0.84,0.65,0.78,0.48])
                    slab(0,lip,lip+(mini ? 0.6 : 1.6),[0.75,1,0.79])
                    if !mini {
                        for i in 1...30 {
                            let y = lip+CGFloat(i)
                            ctx.fill(Path(CGRect(x:1,y:y,width:w-2,height:0.4)),with:.color(.white.opacity(0.035*Double(i%4))))
                        }
                    }
                }
                // Keep each bit's identity across window changes so even a distant selection lifts.
                ForEach(Array(Screw.chart.enumerated()),id:\.element.size) { i,s in
                    let active = s == selected
                    let slot = i-first
                    let d = mini ? min(step*0.64,h*0.22)*(active ? 1.18 : 0.76) : step * (0.19 + CGFloat(i)*0.043)
                    let x = step * (CGFloat(slot)+0.5)
                    ZStack(alignment:.topLeading) {
                        Ellipse().fill(ink).overlay(Ellipse().stroke(.white.opacity(0.8),lineWidth:mini ? 0.4 : 1))
                            .frame(width:d+step*0.14,height:h*0.092).position(x:x,y:seat)
                        TwistBit(lift:active ? 1 : 0,index:i,mini:mini,active:active)
                            .frame(width:d,height:seat)
                            .animation(duration == 0 ? nil : .easeInOut(duration:duration),value:active)
                            .position(x:x,y:seat/2)
                        if !mini {
                            Text(s.drill).font(.system(size:15,weight:.heavy,design:.monospaced))
                                .foregroundStyle(ink).shadow(color:.white.opacity(0.85),radius:0,y:1)
                                .position(x:x,y:h*0.855)
                        }
                    }.opacity(!mini || (0..<3).contains(slot) ? 1 : 0)
                }
            }
        }.accessibilityHidden(true)
    }
}

private struct TwistBit: View, Animatable {
    var lift: CGFloat
    let index: Int
    let mini, active: Bool
    var animatableData: CGFloat {
        get { lift }
        set { lift = newValue }
    }
    var body: some View {
        Canvas { ctx,size in
            let w = size.width,h = size.height
            let top = h*((mini ? 0.32 : 0.42-CGFloat(index)*0.028)-lift*0.22)
            let tip = top+DrillGeometry.pointHeight(w)
            let finish = top+h*(mini ? 0.55 : 0.48+CGFloat(index)*0.022)
            var bit = Path()
            bit.move(to:.init(x:0,y:tip))
            bit.addLine(to:.init(x:w/2,y:top))
            bit.addLine(to:.init(x:w,y:tip))
            bit.addLine(to:.init(x:w,y:h))
            bit.addQuadCurve(to:.init(x:0,y:h),control:.init(x:w/2,y:h*1.045))
            bit.closeSubpath()
            ctx.clip(to:bit)
            ctx.fill(bit,with:.linearGradient(Gradient(colors:active ? gold : steel),startPoint:.zero,endPoint:.init(x:w,y:0)))
            var facet = Path()
            facet.move(to:.init(x:w/2,y:top))
            facet.addLine(to:.init(x:w,y:tip))
            facet.addLine(to:.init(x:w*0.32,y:tip+w*0.08))
            facet.closeSubpath()
            ctx.fill(facet,with:.color(.black.opacity(0.42)))
            // Project two helical grooves onto the visible half of a cylinder.
            let lead = min(w*4.4,(finish-tip)*0.78)
            let phase = DrillGeometry.phase(lift)
            let steps = mini ? 24 : 64
            for flute in 0..<2 {
                for turn in -1...4 {
                    let offset = CGFloat(turn*2+flute)*CGFloat.pi - phase
                    func edge(_ a:CGFloat, _ side:CGFloat) -> CGPoint {
                        let y = tip + (a+offset)*lead/(2 * .pi)
                        let taper = min(1,max(0,(finish-y)/(w*0.43)))
                        let angle = min(.pi/2,max(-.pi/2,a+side*taper))
                        return CGPoint(x:w*0.5*(1+sin(angle)),y:y)
                    }
                    if edge(2,0).y < tip || edge(-2,0).y > finish { continue }
                    var cut = Path(), rim = Path()
                    for j in 0...steps {
                        let a = CGFloat(j)*4/CGFloat(steps)-2
                        let p = edge(a,-0.33)
                        if j == 0 { cut.move(to:p); rim.move(to:p) }
                        else { cut.addLine(to:p); rim.addLine(to:p) }
                    }
                    for j in (0...steps).reversed() {
                        cut.addLine(to:edge(CGFloat(j)*4/CGFloat(steps)-2,0.33))
                    }
                    cut.closeSubpath()
                    let shadows = active ? [Color.brown,Color(red:0.35,green:0.15,blue:0.02),brass] : [.gray,ink,.gray]
                    var local = ctx
                    local.clip(to:Path(CGRect(x:0,y:tip,width:w,height:finish-tip)))
                    local.fill(cut,with:.linearGradient(Gradient(colors:shadows),startPoint:.zero,endPoint:.init(x:w,y:0)))
                    local.stroke(rim,with:.color(.white.opacity(0.9)),lineWidth:mini ? 0.55 : 1.1)
                }
            }
        }
    }
}
