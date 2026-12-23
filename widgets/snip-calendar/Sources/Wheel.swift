import SwiftUI
extension Color {
    init(_ hex:Int){ self.init(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex&255)/255) }
}
let ink = Color(0x372416), pine = Color(0x204d39), cream = Color(0xffedc5), rust = Color(0xa03620)
let dyes = [Color(0x456873),Color(0x597432),Color(0xb44823),Color(0x92522b)]
struct Paper:View {
    var body:some View {
        LinearGradient(colors:[Color(0xf1d5a4),Color(0xd7aa73)],startPoint:.topLeading,endPoint:.bottomTrailing)
        .overlay(Canvas { g,s in
            var seed:UInt64 = 92
            func next()->CGFloat {seed = seed &* 1664525 &+ 1013904223;return CGFloat((seed >> 16) % 65536)/65536}
            var fibers = Path()
            for _ in 0..<Int(s.width*s.height/15) {
                let x = next()*s.width,y = next()*s.height
                fibers.move(to:.init(x:x,y:y))
                fibers.addLine(to:.init(x:x+next()*3,y:y+next()*2-1))
            }
            g.stroke(fibers,with:.color(ink.opacity(0.13)),lineWidth:0.65)
        }.clipped())
    }
}

func trackColor(_ index:Int)->Color {
    let palette = [0x006458,0x873f81,0xab3822,0x285692,0x667123,0x884625,0x54448e,0xb42155,0x006a87]
    if palette.indices.contains(index) {return Color(palette[index])}
    return Color(hue:(Double(index)*0.618034).truncatingRemainder(dividingBy:1),saturation:0.79,brightness:0.51)
}
struct SnipMotion {
    static let duration = 1.2
    var seconds:Double
    private func ramp(_ start:Double,_ length:Double)->Double {min(1,max(0,(seconds-start)/length))}
    var reach:Double { ramp(0,0.25) * (1-ramp(0.65,0.36)) }
    var closing:Double { ramp(0.25,0.15) * (1-ramp(0.43,0.22)) }
    var drop:Double { ramp(0.4,0.8) }
}
struct Ring {
    let index:Int
    let plant:Plant
    let radius:Double
    let badge:CGPoint
    let angle:Double?
    let done:Bool
    static func layout(_ plan:Plan,large:Bool)->[Ring] {
        let plants = plan.book.plants
        let jobs = plants.filter{plan.key($0) != nil}.count
        let step = 39/Double(max(1,plants.count))
        var slot = 0
        var positions:[UUID:Int] = [:]
        if large {
            var used = Set<Int>()
            // Give single-month plants first choice, then spread multi-month labels.
            for p in plants.sorted(by:{$0.times.count < $1.times.count}) {
                let windows = p.times.map{shift($0,plan.book.southern)}.sorted()
                let options = [0,1].flatMap { offset in windows.map{$0*2+offset} }
                let preferred = options.first ?? 0
                var slot = options.first(where:{!used.contains($0)}) ?? preferred
                if used.contains(slot) {
                    for d in 1...12 {
                        let left = (preferred+24-d)%24
                        let right = (preferred+d)%24
                        if !used.contains(left) {slot = left;break}
                        if !used.contains(right) {slot = right;break}
                    }
                }
                positions[p.id] = slot
                used.insert(slot)
                if used.count == 24 {used.removeAll()}
            }
        }
        return plants.enumerated().map { i,p in
            let radius = 109-(Double(i)+0.5)*step
            var angle:Double?
            if plan.key(p) != nil {
                angle = jobs == 1 ? -90 : -155+130*Double(slot)/Double(jobs-1)
                slot += 1
            }
            let position = positions[p.id] ?? 0
            let a = (Double(position-6)-0.5)*Double.pi/12
            return Ring(index:i,plant:p,radius:radius,badge:CGPoint(x:radius*cos(a),y:radius*sin(a)),angle:angle,done:plan.done(p))
        }
    }
}
struct Wheel:View {
    let plan:Plan
    var large = false
    var hovered:UUID?
    let cuts:[UUID]
    var sampleTime:Double? = nil
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        let active = reduced ? [] : cuts
        let rings = Ring.layout(plan,large:large)
        if let sampleTime {
            Illustration(plan:plan,rings:rings,large:large,hovered:hovered,cuts:active,seconds:sampleTime).aspectRatio(1,contentMode:.fit)
        } else {
            CutScene(plan:plan,rings:rings,large:large,hovered:hovered,cuts:active)
            .id(active.first).aspectRatio(1,contentMode:.fit)
        }
    }
}
struct CutScene:View {
    let plan:Plan
    let rings:[Ring]
    let large:Bool
    let hovered:UUID?
    let cuts:[UUID]
    @State private var seconds:Double = 0
    var body:some View {
        Illustration(plan:plan,rings:rings,large:large,hovered:hovered,cuts:cuts,seconds:seconds)
            .onAppear {
                if !cuts.isEmpty {
                    withAnimation(.linear(duration:SnipMotion.duration)){seconds = SnipMotion.duration}
                }
            }
    }
}
struct Illustration:View,Animatable {
    let plan:Plan
    let rings:[Ring]
    let large:Bool
    let hovered:UUID?
    let cuts:[UUID]
    var seconds:Double
    var animatableData:Double {get{seconds} set{seconds = newValue}}
    var body:some View {
        Canvas {g,s in
            let motion = SnipMotion(seconds:seconds)
            let closing = motion.closing
            let scale = min(s.width,s.height)/300
            g.translateBy(x:s.width/2,y:s.height/2)
            g.scaleBy(x:scale,y:scale)
            func point(_ degrees:Double,_ r:Double)->CGPoint {
                let a = degrees*Double.pi/180
                return CGPoint(x:cos(a)*r,y:sin(a)*r)
            }
            func disk(_ r:CGFloat,_ color:Color,_ y:CGFloat = 0){
                g.fill(Path(ellipseIn:CGRect(x:-r,y:y-r,width:r*2,height:r*2)),with:.color(color))
            }
            disk(145,ink,4)
            disk(144,cream)
            disk(140,Color(0xc89559))
            func arc(_ m:Int,_ r:CGFloat,_ w:CGFloat,_ color:Color){
                var p = Path()
                p.addArc(center:.zero,radius:r,startAngle:.degrees(Double(m*30-104)),endAngle:.degrees(Double(m*30-76)),clockwise:false)
                g.stroke(p,with:.color(color),lineWidth:w)
            }
            for i in 0..<12 {
                let m = shift(i,plan.book.southern)
                let season = ((m+1)%12)/3
                let strength = rings.filter{!$0.done && $0.plant.times.contains(m)}.count
                arc(i,large ? 125 : 117,large ? 27 : 45,dyes[season].opacity(large || strength > 0 ? 1 : 0.45))
                if large {
                    if i == plan.month {arc(i,125,27,ink);arc(i,139,4,cream)}
                    g.draw(Text(months[i]).font(.system(size:12,weight:.bold)).foregroundColor(cream),at:point(Double(i*30-90),125))
                } else if strength > 0 {
                    arc(i,117,min(43,15+CGFloat(strength)*10),i == plan.month ? rust : pine)
                }
            }
            let selected = rings.first{$0.plant.id == hovered}
            let ordered = rings.filter{$0.plant.id != hovered} + (selected.map{[$0]} ?? [])
            if large {
                let width = 39/Double(max(1,rings.count))
                for ring in ordered {
                    let focus = hovered == ring.plant.id
                    let color = trackColor(ring.index).opacity(selected == nil || focus ? 1 : 0.28)
                    for m in 0..<12 {
                        let on = ring.plant.times.contains(shift(m,plan.book.southern))
                        let weight = focus ? max(6,min(10,width)) : min(10,width*0.84)
                        arc(m,ring.radius,weight,on ? color : focus ? color.opacity(0.4) : cream.opacity(0.52))
                    }
                }
                for ring in ordered {
                    let focus = hovered == ring.plant.id
                    let center = ring.badge
                    let size:Double = focus ? 18 : 14
                    let rect = CGRect(x:center.x-size/2,y:center.y-size/2,width:size,height:size)
                    var badge = g
                    badge.opacity = selected == nil || focus ? 1 : 0.45
                    badge.stroke(Path(ellipseIn:rect),with:.color(cream),lineWidth:2)
                    badge.fill(Path(ellipseIn:rect),with:.color(trackColor(ring.index)))
                    badge.draw(Text(String(ring.index+1)).font(.system(size:focus ? 12 : 9,weight:.black).width(.condensed)).foregroundColor(.white),at:center)
                }
            }
            disk(large ? 68 : 94,Color(0xf1cc90))
            let unit = large ? 1.0 : 1.39
            g.scaleBy(x:unit,y:unit)
            let hub = g
            let target = rings.first{$0.plant.id == cuts.first && $0.done && $0.angle != nil}
            let jobs = rings.filter{$0.angle != nil}
            func twig(_ ring:Ring,falling:Bool){
                guard let angle = ring.angle else{return}
                var t = hub
                let cut = point(angle,54)
                let drop = falling ? motion.drop : 0
                t.translateBy(x:cut.x*(1-drop*0.55),y:cut.y+(62-cut.y)*pow(drop,1.45))
                t.rotate(by:.degrees(angle+drop*125))
                let thickness = min(1,6/Double(max(1,jobs.count)))
                t.scaleBy(x:1,y:thickness)
                func stem(_ a:CGPoint,_ b:CGPoint,_ width:Double){
                    var path = Path()
                    path.move(to:a);path.addLine(to:b)
                    t.stroke(path,with:.color(ink),style:StrokeStyle(lineWidth:width,lineCap:.round))
                    t.stroke(path,with:.color(Color(0xb66b32)),lineWidth:width*0.52)
                }
                if !falling {
                    stem(.zero,.init(x:10,y:0),5)
                    t.fill(Path(ellipseIn:CGRect(x:5,y:-4,width:8,height:8)),with:.color(trackColor(ring.index)))
                    if ring.done && (!cuts.contains(ring.plant.id) || (target?.plant.id == ring.plant.id && seconds >= 0.4)) {
                        t.fill(Path(ellipseIn:CGRect(x:-2,y:-2,width:4,height:4)),with:.color(cream))
                        return
                    }
                }
                t.opacity = min(1,(1-drop)*5)
                stem(.zero,.init(x:-16,y:0),3.8)
                stem(.init(x:-6,y:0),.init(x:-12,y:7),2.6)
                for sign in [-1.0,1.0] {
                    var leaf = Path()
                    let x = sign < 0 ? -13.0 : -7.0
                    leaf.move(to:.init(x:x,y:0))
                    leaf.addQuadCurve(to:.init(x:x-11,y:sign*10),control:.init(x:x-11,y:0))
                    leaf.addQuadCurve(to:.init(x:x,y:0),control:.init(x:x,y:sign*10))
                    t.stroke(leaf,with:.color(pine),lineWidth:1.6)
                    t.fill(leaf,with:.linearGradient(Gradient(colors:[Color(0xb5d658),pine]),startPoint:.init(x:x-10,y:sign*10),endPoint:.init(x:x,y:0)))
                }
            }
            for job in jobs {twig(job,falling:false)}
            let reach = target == nil ? 0 : motion.reach
            let angle = target?.angle ?? -90
            let aim = angle + 36
            let cut = point(angle,54)
            let tip = point(aim,34)
            let rest = jobs.isEmpty ? (large ? 0.9 : 1.32) : (large ? 0.74 : 0.86)
            let f = rest+(0.65-rest)*reach
            g.translateBy(x:(cut.x-tip.x)*reach,y:(jobs.isEmpty ? 0 : 11)*(1-reach)+(cut.y-tip.y)*reach)
            g.scaleBy(x:f,y:f)
            let restingAngle = jobs.isEmpty ? -39.0 : -15.0
            g.rotate(by:.degrees(restingAngle+(aim-restingAngle)*reach))
            func half(_ side:CGFloat){
                var h = g
                h.scaleBy(x:1,y:side)
                h.rotate(by:.degrees(-Double(closing)*21))
                func paint(_ path:Path,_ colors:[Color],_ from:CGPoint,_ to:CGPoint){
                    h.stroke(path,with:.color(ink),style:StrokeStyle(lineWidth:large ? 3 : 4,lineJoin:.round))
                    h.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:from,endPoint:to))
                }
                var handle = Path()
                handle.move(to:.init(x:2,y:1))
                handle.addCurve(to:.init(x:-58,y:-36),control1:.init(x:-18,y:-20),control2:.init(x:-37,y:-34))
                handle.addQuadCurve(to:.init(x:-57,y:-22),control:.init(x:-72,y:-31))
                handle.addQuadCurve(to:.init(x:-4,y:6),control:.init(x:-30,y:-18))
                handle.closeSubpath()
                paint(handle,[Color(0xff9456),Color(0xed4824),Color(0x8d2015)],.init(x:-35,y:-32),.init(x:-43,y:-17))
                var blade = Path()
                blade.move(to:.init(x:-13,y:-9))
                if side > 0 {
                    blade.addCurve(to:.init(x:61,y:26),control1:.init(x:30,y:-10),control2:.init(x:55,y:2))
                    blade.addQuadCurve(to:.init(x:1,y:9),control:.init(x:39,y:14))
                } else {
                    blade.addQuadCurve(to:.init(x:59,y:26),control:.init(x:37,y:-16))
                    blade.addQuadCurve(to:.init(x:-2,y:8),control:.init(x:32,y:7))
                }
                blade.closeSubpath()
                paint(blade,[Color(0x56615a),.white,Color(0xb9c5bf),.white],.init(x:24,y:-8),.init(x:19,y:14))
            }
            half(-1);half(1)
            disk(10,ink);disk(7,Color(0xffc353));disk(3,ink)
            if let target,seconds >= 0.4 {twig(target,falling:true)}
        }
    }
}
