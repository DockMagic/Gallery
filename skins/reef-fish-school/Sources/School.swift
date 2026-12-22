import SwiftUI

struct Swimmer {
    let center: CGPoint
    let heading: CGFloat
    let length: CGFloat
    let beat: CGFloat
    let turn: CGFloat

    static let body = Path { p in
        p.move(to: CGPoint(x:-9,y:0))
        p.addCurve(to: CGPoint(x:15,y:0), control1: CGPoint(x:1,y:-10), control2: CGPoint(x:12,y:-6))
        p.addCurve(to: CGPoint(x:-9,y:0), control1: CGPoint(x:10,y:8), control2: CGPoint(x:1,y:7))
    }
    static let tail = Path { p in
        p.move(to: CGPoint(x:1,y:0))
        p.addQuadCurve(to: CGPoint(x:-8,y:-6),control: CGPoint(x:-4,y:-5))
        p.addQuadCurve(to: CGPoint(x:-8,y:6),control: CGPoint(x:-4,y:0))
        p.addQuadCurve(to: CGPoint(x:1,y:0),control: CGPoint(x:-3,y:5))
    }
    static let gold = Path { p in
        p.move(to: CGPoint(x:-8,y:0))
        p.addQuadCurve(to: CGPoint(x:14,y:-1),control: CGPoint(x:3,y:-4))
        p.addQuadCurve(to: CGPoint(x:-8,y:0.6),control: CGPoint(x:4,y:-0.6))
        p.move(to: CGPoint(x:-5,y:-3))
        p.addLine(to: CGPoint(x:-5,y:-8))
        p.addQuadCurve(to: CGPoint(x:6,y:-5),control: CGPoint(x:1,y:-9))
    }

    func draw(_ context: inout GraphicsContext) {
        var g = context
        g.translateBy(x:center.x,y:center.y)
        g.rotate(by: .radians(heading))
        // Look head-on through the middle of a turn, with both fins visible.
        let profile = ease((abs(turn)-0.25)/0.4)
        if profile < 1 {
            var face = g
            face.opacity *= 1-profile
            face.scaleBy(x:length/32,y:length/39)
            let head = Path(ellipseIn:CGRect(x:-5,y:-7,width:10,height:14))
            face.fill(Path(ellipseIn:CGRect(x:-10,y:beat-2,width:20,height:4)),with:.color(ink(0xffdc16)))
            face.stroke(head,with:.color(ink(0x003c58)),lineWidth:2)
            face.fill(head,with:.color(ink(0xecffff)))
            for x in [-4.5,1.5] {
                face.fill(Path(ellipseIn:CGRect(x:x,y:-3,width:3,height:3)),with:.color(ink(0x03213b)))
            }
            if profile == 0 { return }
            g.opacity *= profile
        }
        g.scaleBy(x:length/32 * turn,y:length/42)
        var fin = g
        fin.translateBy(x:-7.5,y:0)
        fin.scaleBy(x:1+beat*0.18,y:1-beat*0.1)
        fin.rotate(by:.radians(beat*0.16))
        let stripe = ink(0xffdc16)
        let silver = [ink(0x93f4ff),Color.white,ink(0xe7f8ff),ink(0x83b8dc)]
        let outline = GraphicsContext.Shading.color(ink(0x003c58))
        fin.stroke(Self.tail,with:outline,lineWidth:2.4)
        g.stroke(Self.body,with:outline,lineWidth:2.8)
        g.stroke(Self.gold,with:outline,lineWidth:1.4)
        fin.fill(Self.tail,with:.color(stripe))
        g.fill(Self.body,with:.linearGradient(Gradient(colors:silver),
                                            startPoint:CGPoint(x:0,y:-5),endPoint:CGPoint(x:0,y:6)))
        g.fill(Self.gold,with:.color(stripe))
        g.fill(Path(ellipseIn:CGRect(x:7.7,y:-2.8,width:3.6,height:3.6)),with:.color(ink(0x03213b)))
    }
}

extension Lagoon {
    // A ribbon at the sunlit edge fans into two streams around the active tile.
    func channel(_ a: CGFloat, lane: CGFloat, phase: CGFloat, currents: [(CGRect, CGFloat)]) -> CGFloat {
        let wave = sin(a/(scale*41) + phase)
        let calm = side ? scale*(9.9 + lane*1.15 + wave*0.48) :
            scale*(11.4 + lane*2.75 + wave*0.6)
        let rim = lane < 0 ? scale*8 : depth-scale*9.3
        var separation: CGFloat = 0
        for (r, weight) in currents {
            separation += weight * ease(1-distance(a, from:r)/(scale*74))
        }
        return calm + (rim-calm)*separation
    }

    // One formation shuttles between the ends. Ease into each turn over
    // the last few body lengths, keeping the entire shoal in view.
    func swimmers(_ currents: [(CGRect, CGFloat)], _ t: Double) -> [Swimmer] {
        let span = end-start
        guard scale > 0, span > 20 else { return [] }
        let s = min(scale,span/106)
        let count = min(6, max(2, Int((span/s - 69)/34)+1))
        let spacing = 34*s
        let travel = span - 50*s - CGFloat(count-1)*spacing
        let run = travel/(12*s)
        let ramp = min(3, run*0.45)
        let leg = run + ramp
        let initial = 0.5*ramp + (side ? 0.17 : 0.21)*run
        let clock = (t + (side ? 2*leg-initial : initial)).truncatingRemainder(dividingBy:2*leg)
        let forward = clock < leg
        let u = forward ? clock : 2*leg-clock
        let edge = min(u,leg-u)
        let progress = edge < ramp ? edge*edge/(2*ramp) : edge-ramp*0.5
        let offset = 12*s*progress
        let origin = start+25*s+(u < leg*0.5 ? offset : travel-offset)
        let sign: CGFloat = forward ? 1 : -1
        let phase = 0.82*sin(t*0.55)
        let lengths: [CGFloat] = [28,32,30,35,29,32]
        return (0..<count).map { i in
            let lane: CGFloat = i.isMultiple(of: 2) ? -1 : 1
            let a = origin + CGFloat(i)*spacing + 1.1*s*sin(t*0.77+Double(i)*1.6)
            let cross = channel(a,lane:lane,phase:phase,currents:currents)
            let ahead = channel(a+2*s,lane:lane,phase:phase,currents:currents)
            let limit = max(0,(min(cross,depth-cross)/s - 7.8)/22)
            let slope = atan2(ahead-cross,2*s) + 0.07*sin(t*0.68 + Double(i)*2)
            let angle = max(-limit,min(limit,slope))
            let point = side ? CGPoint(x:cross,y:a) : CGPoint(x:a,y:cross)
            // Neighbours follow the turn a fraction of a second apart.
            let delay = (Double(i)-Double(count-1)/2)*0.23
            let turn = sin(max(-1,min(1,(sign*edge + delay)/min(1.35,ramp))) * .pi/2)
            let heading = side ? .pi/2 - angle : angle
            return Swimmer(center:point, heading:heading, length:lengths[i]*s,
                           beat:sin(4.8*t + Double(i)*2.3),turn:turn)
        }
    }

    // Keep a pair in the wake while the school is elsewhere.
    func scouts(_ g: inout GraphicsContext,_ r: CGRect,_ t: Double, school: [Swimmer]) {
        let available = min(high(r),end)-max(low(r),start)
        guard available > 0 else { return }
        let s = min(scale, available/58)
        for lane: CGFloat in [-1.0,1.0] {
            let center = (max(low(r),start)+min(high(r),end))/2
            let along = center + lane * available*0.105 + 3*s*sin(t*0.8+lane)
            let cross = lane < 0 ? 10*s : depth-10*s
            let point = side ? CGPoint(x:cross,y:along) : CGPoint(x:along,y:cross)
            let nearest: CGFloat = school.map { abs((side ? $0.center.y : $0.center.x)-along) }.min() ?? 100
            var layer = g
            layer.opacity = ease((nearest/s-34)/18)
            Swimmer(center:point, heading:(side ? .pi/2 : 0) + 0.055*sin(t*1.2+lane),
                    length:32*s,beat:sin(4.6*t+lane),turn:side ? -1 : 1).draw(&layer)
        }
    }
}
