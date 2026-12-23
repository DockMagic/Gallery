import SwiftUI

struct Route {
    let distance:Double
    let climb:Double
    let boundaries:[Double]
    let heights:[Double]
    let phase:Double
    var count:Int { boundaries.count-1 }

    init(_ legs:[Leg]) {
        let d = legs.map { $0.distance ?? 0 }
        let h = legs.map { $0.rise ?? 0 }
        distance = d.reduce(0,+)
        climb = h.reduce(0,+)
        func fractions(_ values:[Double],_ total:Double,_ spread:Bool)->[Double] {
            var sum = 0.0
            return [0] + values.enumerated().map { i,value in
                sum += value
                if total > 0 { return sum/total }
                return spread ? Double(i+1)/Double(values.count) : 0
            }
        }
        boundaries = fractions(d,distance,true)
        heights = fractions(h,climb,false)
        phase = d.enumerated().reduce(Double(legs.count)*0.69) { sum,item in
            sum + log1p(item.element) * (item.offset.isMultiple(of:2) ? 1.7 : -1.3)
        }
    }

    // Split the winding line by measured length in the actual map rectangle.
    func segments(_ size:CGSize,large:Bool)->[[CGPoint]] {
        guard count > 0 else { return [] }
        let start = large ? 0.84 : 0.63
        let end = large ? 0.31 : 0.47
        var points:[CGPoint] = []
        var lengths = [0.0]
        var length = 0.0
        for i in 0...160 {
            let t = Double(i)/160
            let angle = t*Double.pi
            let wiggle = sin(angle)*(sin(4*angle+phase)+0.28*sin(7*angle-phase))
            let y = start + (end-start)*t + (large ? 0.21:0.155)*wiggle
            let p = CGPoint(x:size.width*(0.10+(large ? 0.69:0.70)*t),y:size.height*y)
            if let prev = points.last {
                length += hypot(p.x-prev.x,p.y-prev.y)
                lengths.append(length)
            }
            points.append(p)
        }
        var result:[[CGPoint]] = []
        var cursor = 1
        var last = points[0]
        for fraction in boundaries.dropFirst() {
            let target = fraction*length
            var part = [last]
            while cursor < points.count-1 && lengths[cursor] < target {
                part.append(points[cursor])
                cursor += 1
            }
            let span = lengths[cursor]-lengths[cursor-1]
            let t = span > 0 ? (target-lengths[cursor-1])/span : 0
            let a = points[cursor-1], b = points[cursor]
            last = CGPoint(x:a.x+(b.x-a.x)*t,y:a.y+(b.y-a.y)*t)
            part.append(last)
            result.append(part)
        }
        return result
    }

    var traceTime:Double { min(1.9,0.48+Double(count)*0.16) }
    var beat:Double { min(0.095,0.55/Double(max(1,count))) }
    var duration:Double { traceTime + beat*Double(max(0,count-1)) + 0.32 }
    func finish(_ i:Int)->Double {
        traceTime*(0.75*boundaries[i+1]+0.25*Double(i+1)/Double(count)) + Double(i)*beat
    }
    func progress(_ i:Int,at time:Double)->Double {
        let start = i == 0 ? 0 : finish(i-1)+beat
        return min(1,max(0,(time-start)/(finish(i)-start)))
    }

    func profile(_ ctx:inout GraphicsContext,_ size:CGSize,strip:Bool) {
        guard count > 0 else { return }
        let base = size.height*(strip ? 0.88:0.98)
        let height = size.height*(strip ? 0.75:0.26)
        let points = zip(boundaries,heights).map { CGPoint(x:$0*size.width,y:base-height*$1) }
        var ridge = Path()
        ridge.addLines(points)
        var area = ridge
        area.addLine(to:CGPoint(x:size.width,y:size.height))
        area.addLine(to:CGPoint(x:0,y:size.height))
        ctx.fill(area,with:.color(Color(red:0.62,green:0.75,blue:0.53)))
        ctx.stroke(ridge,with:.color(paper),lineWidth:strip ? 5:3.5)
        ctx.stroke(ridge,with:.color(pine),lineWidth:strip ? 2:1.35)
        if strip {
            for p in points.dropFirst().dropLast() {
                var guide = Path()
                guide.move(to:CGPoint(x:p.x,y:0))
                guide.addLine(to:CGPoint(x:p.x,y:size.height))
                ctx.stroke(guide,with:.color(pine.opacity(0.55)),style:StrokeStyle(lineWidth:1,dash:[3,2]))
                let dot = Path(ellipseIn:CGRect(x:p.x-3,y:p.y-3,width:6,height:6))
                ctx.fill(dot,with:.color(rust))
                ctx.stroke(dot,with:.color(paper),lineWidth:1)
            }
        }
    }
}

struct Profile:View {
    let legs:[Leg]
    var body:some View {
        let route = Route(legs)
        VStack(spacing:3) {
            HStack {
                Text("Cumulative climb").bold()
                Spacer()
                if legs.contains(where:{$0.minutes == nil}) {
                    Text("Complete each leg for totals")
                } else {
                    Text(route.climb.formatted(.number.precision(.fractionLength(0...2)))+" m   ·   "+route.distance.formatted(.number.precision(.fractionLength(0...2)))+" km").bold()
                }
            }.font(.system(size:12)).monospacedDigit()
            Canvas { ctx,size in route.profile(&ctx,size,strip:true) }
                .background(.white.opacity(0.35)).border(ochre.opacity(0.5))
        }.frame(height:59)
    }
}
