import DockMagicKit
import SwiftUI

struct MarbleRailSkin: DockSkin {
    let id = "marble-rail"
    let name = "Marble Rail"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:5) }
    var colors: SkinColors {
        SkinColors(hover:.clear,pressed:.clear,selected:ink(0x00B395,0.12),
                   text:ink(0x25190F), secondaryText:ink(0x523621), separator:ink(0x74411D))
    }
    func background(_ c: SkinContext) -> some View { Workshop(c:c) }
}

final class SwitchClock {
    private var previous: Int?
    private var start = 0.0

    func age(_ time: Double, _ index: Int?) -> Double {
        if previous != index || start > time {
            previous = index
            start = time
        }
        return time-start
    }
}

struct Workshop: View {
    let c: SkinContext
    @State private var clock = SwitchClock()
    var body: some View {
        let plan = RailPlan(c)
        let selected = (c.pressedIndex ?? c.hoveredIndex).flatMap { plan.tiles.indices.contains($0) ? $0 : nil }
        let loop = selected.map { plan.loop($0) }
        ZStack {
            Canvas { g, _ in
                g.birch(plan)
                g.groove(plan.run.path,width:plan.trackWidth)
                for u in plan.stops {
                    let p = plan.point(u,plan.near)
                    let q = plan.point(u,plan.far)
                    let width = min(10,plan.clearance(p.toward(q,0.5))*1.9)
                    g.groove(Path { $0.move(to:p); $0.addLine(to:q) },width:width)
                }
                if let loop {
                    g.line(loop.path,ink(0x003E42),plan.trackWidth*0.77)
                    g.line(loop.path,ink(0x00D5BD),plan.trackWidth*0.4)
                }
                for (i,box) in plan.tiles.enumerated() {
                    g.plate(box,active:i==selected,pressed:i==c.pressedIndex)
                }
                if let a = c.addButton { g.plate(a,active:c.hoveredControl == .add || c.pressedControl == .add,pressed:c.pressedControl == .add,button:true) }
                if let a = c.settingsButton { g.plate(a,active:c.hoveredControl == .settings || c.pressedControl == .settings,pressed:c.pressedControl == .settings,button:true) }
                if let a = c.pinButton { g.plate(a,active:c.hoveredControl == .pin || c.pressedControl == .pin,pressed:c.pressedControl == .pin,button:true) }
                g.lift(plan)
                for p in plan.rack { g.socket(p,plan:plan) }
            }
            DMAnimation(c,fps:12) { t in
                let age = clock.age(t,selected)
                Canvas { g, _ in
                    for i in plan.rack.indices {
                        let ball = plan.stock(i,t)
                        g.marble(ball.p,radius:ball.r,style:i+1,angle:ball.angle)
                    }
                    for i in 0...plan.count {
                        let m = plan.location(i,t)
                        let radius = m.lifting ? plan.clearance(m.p,limit:plan.liftWidth*0.39) : plan.rollingRadius(m.p)
                        g.reflection(plan.run,at:m.distance,style:i,width:plan.trackWidth)
                        g.marble(m.p,radius:radius,style:i,angle:m.distance/5)
                        if m.lifting { g.cradle(m.p,plan.liftWidth) }
                    }
                    if let i = selected,let loop {
                        let state = SwitchPhase(age:age,length:loop.length)
                        g.flap(plan,index:i,open:state.open)
                        let p = loop.at(state.distance)
                        g.reflection(loop,at:state.distance,style:1,width:plan.trackWidth,strength:min(1,(loop.length-state.distance)/12))
                        g.marble(p,radius:plan.clearance(p),style:1,angle:state.distance/5)
                    }
                }
            }
        }
    }
}
