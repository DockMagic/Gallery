import SwiftUI

// The right leg remains in its socket while the free leg swings over the
// other socket. The crown and the free leg then drop together.
struct Shackle:Shape {
    var alignment:CGFloat
    var drop:CGFloat
    var animatableData:AnimatablePair<CGFloat,CGFloat> {
        get { AnimatablePair(alignment,drop) }
        set { alignment = newValue.first; drop = newValue.second }
    }
    func path(in rect:CGRect) -> Path {
        let scale = rect.height/36
        let x = 3.5 + 5*alignment
        let top = 3 + 8*drop
        let radius = (21.5-x)/2
        var p = Path()
        p.move(to:CGPoint(x:x,y:14+8*drop))
        p.addLine(to:CGPoint(x:x,y:top+radius))
        p.addArc(center:CGPoint(x:x+radius,y:top+radius),radius:radius,
                 startAngle:.degrees(180),endAngle:.degrees(360),clockwise:false)
        p.addLine(to:CGPoint(x:21.5,y:24))
        return p.applying(CGAffineTransform(scaleX:scale,y:scale))
    }
}

struct IssuePadlock:View {
    let locked:Bool
    let arrival:ContinuousClock.Instant?
    let height:CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var aligned:CGFloat = 1
    @State private var dropped:CGFloat = 1
    @State private var caught:CGFloat = 1

    var body:some View {
        let s = height/36
        let shut:CGFloat = locked ? 1:0
        let moving = locked && !reduce && arrival != nil
        let hoop = Shackle(alignment:moving ? aligned:shut,drop:moving ? dropped:shut)
        let bolt = moving ? caught:shut
        ZStack(alignment:.topLeading) {
            hoop.stroke(Color.binding,style:StrokeStyle(lineWidth:5.5*s,lineCap:.round))
            hoop.stroke(LinearGradient(colors:[.white,Color.gray,.white],startPoint:.leading,endPoint:.trailing),
                        style:StrokeStyle(lineWidth:2.4*s,lineCap:.round))
            RoundedRectangle(cornerRadius:3*s)
                .fill(LinearGradient(colors:[.brown,.gilt,Color(red:1,green:0.91,blue:0.58),.gilt,.brown],
                                     startPoint:.topLeading,endPoint:.bottomTrailing))
                .overlay(RoundedRectangle(cornerRadius:3*s).strokeBorder(Color.binding,lineWidth:1.7*s))
                .frame(width:24*s,height:16*s).offset(x:3*s,y:19*s)
            Capsule().fill(Color.binding).frame(width:3.3*s,height:7*s).offset(x:13.35*s,y:25*s)
            Circle().fill(Color.binding).frame(width:6*s,height:6*s).offset(x:12*s,y:22.5*s)
            // The catch snaps into the brass housing once the free leg seats.
            Capsule().fill(Color.ink).frame(width:6*s,height:3*s)
                .offset(x:(1+5*bolt)*s,y:25*s)
        }
        .frame(width:30*s,height:height)
        .accessibilityElement(children:.ignore)
        .accessibilityLabel(locked ? "Issue rate locked":"Waiting for issue rate")
        .task(id:arrival) {
            guard moving, let arrival, arrival.duration(to:.now) < .milliseconds(350) else {
                aligned = 1
                dropped = 1
                caught = 1
                return
            }
            aligned = 0
            dropped = 0
            caught = 0
            // Hold the open pose until the incoming sheet has settled.
            try? await Task.sleep(for:.milliseconds(410))
            guard !Task.isCancelled else { return }
            withAnimation(.easeInOut(duration:0.14)) { aligned = 1 }
            withAnimation(.easeIn(duration:0.2).delay(0.14)) { dropped = 1 }
            withAnimation(.easeOut(duration:0.07).delay(0.34)) { caught = 1 }
        }
    }
}
