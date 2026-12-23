import SwiftUI

extension Weave {
    // Two opposite half knots around a doubled core. The returning bight
    // passes over the first bridge at the left and under it at the right.
    static func knot(_ ctx: inout GraphicsContext, _ x: CGFloat, _ y: CGFloat, _ scale: CGFloat, _ turn: CGFloat, _ tension: CGFloat, _ vertical: Bool = false) {
        var g = ctx
        g.translateBy(x:x,y:y)
        g.rotate(by:.radians(turn + (vertical ? .pi/2 : 0)))
        g.scaleBy(x:1.1*scale*(1-0.31*tension),y:scale*(0.95-0.085*tension))
        let lit = tension > 0.36
        shade(&g, CGRect(x:-4.85,y:-3.72,width:9.7,height:7.45), 2.8,
              [0x703218,0x421D0B,0x8F4624])
        var core = Path()
        for dx in [-1.12,1.12] {
            core.addPath(line(dx,-3.1,dx,3.2))
        }
        cord(&g,core,2.15,lit)
        var bights = Path()
        for flip in [-1.0,1.0] {
            bights.move(to:.init(x:flip*1.9,y:flip*(-2.25)))
            bights.addCurve(to:.init(x:flip*1.65,y:flip*2.1),
                             control1:.init(x:flip*5.55,y:flip*(-3.6)),
                             control2:.init(x:flip*5.7,y:flip*2.65))
        }
        cord(&g,bights,2.86,lit)
        for sign in [-1.0,1.0] {
            let bridge = Path { p in
                p.move(to:.init(x:sign*(-3.92),y:sign*(-2.25)))
                p.addQuadCurve(to:.init(x:sign*2.4,y:sign*(-1.24)),control:.init(x:sign*(-1.3),y:sign*(-0.91)))
            }
            cord(&g,bridge,2.65,lit)
        }
    }

    static func frame(_ g: inout GraphicsContext, _ plan: FramePlan, _ motion: Tension, _ pressed: Bool) {
        let w = plan.width, s = plan.s, a = plan.end
        let top = plan.top, bottom = plan.foot, n = plan.count
        let side = plan.rail.side
        let depth = plan.rail.depth
        let tuck: CGFloat = side ? 1.4*s : 2.1*s
        let panel = CGRect(x:a,y:top+tuck,width:w-2*a,height:bottom-top-2*tuck)
        let face = panel.offsetBy(dx:0,dy:pressed ? 0.8*s : 0)
        let radius = min(6*s, panel.height/4)
        shade(&g,face.insetBy(dx:-0.32,dy:-0.45).offsetBy(dx:0,dy:1),radius,[0x722F14,0x511B0A])
        shade(&g,face,radius,[0xD7AC7D,0xF5E2C4,0xFAE9CE,0xF7E6CB,0xDEB586])
        var grain = Path()
        for j in 1..<max(2,Int(panel.height)) {
            let y = face.minY+CGFloat(j)
            grain.addPath(line(a+radius,y,w-a-radius,y))
        }
        stroke(&g,grain,0.36,dye(0x996535,0.115))

        func pull(_ i: Int, _ low: Bool) -> CGFloat {
            pressed ? 1.13 : motion.pull(at:i, count:n, lower:low)
        }
        for far in [false,true] {
            let amount = pressed ? 1.13 : motion.tight(far ? 0.5 : 1)
            let lift = side ? min(a, 2.2*s) * amount : 0
            let x = far ? w-a+lift : a-lift
            let mid = depth/2
            let root = plan.place(far ? n-1 : 0, false)
            var loop = Path()
            loop.move(to:.init(x:root,y:top))
            loop.addQuadCurve(to:.init(x:x,y:mid-9*s),control:.init(x:x,y:top))
            loop.addLine(to:.init(x:x,y:mid+9*s))
            loop.addQuadCurve(to:.init(x:root,y:bottom),control:.init(x:x,y:bottom))
            if side {
                cord(&g,loop,3.55*s)
            } else {
                // Leave the central clay and the crossing wall strands exposed.
                stroke(&g,loop,1.25,dye(0xBD8451))
                for y in [top,bottom] {
                    let elbow = Path { p in
                        p.move(to:.init(x:root,y:y))
                        p.addQuadCurve(to:.init(x:x,y:y+(y == top ? 4.4 : -4.4)*s),control:.init(x:x,y:y))
                    }
                    cord(&g,elbow,2.9*s)
                }
            }
            if side && a > 1.0 {
                knot(&g,x,mid,min(s*0.92, (a+1.7)/4.6),0,amount,true)
            }
        }

        for lower in [false,true] {
            let sign: CGFloat = lower ? 1 : -1
            let y = lower ? bottom : top
            var points = [CGPoint]()
            for i in 0..<n {
                let t = pull(i,lower)
                let anchor = plan.place(i,lower)
                let pt = plan.center(i, lower:lower, pull:t)
                points.append(pt)
                if !lower {
                    var hitch = Path()
                    for d in [-1.0,1.0] {
                        hitch.move(to:.init(x:pt.x+d*1.15*s,y:pt.y))
                        hitch.addQuadCurve(to:.init(x:anchor+d*2.45*s,y:1.68*s),
                                           control:.init(x:anchor+d*3.6*s,y:2.3*s))
                    }
                    cord(&g,hitch,2.35*s,t>0.5)
                }
            }
            for i in 1..<n {
                let prev = points[i-1], next = points[i]
                let t = (pull(i,lower)+pull(i-1,lower))*0.5
                let spread = (side ? 2.22 : 2.55) * s
                let center = (prev.x+next.x)/2
                let slack = 1-min(1,t)
                let bend = spread*slack
                for d in [-1.0,1.0] {
                    let v = y + 1.25*min(1,t)*s*sign
                    // These are the same two working cords at rest and in tension.
                    // Tension takes the crossing out of the span and seats it at the rim.
                    let crown = side ? 1.65*s*sign : 0.65*t*s*sign
                    var p = Path()
                    let start = v + (bend + 1.2*s*t)*d
                    let stop = v - (bend + 1.2*s*t)*d
                    p.move(to:.init(x:prev.x+2*s,y:start))
                    p.addCurve(to:.init(x:next.x-2*s,y:stop),
                               control1:.init(x:center-2*s,y:v+crown+1.16*bend*d),
                               control2:.init(x:center+2*s,y:v+crown-1.16*bend*d))
                    if d < 0 && t > 0 {
                        stroke(&g,p,5.65*s,dye(0x7C2A12, 0.86*t),0,-2.0*s*sign)
                    }
                    cord(&g,p,s*(3.25-0.12*t),t>0.4)
                }
            }
            for i in 0..<n {
                let t = pull(i,lower)
                let seed = i*7 + plan.index*17 + (lower ? 37 : 1)
                let pt = points[i]
                let size = (side ? 1.02 : 1.035) + 0.045*variation(seed)
                let turn: CGFloat = pressed ? -0.20 : 0.235
                let tilt = 0.12*variation(seed+3)*(1-t) + (i.isMultiple(of: 2) ? -turn : turn)*t
                knot(&g,pt.x,pt.y,s*size,tilt,t)
                if lower && (i == 0 || i == n-1) {
                    var f = g
                    f.scaleBy(x:s,y:s)
                    let hand: CGFloat = i == 0 ? 1 : -1
                    let angle = hand*motion.angle(t, pressed:pressed)
                    fringe(&f,plan.place(i,true)/s-hand*1.45,(depth/s)-10.05,angle,7.85,8.3)
                }
            }
        }
    }
}
