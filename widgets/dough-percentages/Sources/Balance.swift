import SwiftUI

let pine = Color(red:0.055,green:0.235,blue:0.215)
let paper = Color(red:1,green:0.947,blue:0.826)
let ink = Color(red:0.23,green:0.145,blue:0.09)
let gold = Color(red:1,green:0.78,blue:0.39)
let rust = Color(red:0.62,green:0.21,blue:0.085)

struct Linen:View {
    var dark = true
    var body:some View {
        Canvas { c,s in
            let r = CGRect(origin:.zero,size:s)
            c.fill(Path(r),with:.linearGradient(Gradient(colors:dark ? [pine,Color(red:0.022,green:0.136,blue:0.14)] : [paper,Color(red:0.94,green:0.86,blue:0.72)]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            var weave = Path()
            for x in stride(from:1.0,to:s.width,by:3){ weave.addRect(CGRect(x:x,y:0,width:0.7,height:s.height)) }
            for y in stride(from:1.0,to:s.height,by:3){ weave.addRect(CGRect(x:0,y:y,width:s.width,height:0.7)) }
            c.fill(weave,with:.color(dark ? .white.opacity(0.055) : ink.opacity(0.055)))
        }
    }
}

struct ScaleDrawing:View, Animatable {
    var tilt:Double, flour:Double, water:Double
    var animatableData:AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(tilt,.init(flour,water)) }
        set { tilt = newValue.first; flour = newValue.second.first; water = newValue.second.second }
    }
    var body:some View {
        Canvas { g,s in
            let tilt = min(14,max(-14,self.tilt))
            let k = min(s.width/160,s.height/108)
            g.translateBy(x:(s.width-160*k)/2,y:(s.height-108*k)/2)
            g.scaleBy(x:k,y:k)
            let brass = [rust,gold,paper,gold,rust]
            func paint(_ p:Path,_ colors:[Color],_ horizontal:Bool = false) {
                let r = p.boundingRect
                g.fill(p,with:.linearGradient(Gradient(colors:colors),startPoint:r.origin,endPoint:CGPoint(x:horizontal ? r.maxX:r.minX,y:horizontal ? r.minY:r.maxY)))
            }
            func bar(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ vertical:Bool = false){
                paint(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:min(3,h/2)),brass,vertical)
            }
            func poly(_ points:[CGPoint])->Path { Path { p in p.addLines(points); p.closeSubpath() } }
            paint(Path(ellipseIn:CGRect(x:38,y:96,width:84,height:10)),[.black.opacity(0.5),.clear])
            paint(poly([.init(x:75,y:56),.init(x:85,y:56),.init(x:94,y:95),.init(x:66,y:95)]),brass,true)
            bar(54,94,52,8)
            bar(61,89,38,6)
            bar(78,25,4,40,true)
            paint(Path(ellipseIn:CGRect(x:75,y:20,width:10,height:11)),brass,true)
            paint(poly([.init(x:23,y:69-tilt),.init(x:137,y:69+tilt),.init(x:137,y:77+tilt),.init(x:23,y:77-tilt)]),[gold,paper,gold,rust])
            for i in [0,1] {
                let x:Double = i == 0 ? 28:132
                let y = 59 + (i == 0 ? -tilt:tilt)
                bar(x-4,y+4,8,12,true)
                bar(x-25,y,50,7)
                bar(x-19,y+6,38,3)
                var p = Path()
                if i == 0 {
                    p.addLines([.init(x:9,y:y-42),.init(x:47,y:y-42),.init(x:41,y:y-36)])
                    p.addCurve(to:.init(x:47,y:y),control1:.init(x:50,y:y-29),control2:.init(x:52,y:y-6))
                    p.addLine(to:.init(x:9,y:y))
                    p.addCurve(to:.init(x:15,y:y-36),control1:.init(x:4,y:y-6),control2:.init(x:6,y:y-29))
                    p.closeSubpath()
                } else {
                    let loop = Path(ellipseIn:CGRect(x:135,y:y-31,width:17,height:23))
                    g.stroke(loop,with:.color(paper),lineWidth:4)
                    p.move(to:.init(x:115,y:y-28))
                    p.addLines([.init(x:115,y:y-28),.init(x:108,y:y-40),.init(x:140,y:y-40),.init(x:143,y:y-26),.init(x:143,y:y-5),.init(x:139,y:y),.init(x:116,y:y),.init(x:112,y:y-5),.init(x:112,y:y-24)]); p.closeSubpath()
                }
                paint(p,i == 0 ? [.black,ink,Color(red:0.38,green:0.22,blue:0.12),ink,.black]:[pine,.gray,pine],true)
                g.drawLayer { a in
                    a.clip(to:p)
                    let h = (i == 0 ? 35.0:40.0)*min(1,i == 0 ? flour:water)
                    a.fill(Path(CGRect(x:x-25,y:y-h,width:50,height:h)),with:.linearGradient(Gradient(colors:i == 0 ? [gold,paper,.white,paper,gold]:[pine,.cyan,.white,.cyan,pine]),startPoint:.init(x:x-22,y:y),endPoint:.init(x:x+17,y:y)))
                    if i == 0 && h > 0 {
                        a.fill(Path(CGRect(x:4,y:y-h,width:48,height:min(h,max(2,0.9/k)))),with:.color(.white))
                    }
                }
                g.stroke(p,with:.color(i == 0 ? gold:paper),lineWidth:1.6)
                if i == 0 {
                    bar(12,y-38,32,2.5)
                    if k > 0.38 && flour > 0.28 {
                        for j in 0...1 {
                            for d in [-1.0,1] {
                                let yy = y-2-Double(j)*3.3
                                g.fill(poly([.init(x:28,y:yy),.init(x:28+4*d,y:yy-2),.init(x:28+5*d,y:yy-5),.init(x:28,y:yy-3)]),with:.color(rust))
                            }
                        }
                    }
                } else { bar(108,y-42,33,4) }
            }
            paint(Path(ellipseIn:CGRect(x:69,y:62,width:22,height:22)),brass,true)
            g.fill(Path(ellipseIn:CGRect(x:74,y:67,width:12,height:12)),with:.color(ink))
            g.fill(Path(ellipseIn:CGRect(x:77,y:70,width:6,height:6)),with:.color(gold))
        }
    }
}

struct ScaleReading:Equatable {
    var id:UUID?
    var flour = 0.0, water = 0.0, total = 0.0
    var rest = -8.0
    var sack:Double { total > 0 ? flour/total:0 }
    var jug:Double { total > 0 ? water/total:0 }

    init(_ recipe:Recipe?) {
        guard let r = recipe else { return }
        id = r.id
        if let mix = r.mix {
            flour = mix.flour
            water = mix.water
            total = mix.total
            rest = 0
            return
        }
        // No target exists for an unfinished percentage. Count unresolved fields,
        // and draw only the proportions already entered.
        let n = amount(r.count) ?? 0
        var missing = n < 1 || n.rounded() != n ? 1 : 0
        if (amount(r.weight,max:100000) ?? 0) < 1 { missing += 1 }
        let strength = amount(r.strength) ?? 0
        if strength == 0 { missing += 1 }
        let parts = r.ratios.map{ amount($0) }
        missing += parts.filter{ $0 == nil }.count
        var seen = Set<String>()
        for name in r.names where name.isEmpty || !seen.insert(name.lowercased()).inserted { missing += 1 }
        let magnitude = 4 + 10 * Double(missing) / (Double(missing)+2)
        rest = parts[1] == nil ? -magnitude:magnitude
        guard let added = parts[1] else { return }
        let starter = parts[3] ?? 0
        let dry = strength > 0 ? starter/(1+strength/100):0
        flour = 100+dry
        water = added + dry*strength/100
        total = parts.compactMap{$0}.reduce(0,+)
    }

    // Positive screen Y lowers the jug. Compare net changes in grams, including starter.
    func deflection(from old:ScaleReading?) -> Double {
        guard rest == 0 else { return rest }
        let previous = old?.id == id ? old:nil
        let delta = (water - (previous?.water ?? 0)) - (flour - (previous?.flour ?? 0))
        guard abs(delta) > 0.0000001 else { return 0 }
        let fraction = abs(delta)/max(total,previous?.total ?? 0)
        return (delta > 0 ? 14.0:-14.0) * pow(fraction,0.23)
    }
}

struct Balance:View {
    let reading:ScaleReading
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var previous:ScaleReading?
    @State private var swing = 0.0
    var body:some View {
        ScaleDrawing(tilt:reduce ? reading.rest:reading.rest+swing,flour:reading.sack,water:reading.jug)
            .animation(reduce ? nil:.easeInOut(duration:0.32),value:reading)
            .task(id:reading) {
                let angle = reading.deflection(from:previous)
                let first = previous == nil
                if reading.rest == 0 || reading.id == nil || previous?.id != reading.id {
                    previous = reading.rest == 0 ? reading:ScaleReading(nil)
                }
                guard !reduce, !first, reading.rest == 0, angle != 0 else {
                    swing = 0
                    return
                }
                withAnimation(.easeOut(duration:0.16)) { swing = angle }
                do { try await Task.sleep(for:.milliseconds(165)) } catch { return }
                withAnimation(.interpolatingSpring(stiffness:190,damping:12)) { swing = 0 }
            }
    }
}

struct MiniJug:View {
    let level:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        ZStack(alignment:.topLeading) {
            Capsule().strokeBorder(paper,lineWidth:1.3).frame(width:5,height:6).offset(x:4.5,y:2)
            RoundedRectangle(cornerRadius:1.6).fill(paper.gradient).frame(width:7,height:8)
                .overlay(alignment:.bottom){
                    Rectangle().fill(Color.cyan.gradient).frame(height:8*level)
                }.clipShape(RoundedRectangle(cornerRadius:1.6)).offset(y:1.5)
            Capsule().fill(gold).frame(width:8,height:2)
        }.animation(reduce ? nil:.easeInOut(duration:0.3),value:level)
    }
}
