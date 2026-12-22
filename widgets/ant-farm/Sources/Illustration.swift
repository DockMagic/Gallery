import SwiftUI

func ink(_ value: Int) -> Color {
    Color(red: Double(value >> 16)/255, green: Double((value >> 8)&255)/255, blue: Double(value&255)/255)
}

struct Grain {
    var state: UInt64 = 478
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1
        return Double(state >> 32) / 4294967296
    }
}

extension GraphicsContext {
    mutating func oval(_ x: Double,_ y: Double,_ a: Double,_ b: Double,_ color: Int,_ alpha: Double = 1) {
        fill(Path(ellipseIn: CGRect(x:x-a,y:y-b,width:a*2,height:b*2)),with:.color(ink(color).opacity(alpha)))
    }
    mutating func line(_ pts: [Pt], _ color: Int, _ width: Double, _ alpha: Double = 1) {
        var path = Path()
        path.addLines(pts)
        stroke(path,with:.color(ink(color).opacity(alpha)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
    mutating func patch(_ pts: [Pt],_ color: Int,_ alpha: Double = 1) {
        var path = Path()
        path.addLines(pts)
        path.closeSubpath()
        fill(path,with:.color(ink(color).opacity(alpha)))
    }
    mutating func wash(_ path: Path,_ colors:[Int],_ from: Pt,_ to: Pt) {
        fill(path,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:from,endPoint:to))
    }
}

struct Oak: View {
    let rim: Double
    var body: some View {
        Canvas { g,s in
            let w = Double(s.width), h = Double(s.height), r = rim
            let box = CGRect(origin:.zero,size:s)
            let outline = Path(roundedRect:box,cornerRadius:r*0.75)
            g.clip(to:outline)
            g.wash(outline,[0x522812,0xc47a3c,0x763417],.zero,p(0,h))
            for i in 0..<4 {
                var a = g
                a.translateBy(x:i == 1 || i == 2 ? w : 0,y:i >= 2 ? h : 0)
                a.rotate(by:.degrees(Double(i)*90))
                let d = i%2 == 0 ? w : h
                var edge = Path()
                edge.addLines([.zero,p(d,0),p(d-r,r),p(r,r)])
                edge.closeSubpath()
                a.clip(to:edge)
                a.wash(edge,[0x59301e,0xe5a863,0xb3642d,0x93421e,0xc47836,0x633013,0x341e13],p(0,0),p(0,r))
                if r > 6 {
                    for k in 1...13 {
                        let y = Double(k)*r/15
                        let pts = (0...45).map { j in
                            p(d*Double(j)/45,y+0.45*sin(Double(j)*0.86+y)+0.52*sin(Double(j)*0.4+y*0.33))
                        }
                        a.line(pts,k%3 == 0 ? 0xffd385 : 0x452012,0.5,0.45)
                    }
                }
                a.line([.zero,p(r,r)],0x382214,1,0.7)
            }
            g.stroke(outline,with:.color(ink(0x482414)),lineWidth:1.7)
            if r >= 4 {
                for i in 0...3 {
                    let x = i%2 == 0 ? r*0.61 : w-r*0.61
                    let y = i<2 ? r*0.61 : h-r*0.61
                    let b = r*0.255
                    g.oval(x,y+0.5,b+0.7,b+0.7,0x49230f)
                    g.wash(Path(ellipseIn:CGRect(x:x-b,y:y-b,width:b*2,height:b*2)),[0xffedb5,0xe2ab50,0x94602a],p(x,y-b),p(x,y+b))
                    if r > 6 { g.line([p(x-b*0.52,y+b*0.35),p(x+b*0.52,y-b*0.35)],0x573518,1.05) }
                }
            }
        }
    }
}

func leaf(_ g: inout GraphicsContext,_ foot: Pt,_ tip: Pt,_ width:Double,_ shade:Int) {
    let dx = tip.x-foot.x, dy = tip.y-foot.y
    let f = width/max(1,hypot(dx,dy))
    let mx = (foot.x+tip.x)*0.5, my = (foot.y+tip.y)*0.5
    var path = Path()
    path.move(to:foot)
    path.addQuadCurve(to:tip,control:p(mx+dy*f,my-dx*f))
    path.addQuadCurve(to:foot,control:p(mx-dy*f,my+dx*f))
    g.fill(path,with:.color(ink(shade)))
    if width>4 { g.line([foot,p(mx+dx*0.16,my+dy*0.16)],0xffeda0,0.7,0.5) }
}

func garden(_ g: inout GraphicsContext,_ rng: inout Grain) {
    g.wash(Path(CGRect(x:0,y:0,width:500,height:90)),[0x85c5c3,0xcde4c8,0xffedb4],.zero,p(0,80))
    g.oval(362,32,23,23,0xffed9c,0.38)
    g.oval(362,32,18,18,0xffefae)
    for (x,y) in [(96.0,22.0),(286.0,34.0),(420.0,16.0)] {
        g.oval(x,y,28,2.6,0xfff9e1,0.68)
        g.oval(x-6,y-3,11,5,0xfff9e1,0.68)
        g.oval(x+6,y-2,8,4,0xfff9e1,0.68)
    }
    for i in 0...2 {
        var pts = [p(0,88)]
        for j in 0...100 {
            let x = Double(j)*5, k = Double(i)
            let y = 48+k*10+7*sin(x/39+k*2)+4*cos(x/24-k)+rng.next()*2
            pts.append(p(x,y))
        }
        pts.append(p(500,88))
        g.patch(pts,[0x90b6a0,0x78a077,0x587f4d][i])
    }
    for j in 0..<112 {
        let x = Double(j)*4.6
        if abs(x-215)<36 { continue }
        let height = rng.next()*12+5
        leaf(&g,p(x,78),p(x+12*rng.next()-6,76-height),rng.next()*5+2,[0x536e30,0x97a442,0xb8bc55,0x7f973e][j%4])
    }
    for (x,height,lean) in [(15.0,56.0,12.0),(55,31,-8),(141,24,5),(312,26,6),(458,54,-15),(484,35,6)] {
        let stem = p(x,77), top = p(x+lean,77-height)
        g.line([stem,top],0x30552c,1.8)
        for j in 0...3 {
            let t = 0.2+Double(j)*0.2
            let root = p(x+lean*t,77-height*t)
            let side = j%2 == 0 ? 1.0 : -1.0
            leaf(&g,root,p(root.x+side*height*0.38,root.y-height*0.27),height*0.17,j%2 == 0 ? 0x37622e : 0x517e37)
        }
        leaf(&g,top,p(top.x+lean*0.48,top.y-height*0.23),6,0x396932)
    }
    for (x,y) in [(71.0,41.0),(116,55),(414,47),(472,31)] {
        g.line([p(x+4,79),p(x+3,y+13),p(x,y)],0x506832,1.6)
        leaf(&g,p(x+3,y+19),p(x-9,y+10),5,0x567928)
        for k in 0...7 {
            let a = Double(k)*Double.pi/4
            leaf(&g,p(x,y),p(x+cos(a)*8,y+sin(a)*8),4.8,0xfff8d9)
        }
        g.oval(x,y,3.6,3.6,0xb26020)
        g.oval(x,y-0.6,3,3,0xfac345)
    }
}

struct Landscape: View, Equatable {
    let level: Int
    let load: Int
    var body: some View {
        Canvas { g,size in
            g.scaleBy(x:size.width/500,y:size.height/300)
            earth(&g,level,Double(load)/2)
        }
    }
}

func earth(_ g: inout GraphicsContext,_ level: Int,_ load: Double) {
    var rng = Grain(state: UInt64(level)+15)
    let surface = level == 0
    if surface { garden(&g,&rng) }
    let base = surface ? 76.0 : -12
    for i in 0...4 {
        var pts = [p(0,301)]
        let depth = Double(i)
        for j in 0...125 {
            let x = Double(j)*4
            let t = x/41+depth*1.7
            let undulation = (sin(t)+0.4*cos(t*2.3))*(i == 0 ? 2 : 10)
            pts.append(p(x,base+depth*(surface ? 49 : 65)+undulation+rng.next()*3))
        }
        pts.append(p(500,301))
        g.patch(pts,[0xb86532,0xa6512d,0x914226,0x7c3826,0x682e20][i])
        g.line(pts,i == 0 ? 0x633417 : 0x602312,i == 0 ? 4 : 2,0.5)
    }
    for i in 0..<1700 {
        let x = rng.next()*500, y = base+5+rng.next()*(295-base)
        let r = 0.3+rng.next()*1.18
        g.oval(x,y,r*1.3,r,i%3 == 0 ? 0x45190f : 0xffbc69,rng.next()*0.4)
    }
    for i in 0..<64 {
        let x = rng.next()*500, y = base+11+rng.next()*(289-base)
        let r = rng.next()*5+2
        g.oval(x,y+1,r+0.7,r*0.7,0x52251c,0.55)
        g.patch([p(x-r,y+1),p(x-r*0.6,y-r*0.56),p(x+r*0.2,y-r*0.7),p(x+r,y),p(x+r*0.5,y+r*0.57),p(x-r*0.5,y+r*0.56)],i%2 == 0 ? 0xb47651 : 0x81452d)
        g.line([p(x-r*0.7,y-r*0.35),p(x,y-r*0.65)],0xffce92,0.9,0.6)
    }
    if surface {
        for x in [24.0,72,138,306,421,462,487] {
            var root = p(x,78)
            for i in 0..<7 {
                let next = p(Double(root.x)+rng.next()*16-8,Double(root.y)+5+rng.next()*7)
                g.line([root,next],0xffce82,2.2-Double(i)*0.28,0.7)
                let shift = i%2 == 0 ? 1.0 : -1
                g.line([root,p(root.x+shift*9,root.y+6),p(root.x+shift*11,root.y+12)],0xffce82,0.8,0.65)
                root = next
            }
        }
        let height = 10 + min(24,load*3.3)
        for i in 0...1 {
            let sign = i == 0 ? -1.0 : 1.0
            let center = 215 + sign*14
            let left = center-sign*9, right = center+sign*(height+8)
            g.patch([p(left,81),p(left,69),p(center,78-height),p(right,79)],0xbe7136)
            for j in 0..<Int(height*4) {
                let t = rng.next()
                let x = center+sign*t*(height+6)
                let y = 78-height*(1-t)*rng.next()
                g.oval(x,y,2.8,2.1,[0xd68a41,0xa35a2a,0xedab55][j%3])
            }
        }
    }
}

func passages(_ g: inout GraphicsContext,_ nest: Nest) {
    let paths = nest.tunnels.map { $0.0.path($0.1) }
    for (offset,dy,color) in [(3.5,1.5,0xe89b52),(3,0,0x522515),(1,1,0x8e4823),(0,2,0xc9843d),(-1.3,3.3,0xefad5c),(-3,4,0xf7c67a)] {
        var layer = g
        layer.translateBy(x:0,y:dy)
        for path in paths {
            layer.stroke(path,with:.color(ink(color)),style:StrokeStyle(lineWidth:21+2*offset,lineCap:.round,lineJoin:.round))
        }
        for room in nest.rooms { layer.fill(room.shape(offset),with:.color(ink(color))) }
    }
    var rng = Grain()
    for (trail,reach) in nest.tunnels {
        for i in stride(from:0.0,to:trail.length*reach,by:3.5) {
            let point = trail.at(i)
            g.oval(Double(point.x)+14*rng.next()-7,Double(point.y)+14*rng.next()-4,0.9,0.65,0xb66b29,0.43)
        }
    }
    if nest.level == 0 {
        // Store grain in small rows to the queen's right. Older chambers
        // continue to record the exact total once this foreground pile fills.
        for i in 0..<min(18,nest.stores) {
            let row = i/5
            crumb(&g,p(263+Double(i%5)*6+Double(row)*2,243-Double(row)*5),3.5)
        }
        let clutch = min(12,3+(nest.total-3)*2+nest.stores/2)
        for i in 0..<clutch {
            let row = i/4
            let x = 218+Double(i%4)*7+Double(row)*3
            let y = 242-Double(row)*5+sin(Double(i))
            g.oval(x,y,4.1,3.3,0xa76531)
            g.oval(x,y-0.5,3.5,2.7,0xfff9dd)
        }
    }
}

func crumb(_ g: inout GraphicsContext,_ point:Pt,_ r:Double) {
    let x = point.x, y = point.y
    g.oval(x,y,r+0.55,r+0.55,0x814514)
    g.patch([p(x-r,y),p(x-r*0.4,y-r),p(x+r*0.8,y-r*0.67),p(x+r,y+r*0.55),p(x-r*0.4,y+r)],0xffb214)
    g.oval(x-r*0.26,y-r*0.34,r*0.42,r*0.33,0xfff197)
}

func ant(_ context: GraphicsContext,_ pos: Pt,_ heading: Double,_ scale: Double,_ phase: Double, queen: Bool = false, food: Bool = false, soil: Bool = false, color:Int = 0x241511) {
    var g = context
    g.translateBy(x:pos.x,y:pos.y)
    g.rotate(by:.radians(heading))
    g.scaleBy(x:scale,y:scale)
    for side in [-1.0,1] {
        for j in -1...1 {
            let k = Double(j)
            let shift = cos(phase+Double(j)*Double.pi)*side*1.28
            g.line([p(k*1.5,0),p(k*3.3+shift,side*3.3),p(k*5+shift-1.2,side*5.2)],color,0.98)
        }
        g.line([p(5,side*0.8),p(6.7,side*3.15),p(9+0.4*cos(phase*0.3),side*3.7)],color,0.9)
    }
    let belly = queen ? 5.8 : 3.35
    g.oval(-3.4-belly*0.54,0,belly,belly*0.79,color)
    g.oval(-2,0,1.6,1.1,color)
    g.oval(0,0,2.55,1.95,color)
    g.oval(4.45,0,2.5,2.4,color)
    g.oval(-4.8,-1.25,1.4,0.6,0xf2b472,0.46)
    if queen {
        for x in [-9.0,-6] {
            var stripe = Path()
            stripe.move(to:p(x,-3.6))
            stripe.addQuadCurve(to:p(x,3.6),control:p(x-1.8,0))
            g.stroke(stripe,with:.color(ink(0xe6a33a)),lineWidth:1.15)
        }
    }
    if food { crumb(&g,p(10.7,0),4.5) }
    if soil {
        g.oval(9,0,3.3,3.1,0x63301a)
        g.oval(9,-0.5,2.7,2.6,0xb3692f)
    }
}

func walker(_ g: GraphicsContext,_ trail: Trail,_ distance: Double,_ scale: Double,_ phase: Double,_ forward:Bool,_ lane:Double = 0,food:Bool = false,soil:Bool = false) {
    let a = trail.at(distance-4), b = trail.at(distance+4)
    let angle: Double = atan2(b.y-a.y,b.x-a.x)
    var pos = trail.at(distance)
    pos.x -= sin(angle)*lane
    pos.y += cos(angle)*lane
    ant(g,pos,angle+(forward ? 0 : .pi),scale,phase,food:food,soil:soil)
}

func burst(_ elapsed: Double) -> Double {
    guard elapsed >= 0, elapsed < 2.8 else { return 0 }
    return min(1,elapsed*2.6)*pow(1-elapsed/2.8,2)
}

func activity(_ g: inout GraphicsContext,_ nest: Nest,_ time:Double,_ knock:Double,_ spot:Pt,_ trips:[Double],_ t: Double) {
    let alarm = time-knock
    let jump = burst(alarm)
    for (i, segment) in nest.tunnels.enumerated() {
        let (trail,amount) = segment
        let length = trail.length*amount
        let vertical = i == 0
        let atQueen = nest.level == 0 && vertical
        let entrance = vertical ? (atQueen ? 9.0 : 21.0) : 21.0
        let end = length - (atQueen ? 31 : 10)
        let working = nest.active != nil && i == nest.tunnels.count-1
        let span = end - entrance - (working ? 14 : 0)
        if span < 19 { continue }
        let n = max(1,Int((span+15)/40))
        let spacing = min(31.0,span/Double(n+1))
        let travel = span - Double(n-1)*spacing
        let pace = 10+Double(i%3)*1.3
        // The moving excavation face must not change the clock period.
        let leg = amount < 1 ? 4.8 : travel/pace
        let phase = ((t+Double(i)*8.3)/leg).truncatingRemainder(dividingBy:2)
        let outward = phase < 1
        let along = travel*(outward ? phase : 2-phase)
        if atQueen && phase*leg < 0.65 && jump == 0 && trips.isEmpty {
            let f = phase*leg/0.65
            let load = Double(nest.total-3)+nest.progress
            let rise = min(24,load*3.3)
            let x = 215-19*f
            let y = 64+(5-rise)*f-54*f*(1-f)
            g.oval(x,y,3.25,3.1,0x713717)
            g.oval(x,y-0.5,2.65,2.45,0xcb7534)
        }
        // A file of workers shares a pace and stays separated through bends.
        for j in 0..<n {
            let sign = (i+j)%2 == 0 ? 1.0 : -1
            let step = Double(j)*spacing
            let normal = entrance+along+step
            let distance = min(end,max(entrance,normal + sign*jump*(28+Double(j)*6)))
            let lane = 1.1*sin(t+step)+jump*sign*4
            let dir = jump>0.12 && alarm<0.38 ? sign>0 : outward
            var worker = g
            if atQueen {
                for start in trips {
                    let rate = max(0,(time-start-0.9)/(Colony.journey-0.9))
                    let gap = abs(distance-rate*(length-28))
                    worker.opacity *= min(1,max(0,(gap-16)/9))
                }
            }
            walker(worker,trail,distance,0.98,t*13+step,dir,lane,soil:!outward && j == 0 && vertical && trips.isEmpty)
        }
    }
    if let (trail,f) = nest.active, f*trail.length > 9 {
        let end = trail.length*f
        walker(g,trail,max(0,end-5+sin(t*5)*1.5-35*jump),1.0,t*16,jump<0.1)
        let tip = trail.at(end)
        for i in 0..<4 {
            let a = t*4+Double(i)*1.56
            g.oval(tip.x+cos(a)*6,tip.y+sin(a)*4,1.55,1.25,0x9e5628)
        }
    }
    if nest.level == 0 {
        ant(g,p(253,221+sin(t)*0.9),0.06*sin(t),1.86,t*1.8,queen:true)
        for start in trips {
            let age = time-start
            if age < 0 || age >= Colony.journey { continue }
            let rate = max(0,(age-0.9)/(Colony.journey-0.9))
            let trail = Nest.trunk
            let distance = max(0,rate*(trail.length-28) - 14*jump*(1-rate))
            walker(g,trail,distance,1.07,t*15,true,0,food:age>=0.9 && rate<0.92)
            if rate>=0.92 {
                let tip = trail.at(distance+11)
                let t = (rate-0.92)/0.08
                crumb(&g,p(Double(tip.x)*(1-t)+274*t,Double(tip.y)*(1-t)+239*t),4.5)
            }
            if age < 0.9 { crumb(&g,p(211,7+64*pow(age/0.9,2)),5.2) }
        }
    }
    if alarm>=0 && alarm<0.8 {
        for delay in [0.0,0.15] where alarm>=delay {
            let r = (alarm-delay)*78
            g.stroke(Path(ellipseIn:CGRect(x:spot.x-r,y:spot.y-r,width:r*2,height:r*2)),with:.color(.white.opacity((0.8-alarm)*0.86)),lineWidth:2)
        }
    }
}
