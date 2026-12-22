import SwiftUI
import DockMagicKit

extension GraphicsContext {
    func trail(_ path: Flight, to end: Int, live: Bool, won: Bool) {
        guard end > 0 else { return }
        let ink = won || live ? Ink.paper : Ink.sea
        var ribbon = Path()
        for i in 0...end {
            let p = path.points[i].point
            if i == 0 || path.jumps.contains(i) { ribbon.move(to:p) }
            else { ribbon.addLine(to:p) }
        }
        outline(ribbon,Ink.night.opacity(0.68),4.5)
        let stroke = StrokeStyle(lineWidth:live || won ? 1.8 : 1.2,lineCap:.round,lineJoin:.round)
        self.stroke(ribbon,with:.color(ink.opacity(live || won ? 0.9 : 0.55)),style:stroke)
        if live {
            let lower = max(1,end-46)
            for i in lower...end where !path.jumps.contains(i) {
                let u = 1-Double(end-i)/47
                let strip = line([path.points[i-1],path.points[i]])
                outline(strip,Ink.gold.opacity(0.25*u),11*u)
                outline(strip,Ink.gold,4*u)
            }
        }
        for i in path.jumps where i <= end {
            let u = Double(end-i)/48
            if u < 1 {
                for index in [i-1,i] {
                    outline(circle(path.points[index],12+24*u),Ink.sea.opacity(1-u),2)
                }
            }
        }
    }

    func guide(_ path: Flight) {
        var gap = 0.0
        for i in 1...path.last {
            if path.jumps.contains(i) { gap = 0; continue }
            gap += (path.points[i]-path.points[i-1]).length
            if gap > 10 {
                gap -= 10
                if (path.points[i]-path.points[0]).length < 28 { continue }
                let u = Double(i)/Double(path.last)
                let dot = circle(path.points[i],2.8-1.35*u)
                outline(dot,Ink.night,2)
                fillInk(dot,Ink.paper.opacity(1-0.43*u))
            }
        }
    }

    func passing(_ path: Flight, at n: Int, stage: Stage, collected: Int) {
        let p = path.points[n]
        for b in stage.bodies {
            let distance = (p-b.center).length - b.radius
            let strength = max(0,1-distance/103)
            if strength > 0 {
                let t = Double(n)/Flight.rate
                let wave = 0.5+0.5*cos(t*9)
                let tint = b.mass > 0 ? Ink.sea : Ink.coral
                aura(b.center,b.radius*1.8,tint.opacity(strength*0.45))
                outline(circle(b.center,b.radius+strength*(4+wave*13)),tint.opacity(strength),1.5+strength*2)
                outline(circle(b.center,b.radius+strength*(14+wave*17)),tint.opacity(0.55*strength),1.5)
            }
        }
        for (i,step) in path.pickups where step <= n && n-step < 48 && collected & (1 << i) == 0 {
            let age = Double(n-step)/48
            for j in 0..<7 {
                let pt = stage.dust[i]+V.polar(Double(j)*0.898,age*29)
                fillInk(spark(pt,4*(1-age)),Ink.gold)
            }
        }
        trail(path,to:n,live:true,won:false)
        let v = n > 0 && !path.jumps.contains(n) ? p-path.points[n-1] : path.points[min(path.last,n+1)]-p
        aura(p,18,Ink.gold.opacity(0.45))
        ship(p,v.angle,parked:false)
    }
}

struct Run {
    let path: Flight
    let collected: Int
    let start = Date()
    var duration: Double { Double(path.last)/Flight.rate }
    func frame(_ now: Date) -> Int {
        min(path.last,max(0,Int(now.timeIntervalSince(start)*Flight.rate)))
    }
}

struct Backdrop: View, Equatable {
    let index: Int
    var body: some View {
        Canvas { g,_ in
            g.sky()
            for (i,b) in Stage.all[index].bodies.enumerated() {
                g.planet(b,gold:i%2 == 1 && b.mass > 0)
            }
        }
        .drawingGroup(opaque:true)
    }
}

struct Field: View {
    let c: PopupContext
    let index: Int
    let record: Record
    let last: Flight?
    let run: Run?
    let aim: V?
    var level: Stage { Stage.all[index] }

    var body: some View {
        let angle = (aim ?? record.velocity)?.angle ?? (level.start.y > 173 ? -0.63 : 0.55)
        let guide = aim.map { Flight(level,$0,preview:true) }
        ZStack {
            Backdrop(index:index).equatable()
            ForEach(level.holes.indices,id:\.self) { i in
                Portal(c:c,r:21,hole:true).position(level.holes[i].point)
            }
            Portal(c:c,r:level.aperture,hole:false).position(level.goal.point)
            Canvas { g,_ in
                if let last, run == nil {
                    g.trail(last,to:last.last,live:false,won:record.cleared)
                }
                g.pad(level.start,angle)
                if run == nil {
                    if let guide,let aim {
                        let tail = level.start-aim*(1/4.5)
                        g.outline(line([level.start,tail]),Ink.gold,2)
                        g.outline(circle(tail,7),Ink.gold,2.5)
                        g.guide(guide)
                    } else if record.attempts == 0 {
                        let back = V.polar(angle+Double.pi,1)
                        let end = level.start+back*68
                        g.stroke(line([level.start+back*39,end-back*8]),with:.color(Ink.paper.opacity(0.84)),style:StrokeStyle(lineWidth:1.6,dash:[3,4]))
                        g.outline(circle(end,7),Ink.paper.opacity(0.8),1.6)
                        g.fillInk(circle(end,3),Ink.gold)
                    }
                    if !record.cleared { g.ship(level.start,angle,parked:true) }
                    else { g.fillInk(spark(level.goal,12),Ink.gold) }
                    for (i,p) in level.dust.enumerated() where record.dust & (1<<i) == 0 { g.dust(p) }
                }
            }
            if let run {
                DMAnimation(c,fps:30) { _ in
                    let n = c.isPreview ? Int(0.75*Double(run.path.last)) : run.frame(Date())
                    Canvas { g,_ in
                        let collected = run.collected | run.path.dust(at:n)
                        for (i,p) in level.dust.enumerated() where collected & (1<<i) == 0 { g.dust(p) }
                        g.passing(run.path,at:n,stage:level,collected:run.collected)
                    }
                }
            }
        }
        .frame(width:650,height:346)
        .clipShape(RoundedRectangle(cornerRadius:14))
        .overlay(RoundedRectangle(cornerRadius:14).strokeBorder(Ink.deep,lineWidth:1.5))
    }
}

struct Portal: View {
    let c: PopupContext
    let r: Double
    let hole: Bool
    var body: some View {
        DMAnimation(c,fps:12) { t in
            Canvas { g,_ in g.portal(V(54,54),r,t,hole:hole) }
        }.frame(width:108,height:108)
    }
}
