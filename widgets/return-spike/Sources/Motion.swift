import SwiftUI

struct SlipMotion:Equatable {
    var token = UUID()
    var leaving = false
}

extension Due {
    func urgent(_ now:Date)->Bool { date >= day(now) && date <= shift(now,3) }
}

struct Piercing:View {
    var body:some View {
        ZStack {
            Ellipse().fill(.white.opacity(0.9)).frame(width:21,height:13).offset(y:1)
            Ellipse().fill(ink).frame(width:19,height:11)
            Rectangle().fill(brass).frame(width:8,height:15)
        }
    }
}

// The same one-shot travel drives both sizes of the spike.
struct FlyingSlip:View {
    let event:SlipMotion
    let landing:CGFloat
    var small = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let top = h*(small ? 0.17:0.19)
            let end = h*landing
            if !reduce {
                ZStack {
                    Ticket().fill(paper.gradient)
                        .shadow(color:.black.opacity(0.45),radius:small ? 0.5:2,y:1)
                    Rectangle().fill(pine).frame(width:w*0.58,height:max(1,h*0.03)).offset(y:-h*0.09)
                    Ellipse().fill(ink).frame(width:max(4,w*0.18),height:max(2,h*0.06))
                }.frame(width:w*0.84,height:h*0.30)
                     .keyframeAnimator(initialValue:CGFloat(-1),trigger:event.token){ slip, progress in
                        let distance = event.leaving ? progress:1-progress
                        slip.rotationEffect(.degrees(-6.0 + 12.0 * Double(distance)))
                            .position(x:w/2,y:end+(top-end)*distance)
                            .opacity(progress < 0 ? 0:1)
                    } keyframes:{ _ in
                        MoveKeyframe(CGFloat.zero)
                        if event.leaving {
                            CubicKeyframe(CGFloat(0.42),duration:0.18)
                            CubicKeyframe(CGFloat(1),duration:0.17)
                        } else {
                            CubicKeyframe(CGFloat(0.22),duration:0.14)
                            CubicKeyframe(CGFloat(1.06),duration:0.15)
                            CubicKeyframe(CGFloat(0.89),duration:0.08)
                            CubicKeyframe(CGFloat(1),duration:0.08)
                        }
                        MoveKeyframe(CGFloat(-1))
                    }
            }
        }.allowsHitTesting(false)
    }
}

struct LittleSpike:View {
    let count:Int
    let urgent:Bool
    let event:SlipMotion
    let lift:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Ellipse().fill(brass).frame(width:w*0.94,height:h*0.22).position(x:w/2,y:h*0.85)
                Ellipse().fill(gold.gradient).frame(width:w*0.91,height:h*0.13).position(x:w/2,y:h*0.79)
                Rectangle().fill(brass).frame(width:max(2,w*0.17),height:h*0.52).position(x:w/2,y:h*0.53)
                if count > 1 {
                    Rectangle().fill(gold.gradient).frame(width:w*0.88,height:h*0.25).rotationEffect(.degrees(9)).position(x:w/2,y:h*0.61)
                }
                if count > 0 {
                    Rectangle().fill(paper.gradient).overlay(alignment:.bottom){
                        Rectangle().fill(urgent ? red:ink).frame(height:max(1,h*0.055))
                    }.frame(width:w*0.94,height:h*0.32).rotationEffect(.degrees(-7)).position(x:w/2,y:h*0.51)
                    Ellipse().fill(ink).frame(width:max(4,w*0.28),height:max(2,h*0.09)).position(x:w/2,y:h*0.49)
                }
                FlyingSlip(event:event,landing:0.51,small:true)
                Path { p in
                    let r = max(1.1,w*0.075)
                    p.move(to:CGPoint(x:w/2,y:h*0.03))
                    p.addLine(to:CGPoint(x:w/2+r,y:h*0.21))
                    p.addLine(to:CGPoint(x:w/2+r,y:h*0.49))
                    p.addLine(to:CGPoint(x:w/2-r,y:h*0.49))
                    p.addLine(to:CGPoint(x:w/2-r,y:h*0.21))
                    p.closeSubpath()
                }.fill(brass)
            }.rotationEffect(.degrees(lift && !reduce ? -12:0))
            .animation(reduce ? nil:.easeInOut(duration:0.25),value:lift)
        }
    }
}
