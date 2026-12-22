import SwiftUI

struct Lead {
    enum Route {
        case rail(Bool,Bool,CGFloat,CGFloat)
        case loop(CGRect)
        case cross(CGRect)
    }
    let a: Disk
    let b: Disk
    let tint: Color
    let live: Bool
    let route: Route
    let phase: Double

    var gauge: CGFloat {
        switch route {
        case .rail(_,_,_,let margin): return min(3.5,margin*0.56,a.d*0.52,b.d*0.52)
        case .loop, .cross: return a.d*0.4
        }
    }

    func cord(at time: Double) -> Path {
        var path = Path()
        path.move(to:a.p)
        let sway = sin(time*0.96+phase)
        switch route {
        case .cross(let r):
            let bend = r.width*(0.16 + 0.045*sway)
            path.addCurve(to:b.p,
                          control1:CGPoint(x:a.p.x-bend,y:r.minY+r.height*0.57),
                          control2:CGPoint(x:b.p.x+bend,y:r.minY+r.height*0.44))
        case .loop(let r):
            let x = r.maxX - gauge*0.83
            path.addCurve(to:b.p,
                          control1:CGPoint(x:x+gauge*0.5,y:r.minY+r.height*(0.05+sway*0.045)),
                          control2:CGPoint(x:x+gauge*0.65,y:r.minY+r.height*(0.97+sway*0.04)))
        case let .rail(side,far,w,m):
            func uv(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                let h = far ? w-v : v
                return side ? CGPoint(x:h,y:u) : CGPoint(x:u,y:h)
            }
            let x = side ? a.p.y : a.p.x
            let y = side ? b.p.y : b.p.x
            let bend = min(m*0.36,(y-x)*0.06)
            let h = m * (0.59 + 0.035*sway)
            let depth = m * (0.356 + 0.06*sway)
            let tip = m*(0.59-0.035*sway)
            path.addCurve(to:uv(x+bend,h),control1:uv(x,m),control2:uv(x-bend*1.2,h))
            path.addCurve(to:uv(y-bend,tip),
                          control1:uv(x+(y-x)*0.24,depth),
                          control2:uv(x+(y-x)*0.73,depth))
            path.addCurve(to:b.p,control1:uv(y+bend*1.2,tip),control2:uv(y,m))
        }
        return path
    }

    static func pulses(_ time: Double) -> [ClosedRange<CGFloat>] {
        let p = (time/2.8).truncatingRemainder(dividingBy:0.5)
        return [p,p+0.5,p+1].compactMap { head in
            let low = max(0,head-0.135)
            let high = min(1,head)
            return low < high ? CGFloat(low)...CGFloat(high) : nil
        }
    }

    // The ferrule travels along the last straight section into the jack.
    func seating(_ progress: Double) -> Lead {
        guard live, progress < 1, case let .rail(side,far,w,m) = route else { return self }
        let room = side ? b.p.x : b.p.y
        let reach = max(0,min(room,w-room) - max(m,b.d*0.65))
        let shift = (far ? 1.0 : -1.0) * reach * (1-progress)
        let tip = CGPoint(x:b.p.x + (side ? shift : 0), y:b.p.y + (side ? 0 : shift))
        return Lead(a:a,b:Disk(tip,b.d),tint:tint,live:true,route:route,phase:phase)
    }

    func draw(_ g: inout GraphicsContext,_ t: Double) {
        let path = cord(at:t)
        let line = gauge
        if live {
            g.stroke(path,with:.color(tint.opacity(0.34)),lineWidth:line*1.18)
        } else {
            g.stroke(path,with:.color(.black.opacity(0.85)),lineWidth:line*1.15)
        }
        g.stroke(path,with:.color(tint),lineWidth:line)
        g.stroke(path,with:.color(.white.opacity(live ? 0.35 : 0.24)),lineWidth:line*0.39)
        if case let .rail(side,far,w,_) = route {
            for socket in [a,b] {
                let delta = (far ? 1.0 : -1.0) * socket.d
                var stem = Path()
                stem.move(to:socket.p)
                stem.addLine(to:CGPoint(x: socket.p.x + (side ? delta*0.78 : 0),
                                        y: socket.p.y + (side ? 0 : delta*0.78)))
                let room = side ? socket.p.x : socket.p.y
                if min(room,w-room) > socket.d {
                    g.stroke(stem,with:.color(.black),lineWidth:socket.d*0.64)
                    g.stroke(stem,with:.color(tint),lineWidth:socket.d*0.49)
                }
            }
        }
        if live {
            for interval in Lead.pulses(t) {
                let part = path.trimmedPath(from:interval.lowerBound,to:interval.upperBound)
                g.stroke(part,with:.color(.white),style:StrokeStyle(lineWidth:line*1.19,lineCap:.round))
            }
        }
        for plug in [a,b] {
            g.fill(plug.circle(0.88),with:.color(.black))
            g.fill(plug.circle(0.74),with:.color(tint))
            g.fill(plug.circle(0.36),with:.color(.white.opacity(live ? 1 : 0.45)))
        }
    }
}

extension Rack {
    func drawSignals(_ g: inout GraphicsContext,_ t: Double,_ progress: Double) {
        for (i,bank) in banks.enumerated() {
            for (k,bulb) in bank.enumerated() {
                let v = Signal.lamp(t,i,k)
                let color = k == 2 ? Signal.gold : Signal.mint
                g.fill(bulb.circle(1.28),with:.color(color.opacity(v*0.24)))
                g.fill(bulb.circle(0.96),with:.color(color.opacity(0.36+v*0.64)))
            }
        }
        if let scope {
            var trace = Path()
            for j in 0...36 {
                let x = Double(j)/36.0 - 0.5
                let p = CGPoint(x:scope.p.x + scope.d*x*0.74,
                                y:scope.p.y + scope.d*Signal.wave(x,t))
                if j == 0 { trace.move(to:p) } else { trace.addLine(to:p) }
            }
            g.stroke(trace,with:.color(Signal.mint.opacity(0.25)),lineWidth:scope.d*0.135)
            g.stroke(trace,with:.color(Signal.mint),lineWidth:max(1.2,scope.d*0.064))
        }
        for lead in leads { lead.seating(progress).draw(&g,t) }
    }
}
