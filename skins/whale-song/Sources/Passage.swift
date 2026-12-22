import SwiftUI

struct Pose {
    let head: CGPoint
    let heading: Double
}

struct Passage {
    let lane: CGRect
    let side: Bool
    let scale: Double
    let span: Double
    let crossing: Double
    let bend: Double
    init(_ lane: CGRect, side: Bool) {
        self.lane = lane
        self.side = side
        let length = Double(side ? lane.height : lane.width)
        // A short lane calls for a more tightly arched back and tail.
        scale = side ? min(lane.width/100,length/150) : min(lane.height/100,length/270)
        span = side ? min(1, (length*0.85/max(scale,0.0001)-90)/68)
                    : min(1.26, (length*0.85/max(scale,0.0001)-116)/209.53)
        crossing = max(24, length/(side ? 5.8 : 9.5))
        bend = min(0.32, max(6, scale*(side ? 17 : 25))/crossing)
    }

    func position(_ t: Double) -> Pose {
        // The whale faces the viewer briefly at each end. Ease both the
        // foreshortening and the travel so the turn never snaps.
        let phase = 2*unit((side ? 0.29 : 0.24)+t/(crossing*2))
        let u = min(phase,2-phase)
        let heading = (phase < 1 ? 1.0 : -1.0)*smooth(min(u,1-u)/bend)
        let f = u*u*(3-2*u)
        let lift = 3*sin(t*0.62)
        if side {
            let top = lane.minY + scale*(45 + 68*span*max(0,heading))
            let bottom = lane.maxY - scale*(45 + 68*span*max(0,-heading))
            return Pose(head: CGPoint(lane.midX + (9+lift)*scale,mix(top,bottom,f)), heading: heading)
        }
        let start = lane.minX + scale*(81 + (209.53*span-46)*max(0,heading))
        let end = lane.maxX - scale*(81 + (209.53*span-46)*max(0,-heading))
        return Pose(head: CGPoint(mix(start,end,f),lane.midY + scale*lift),heading: heading)
    }
}

extension Lagoon {
    func school(_ g: inout GraphicsContext, _ t: Double, _ pose: Pose, _ scale: Double) {
        let d = pose.heading < 0 ? -1.0 : 1.0
        let fade = smooth(abs(pose.heading))
        guard fade > 0 else { return }
        for i in 0..<4 {
            let j = Double(i)
            let beat = t*1.6+j*2.5
            let gap = (side ? 153+28*j : 359+43*j) + 7*sin(t*0.49+j)
            let scatter = [-3.0,18,-22,7][i]+4*cos(beat*0.5)
            let x = side ? lane.midX+scale*scatter : pose.head.x-d*gap*scale
            let y = side ? pose.head.y-d*gap*scale : lane.midY+scale*scatter
            let size = max(0.42, min(0.98, scale*1.29)) * [1.0,0.89,0.78,0.84][i]
            let space = min(x-lane.minX,lane.maxX-x,y-lane.minY,lane.maxY-y)
            let visibility = smooth((space-size*14)/(size*20))*fade
            guard visibility > 0 else { continue }
            var fish = g
            fish.opacity = visibility
            fish.translateBy(x:x,y:y)
            fish.scaleBy(x:d*size,y:size)
            fish.rotate(by: .radians((side ? d*0.58 : 0) + 0.13*sin(beat)))
            var body = Path()
            body.move(to: CGPoint(-6,0))
            body.addQuadCurve(to: CGPoint(12,0), control: CGPoint(3,-9))
            body.addQuadCurve(to: CGPoint(-6,0), control: CGPoint(4,9))
            body.addLine(to: CGPoint(-13,4+sin(beat*2)))
            body.addLine(to: CGPoint(-12,-4+sin(beat*2)))
            body.closeSubpath()
            fish.wash(body,CGPoint(0,-4),CGPoint(0,4),[.sea(0x90d0e5),.sea(0x48bfe8)])
        }
    }
}
