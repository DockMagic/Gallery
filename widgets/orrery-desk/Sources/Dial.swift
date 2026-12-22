import SwiftUI
import DockMagicKit

struct Dial {
    let tilt: Double // 0 is overhead, 1 is oblique
    var ratio: Double { 1 - tilt*0.32 }
    var center: CGPoint { CGPoint(x:220,y:220-20*tilt) }
    var axle: CGPoint { center.shift(0,-6*tilt) }
    func orbit(_ i: Int) -> Double { [37.0,55,75,95,120,146,169,190][i] * (1 - 0.05*tilt) }
    func point(_ i: Int,_ day: Double) -> CGPoint {
        axle.polar(-Planet.all[i].at(day).longitude,orbit(i),ratio)
    }
    func hit(_ p: CGPoint,_ day: Double) -> Int? {
        let candidates = Planet.all.indices.map { ($0, point($0,day).distance(p)) }
        guard let nearest = candidates.min(by:{ $0.1 < $1.1 }),
              nearest.1 <= max(14,Planet.all[nearest.0].size+5) else { return nil }
        return nearest.0
    }
}

struct Plate: View, Animatable {
    var tilt: Double
    var animatableData: Double {
        get { tilt }
        set { tilt = newValue }
    }
    var body: some View {
        Canvas { g,_ in
            let dial = Dial(tilt:tilt)
            let p = dial.center, ratio = dial.ratio
            if tilt > 0 {
                for dx in [-124.0,124] {
                    let base = p.shift(dx,ratio*161+60*tilt)
                    g.fill(base.circle(22,0.39),with:alloy(base,22))
                    g.bar(base,base.shift(0,-48*tilt),24)
                    g.fill(base.shift(0,-4).circle(18,0.32),with:alloy(base,18))
                }
                let side = GraphicsContext.Shading.linearGradient(Gradient(colors:[0x190904,0x8a4829,0x33140c,0x4c2012,0x743820,0x180806].map{ink($0)}),
                    startPoint:p.shift(-213,0),endPoint:p.shift(213,0))
                for (dy,r) in [(34.0,212.0),(29,209),(24,209),(21,208),(9,213)] {
                    let foot = p.shift(0,dy*tilt)
                    g.fill(foot.circle(r,ratio),with:dy == 29 || dy == 21 ? side:alloy(foot,r))
                    g.stroke(foot.circle(r,ratio),with:.color(ink(0x2a1207)),lineWidth:1)
                }
            }
            g.fill(p.circle(214,ratio),with:alloy(p,214))
            for (r,w,c) in [(213.0,1.0,ivory),(210,1.4,ink(0x633310)),(208,0.7,gold),(204,1.8,ink(0x3a210c))] {
                g.stroke(p.circle(r,ratio),with:.color(c),lineWidth:w)
            }
            g.fill(p.circle(203,ratio),with:glow(p.shift(-22,-45),244,[ink(0x234749),ink(0x0d3035),ink(0x07191f),ink(0x020a0c)]))
            for n in 0..<180 {
                let a = Double(n)*turn/180
                let major = n%5 == 0
                g.line(p.polar(a,201,ratio),p.polar(a,major ? 194:198,ratio),major ? 1.3:0.75,gold.opacity(major ? 0.88:0.53))
                if n%15 == 0 { g.stud(p.polar(a,207,ratio),2.7,slot:a+0.8) }
            }
            for n in 1...136 {
                let k = Double(n)
                let v = p.polar(k*2.4,39+sqrt(k/136)*150,ratio)
                if n%11 == 0 { g.star(v,3.1,ivory.opacity(0.79)) }
                else { g.fill(v.circle(n%5 == 0 ? 0.95:0.57),with:.color(ivory.opacity(0.29+0.22*sin(k)))) }
            }
            for i in Planet.all.indices {
                let r = dial.orbit(i)
                g.stroke(p.shift(0,0.9).circle(r,ratio),with:.color(.black.opacity(0.71)),lineWidth:1)
                g.stroke(p.circle(r,ratio),with:.color(gold.opacity(0.54)),lineWidth:0.86)
            }
        }
        .shadow(color:.black.opacity(0.68),radius:5,y:4)
    }
}

struct Assembly: View, Animatable {
    var day: Double
    var tilt: Double
    var selected: Int
    var animatableData: AnimatablePair<Double,Double> {
        get { .init(day,tilt) }
        set { day = newValue.first; tilt = newValue.second }
    }
    var body: some View {
        Canvas { g,_ in
            let dial = Dial(tilt:tilt)
            let arm = dial.axle.shift(0,6*tilt)
            let points = Planet.all.indices.map { dial.point($0,day) }
            for i in points.indices.reversed() {
                let joint = points[i].shift(0,6*tilt)
                g.bar(arm,joint,4.4)
                g.stud(joint,5)
                if tilt > 0 { g.bar(joint,points[i],4) }
            }
            g.stud(arm,19)
            g.sun(dial.axle,17,true)
            for i in points.indices.sorted(by:{points[$0].y < points[$1].y}) {
                g.globe(i,points[i],Planet.all[i].size)
            }
            let p = points[selected], r = Planet.all[selected].size+4.5
            g.stroke(p.circle(r),with:.color(ink(0xffe8a7)),style:StrokeStyle(lineWidth:1.5,lineCap:.round,
                     dash:[r*turn*0.16,r*turn*0.09],dashPhase:r*turn*0.08))
        }
    }
}

struct Miniature: View {
    let c: TileContext
    let day: Int
    // Keep Earth, then pick the two best separated longitudes for today's miniature.
    static func bodies(_ day: Int,_ tiny: Bool) -> [Int] {
        let angles = Planet.all.map { $0.at(Double(day)).longitude }
        var choice = [2]
        while choice.count < (tiny ? 2:3) {
            func gap(_ i: Int) -> Double {
                choice.map { 1-cos(angles[$0]-angles[i]) }.min()!
            }
            let next = angles.indices.max { gap($0)<gap($1) }!
            choice.append(next)
        }
        return choice.sorted()
    }

    var body: some View {
        let tiny = c.tier == .glyph
        let bodies = Self.bodies(day,tiny)
        Canvas { g,s in
            let p = CGPoint(x:s.width/2,y:s.height/2), d = min(s.width,s.height)
            let r = d*0.46
            g.fill(p.circle(r),with:alloy(p,r))
            g.fill(p.circle(r*0.91),with:glow(p,r,[ink(0x275357),ink(0x0a272e),ink(0x080f12)]))
            if !tiny {
                for n in 0..<24 {
                    let a = Double(n)*turn/24
                    g.line(p.polar(a,r*0.82),p.polar(a,r*0.89),0.75,gold.opacity(0.72))
                }
            }
            for (index,i) in bodies.enumerated() {
                let t = Double(index)/Double(bodies.count-1)
                let radius = r*(0.54+(i == 5 ? 0.14:0.21)*t)
                let planet = p.polar(-Planet.all[i].at(Double(day)).longitude,radius)
                if !tiny { g.stroke(p.circle(radius),with:.color(gold.opacity(0.42)),lineWidth:0.65) }
                g.bar(p,planet,max(1.25,r*0.094))
                let size = i == 5 ? 0.128 : i == 2 ? 0.206 : 0.162
                g.globe(i,planet,r*size)
            }
            g.sun(p,r*0.295,false)
            if c.isPopupOpen { g.stroke(p.circle(r*0.94),with:.color(ink(0x8affed)),lineWidth:max(1.5,r*0.08)) }
        }
        .brightness(c.isPressed ? -0.14:c.isHovered ? 0.14:0)
        .scaleEffect(c.isPressed ? 0.91:c.isHovered ? 1.035:1)
        .animation(.easeOut(duration:0.16),value:c.isHovered)
        .animation(.easeOut(duration:0.11),value:c.isPressed)
        .tileValue("Approximate positions today for " + bodies.map{ Planet.all[$0].name }.joined(separator:", "))
    }
}
