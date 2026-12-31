import SwiftUI

extension Color {
    static let ink = Color(red:0.055,green:0.17,blue:0.21)
    static let sea = Color(red:0.075,green:0.29,blue:0.32)
    static let sheet = Color(red:1,green:0.944,blue:0.79)
    static let brick = Color(red:0.69,green:0.16,blue:0.095)
    static let coral = Color(red:1,green:0.31,blue:0.17)
    static let brass = Color(red:0.96,green:0.72,blue:0.34)
}
func type(_ size: CGFloat) -> Font { .system(size:size,weight:.bold,design:.monospaced) }
func display(_ size: CGFloat) -> Font { .system(size:size,weight:.heavy).width(.condensed) }

struct Grain: View {
    var cork = false
    var body: some View {
        Canvas { ctx,size in
            var seed: UInt64 = 2231
            func sample() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat(seed%65536)/65536
            }
            for _ in 0..<Int(size.width*size.height/(cork ? 13 : 23)) {
                let r = CGRect(x:sample()*size.width,y:sample()*size.height,width:sample()*(cork ? 4:2),height:sample()*2)
                ctx.fill(Path(ellipseIn:r),with:.color(sample()>0.5 ? .white:.black))
            }
        }.opacity(cork ? 0.15:0.07).allowsHitTesting(false)
    }
}

struct Paper: View {
    var stripe: CGFloat = 4
    var body: some View {
        ZStack {
            Rectangle().fill(LinearGradient(colors:[.sheet,Color(red:0.94,green:0.83,blue:0.63)],startPoint:.topLeading,endPoint:.bottomTrailing))
            Canvas { ctx,size in
                for y in [CGFloat(0),size.height-stripe] {
                    for i in 0..<Int(size.width/(2.9*stripe)) {
                        let x = CGFloat(i)*stripe*2.9
                        var path = Path()
                        path.move(to:CGPoint(x:x,y:y+stripe))
                        path.addLine(to:CGPoint(x:x+stripe,y:y))
                        path.addLine(to:CGPoint(x:x+stripe*2.55,y:y))
                        path.addLine(to:CGPoint(x:x+stripe*1.55,y:y+stripe))
                        path.closeSubpath()
                        ctx.fill(path,with:.color(i.isMultiple(of:2) ? .brick:.sea))
                    }
                }
            }
            Grain()
        }
    }
}

struct Pin: View {
    var size: CGFloat = 15
    var body: some View {
        ZStack {
            Circle().fill(.black.opacity(0.35)).offset(x:size*0.13,y:size*0.32).blur(radius:size/9)
            Circle().fill(Color(red:0.34,green:0.04,blue:0.02)).offset(y:size*0.13)
            Circle().fill(RadialGradient(colors:[.white,.coral,.brick,.black],center:UnitPoint(x:0.32,y:0.23),startRadius:0,endRadius:size))
            Circle().fill(.white.opacity(0.8)).frame(width:size/4,height:size/5).offset(x:-size/6,y:-size/5)
        }.frame(width:size,height:size)
    }
}

// A small screen print with three mountain ranges, a setting sun and a lattice mast.
struct PrintScene: View {
    var cool = false
    var body: some View {
        Canvas { c,s in
            let w=s.width, h=s.height
            func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x*w,y:y*h) }
            let sky: [Color] = cool ? [.sea,.brass] : [.brick,.coral,.brass]
            c.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:sky),startPoint:.zero,endPoint:p(0,0.9)))
            let d = min(w*0.32,h*0.76)
            c.fill(Path(ellipseIn:CGRect(x:w*0.27-d/2,y:h*0.51-d/2,width:d,height:d)),with:.color(.sheet))
            for i in 0..<3 {
                var ridge = Path()
                ridge.move(to:p(0,1))
                for j in 0...20 {
                    let y = 0.6+0.13*CGFloat(i)+0.09*sin(CGFloat(j)*0.74+CGFloat(i)*3)+0.045*cos(CGFloat(j)*2)
                    ridge.addLine(to:p(CGFloat(j)/20,y))
                }
                ridge.addLine(to:p(1,1))
                c.fill(ridge,with:.color([.brick,.sea,.ink][i]))
            }
            let x = w*0.72, half = min(w*0.14,h*0.2)
            var mast = Path()
            for sign: CGFloat in [-1,1] {
                mast.move(to:CGPoint(x:x+half*sign,y:h))
                mast.addLine(to:CGPoint(x:x,y:h*0.16))
                for i in 1...4 {
                    mast.move(to:CGPoint(x:x+sign*half*CGFloat(i)/5,y:h*(0.16+CGFloat(i)*0.168)))
                    mast.addLine(to:CGPoint(x:x-sign*half*CGFloat(i+1)/5,y:h*(0.16+CGFloat(i+1)*0.168)))
                }
                for r in [h*0.14,h*0.235] {
                    let a: Double = sign>0 ? 0:180
                    mast.move(to:CGPoint(x:x+sign*r*0.707,y:h*0.28-sign*r*0.707))
                    mast.addArc(center:CGPoint(x:x,y:h*0.28),radius:r,startAngle:.degrees(a-45),endAngle:.degrees(a+45),clockwise:false)
                }
            }
            c.stroke(mast,with:.color(.ink),lineWidth:max(1,h*0.035))
            c.fill(Path(ellipseIn:CGRect(x:x-2,y:h*0.28-2,width:4,height:4)),with:.color(.ink))
        }.clipped()
    }
}

struct Postcard: View {
    let entry: Contact?
    let index: Int
    var pinned = true
    var unprinted = false
    var body: some View {
        VStack(spacing:3) {
            HStack {
                Text("QSL").italic().foregroundStyle(Color.brick)
                Spacer()
                Text(entry?.band ?? "RADIO").font(type(11)).lineLimit(1).truncationMode(.middle).frame(maxWidth:62,alignment:.trailing)
            }.font(display(15))
            PrintScene(cool:index%2 == 1).frame(height:37)
                .mask(Circle().frame(width:150,height:150).scaleEffect(unprinted ? 0:1))
            HStack(spacing:4) {
                Text(entry?.call ?? "Air mail").font(display(20)).truncationMode(.middle)
                Spacer(minLength:0)
                Text(entry?.grid ?? "").font(type(11)).fixedSize()
            }.lineLimit(1)
        }.foregroundStyle(Color.ink).padding(.horizontal,9).frame(width:159,height:111)
        .background(Paper().shadow(color:.black.opacity(0.55),radius:4,x:2,y:5))
        .overlay(alignment:.top) { if pinned { Pin().offset(y:-4) } }
        .rotationEffect(.degrees([-6.0,5.0,4.0,-4.0][index%4]))
    }
}

struct Needle: View {
    var angle: Double
    var onRim = false
    var body: some View {
        Canvas { c,s in
            let r = s.width/2
            c.translateBy(x:r,y:r)
            if onRim {
                // Leave the inner 78% for the map, even at the longest range.
                var arrow = Path()
                arrow.move(to:CGPoint(x:0,y:-0.99*r))
                arrow.addLine(to:CGPoint(x:0.105*r,y:-0.805*r))
                arrow.addLine(to:CGPoint(x:0,y:-0.845*r))
                arrow.addLine(to:CGPoint(x:-0.105*r,y:-0.805*r))
                arrow.closeSubpath()
                c.fill(arrow,with:.linearGradient(Gradient(colors:[.coral,.coral,.brick]),
                    startPoint:CGPoint(x:-0.08*r,y:0),endPoint:CGPoint(x:0.08*r,y:0)))
                c.stroke(arrow,with:.color(.sheet),style:StrokeStyle(lineWidth:r>60 ? 1.5:1,lineJoin:.round))
                return
            }
            func triangle(_ x: CGFloat,_ y: CGFloat,_ color: Color) {
                var path = Path()
                path.move(to:CGPoint(x:0,y:y*r))
                path.addLine(to:CGPoint(x:x*r,y:0))
                path.addLine(to:CGPoint(x:0,y:-y*r*0.14))
                path.closeSubpath()
                c.fill(path,with:.color(color))
            }
            let w: CGFloat = r<10 ? 0.44 : r<30 ? 0.3:0.106
            triangle(-w,0.59,.sheet)
            triangle(w,0.59,.brass)
            triangle(-w,-0.96,.coral)
            triangle(w,-0.96,r<10 ? .coral:.brick)
            if r<10 { return }
            for (scale,color) in [(1.0,Color.ink),(0.76,.brass),(0.36,.ink)] {
                let d = max(1.5,r*0.076)*scale
                c.fill(Path(ellipseIn:CGRect(x:-d,y:-d,width:2*d,height:2*d)),with:.color(color))
            }
        }.rotationEffect(.degrees(angle))
    }
}

// Draw north-up, then rotate the entire trace and its endpoint together.
struct ContactArc: Shape {
    let km: Double
    // Discrete ranges keep the map steady as a locator gains precision.
    var rangeKM: Double {
        let ranges: [Double] = [1,2,3,5,7,10,15,20,30,40,55,75,100,140,200,280,400,
                                560,800,1100,1500,2100,3000,4000,4200,5000,7000,10000,14000]
        return ranges.first { km <= 0.88 * $0 } ?? Atlas.worldRadius
    }
    var rangeLabel: String { "\(Int(rangeKM.rounded())) km" }
    var isRadar: Bool { rangeKM < Atlas.minimumLandRangeKM }
    var ringLabels: [String] {
        let step = rangeKM / 4
        let format = FloatingPointFormatStyle<Double>.number.locale(Locale(identifier:"en_US"))
            .grouping(.never).precision(.fractionLength(0...2))
        return (1...4).map { (Double($0) * step).formatted(format) + " km" }
    }
    func distance(_ radius: CGFloat) -> CGFloat {
        radius * km / rangeKM
    }
    func path(in rect: CGRect) -> Path {
        let radius = min(rect.width, rect.height) / 2
        let length = distance(radius)
        let end = CGPoint(x:rect.midX, y:rect.midY - length)
        var line = Path()
        line.move(to: CGPoint(x: rect.midX, y: rect.midY))
        if km < 2000 {
            line.addLine(to:end)
        } else {
            line.addQuadCurve(to:end, control:CGPoint(x:rect.midX + length * 0.2, y:rect.midY - length / 2))
        }
        return line
    }
}

struct Dial: View {
    let home: Locator?
    let route: Route?
    let diameter: CGFloat
    var sweep = false
    var previousBearing = 0.0
    // Choose the equivalent starting angle nearest the destination across north.
    static func startAngle(from previous: Double, to heading: Double) -> Double {
        previous + 360 * ((heading - previous) / 360).rounded(.toNearestOrEven)
    }
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let big = diameter>135
        let scale: CGFloat = big ? 0.76 : 0.86
        let compass = diameter*scale
        let detailed = diameter >= 75
        let trace = detailed && route?.heading != nil ? route.map { ContactArc(km:$0.km) } : nil
        let radar = trace?.isRadar == true
        let d = trace == nil ? compass : compass * 0.78
        ZStack {
            Circle().fill(LinearGradient(colors:[.sheet,.brass,.ink,.brass],startPoint:.topLeading,endPoint:.bottomTrailing))
            Circle().fill(RadialGradient(colors:[.sea,.ink],center:.center,startRadius:0,endRadius:diameter*0.48)).padding(max(1,diameter*0.018))
            if let home, let land = Atlas.land(home,rangeKM:trace?.rangeKM ?? Atlas.worldRadius) {
                Image(decorative:land,scale:1).resizable().frame(width:d,height:d)
            }
            Canvas { ctx,s in
                let r = s.width/2
                ctx.translateBy(x:r,y:r)
                let ticks = big ? 120 : (r<20 ? 8:32)
                for i in 0..<ticks {
                    var mark = Path()
                    let major = i%5 == 0
                    mark.move(to:CGPoint(x:0,y:-r*0.945))
                    mark.addLine(to:CGPoint(x:0,y:-r*(major ? 0.89:0.92)))
                    ctx.stroke(mark,with:.color(.sheet),lineWidth:major ? 1.6:0.8)
                    if r>14 && i%(big ? 5:2) == 0 {
                        var spoke = Path()
                        spoke.move(to:.zero)
                        spoke.addLine(to:CGPoint(x:0,y:-d/2))
                        ctx.stroke(spoke,with:.color(.sheet.opacity(0.31)),lineWidth:0.65)
                    }
                    ctx.rotate(by:.degrees(360/Double(ticks)))
                }
                for i in 1...4 where big || radar || i%2 == 0 {
                    let t = d*CGFloat(i)/8
                    ctx.stroke(Path(ellipseIn:CGRect(x:-t,y:-t,width:t*2,height:t*2)),with:.color(.sheet.opacity(i==4 ? 0.88:0.48)),lineWidth:i==4 ? 1:0.65)
                }
                if big {
                    for (i,name) in ["N","E","S","W"].enumerated() {
                        let a = Double(i)*Double.pi/2
                        ctx.draw(Text(name).font(type(15)).foregroundColor(i==0 ? .brass:.sheet),at:CGPoint(x:sin(a)*r*0.83,y:-cos(a)*r*0.83))
                    }
                }
            }
            let starting = sweep && !reduce
            let heading = route?.heading ?? 0
            let start = Self.startAngle(from:previousBearing,to:heading)
            if big, radar, let trace {
                // Keep the labels in the half of the dial opposite the route.
                let side: CGFloat = cos(heading * Route.radians) >= 0 ? 1 : -1
                let labels = trace.ringLabels
                ForEach(labels.indices,id:\.self) { i in
                    Text(labels[i]).font(type(11)).foregroundStyle(Color.sheet)
                        .fixedSize().padding(.horizontal,4).padding(.vertical,1)
                        .background(Capsule().fill(Color.ink))
                        .offset(y:side * d * CGFloat(i+1) / 8)
                }
            }
            Needle(angle:starting ? start : heading,onRim:detailed)
                .frame(width:compass,height:compass)
                .opacity(route?.heading == nil ? 0 : 1)
            if route?.heading == nil {
                Image(systemName:"antenna.radiowaves.left.and.right").font(.system(size:diameter*(big && home != nil ? 0.11:0.31),weight:.bold))
                    .foregroundStyle(Color.sheet).padding(diameter*0.055).background(Circle().fill(Color.ink))
            } else if let arc = trace {
                let line = arc.trim(from:0,to:starting ? 0 : 1)
                let dot: CGFloat = big ? 10 : 6
                ZStack {
                    line.stroke(Color.ink,style:StrokeStyle(lineWidth:big ? 6 : 3.6,lineCap:.round))
                    line.stroke(Color.brass,style:StrokeStyle(lineWidth:big ? 3.5 : 2,lineCap:.round))
                    Circle().fill(Color.sheet).frame(width:dot*0.78,height:dot*0.78)
                        .overlay(Circle().stroke(Color.ink,lineWidth:big ? 2:1))
                    Circle().fill(Color.coral).frame(width:dot,height:dot)
                        .overlay(Circle().strokeBorder(Color.sheet,lineWidth:big ? 2 : 1))
                        .overlay(Circle().stroke(Color.ink,lineWidth:big ? 1.5 : 1))
                        .offset(y: -arc.distance(d/2))
                }.frame(width:d,height:d).rotationEffect(.degrees(heading))
            }
        }.frame(width:diameter,height:diameter)
    }
}
