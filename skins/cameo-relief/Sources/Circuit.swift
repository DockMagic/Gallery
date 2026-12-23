import SwiftUI

// Each local x axis follows the wreath. Positive y always points into the face.
enum WreathEdge: Int, CaseIterable {
    case firstJoint, upper, lastJoint, lower

    var joint: Bool { self == .firstJoint || self == .lastJoint }

    func transform(_ p: Plate) -> CGAffineTransform {
        switch self {
        case .firstJoint: return CGAffineTransform(a:0,b:-1,c:1,d:0,tx:0,ty:p.depth)
        case .upper: return .identity
        case .lastJoint: return CGAffineTransform(a:0,b:1,c:-1,d:0,tx:p.width,ty:0)
        case .lower: return CGAffineTransform(a:-1,b:0,c:0,d:-1,tx:p.width,ty:p.depth)
        }
    }
}

struct Circuit {
    let plate: Plate
    let previousGauge, nextGauge: Bool

    var s: CGFloat { plate.scale }
    var rails: Int { max(3,Int((plate.width/(12.6*s)).rounded())) }
    var ends: Int { max(4,Int((plate.depth/((plate.side ? 12 : 9.6)*s)).rounded())) }

    func count(_ edge: WreathEdge) -> Int { edge.joint ? ends : rails }

    func distance(_ edge: WreathEdge, _ index: Int) -> CGFloat {
        let offset = (edge.rawValue/2)*(ends+rails) + (edge.joint ? 0 : ends)
        return CGFloat(offset+index)/CGFloat(2*(ends+rails)-1)
    }

    func span(_ edge: WreathEdge) -> CGFloat { edge.joint ? plate.depth : plate.width }

    // Fit an opening leaf to the narrowest part of its run. At a circular
    // medallion the rail arches out and the short edges borrow the joint.
    func band(_ edge: WreathEdge, from x: CGFloat, to tip: CGFloat) -> ClosedRange<CGFloat> {
        let mid = span(edge)/2
        let nearest = min(max(mid,x),tip)
        if !edge.joint {
            let limit = plate.room(at:nearest)
            return min(0.65*s,limit*0.15)...limit
        }
        let along = abs(mid-nearest)
        let nearGauge = edge == .firstJoint ? previousGauge : nextGauge
        if plate.compact {
            let radius = min(plate.width*0.375,15*s)+8*s
            let limit = plate.width/2 - sqrt(max(0,radius*radius-along*along))
            let outside = (plate.side ? -6.2 : -5.05)*s
            return outside...max(outside+s,min(limit,(plate.side ? 2 : -1.1)*s))
        }
        let outside: CGFloat = plate.side ? -2.3 : -4.95
        let inner: CGFloat = plate.side ? 5.85 : -1.08
        let edgeLimit = sqrt(max(0,529*s*s-along*along)) - (plate.side ? 23 : 26)*s
        let low = nearGauge ? max(outside*s,edgeLimit) : outside*s
        return low...(inner*s)
    }

    func blade(_ edge: WreathEdge, _ i: Int, _ progress: CGFloat, _ press: CGFloat) -> CGAffineTransform {
        let inset: CGFloat = edge.joint ? 3.6*s : 0
        let pitch = (span(edge)-2*inset)/CGFloat(count(edge))
        let phase = CGFloat(plate.index*3+edge.rawValue*5+i)*2.39
        let x = inset+pitch*CGFloat(i)+0.43*s*sin(phase)
        let target = min((15+1.12*sin(phase))*s,pitch+3.45*s,span(edge)-x+0.8*s)
        let strip = band(edge,from:x,to:x+target+0.9*s)
        let y = strip.lowerBound + (strip.upperBound-strip.lowerBound)*0.52
        // A closed bud already occupies the stem. No zero-scale fragments.
        let bud = min(1,4.8*s/max(target,0.1))
        let extensionRatio = bud+(1-bud)*progress
        let breadth = (0.43+0.57*progress)*(10.6+cos(phase))*s
        let angle = 10+8*sin(phase)+(edge.joint && !plate.side ? 36 : 55)*(1-progress)
        let raw = Acanthus.pose(x,y,target*extensionRatio,breadth,angle,1,press)
        return Acanthus.fitted(raw,strip)
    }

    // A tangent to the protected circle lets a broad leaf wrap each
    // shoulder of the gauge without taking space from the centre.
    func shoulder(_ end: Bool, _ opening: CGFloat, _ press: CGFloat) -> CGAffineTransform {
        let angle: CGFloat = (plate.side ? 36 : 40) * .pi/180
        let radius = min(plate.width*0.375,15*s)+8*s
        let x = -3.7*s
        let y = (plate.side ? 12.4 : 10)*s
        let limit = (plate.width/2-x)*sin(angle)+(plate.depth/2-y)*cos(angle)-radius
        let length = (plate.side ? 14.4 : 12.4)*s
        let raw = Acanthus.pose(0,0,length*(0.4+0.6*opening),
                                (4+4*opening)*s,18+44*(1-opening),1,press)
        let full = Acanthus.fitted(raw,(limit-6.8*s)...limit)
        let turn = CGAffineTransform(translationX:x,y:y).rotated(by:-angle)
        let reflected = CGAffineTransform(a:-1,b:0,c:0,d:1,tx:plate.width,ty:0)
        return full.concatenating(turn).concatenating(end ? reflected : .identity)
    }

    func draw(in g: GraphicsContext, edge: WreathEdge, index: Int, opening: CGFloat, press: CGFloat) {
        let t = blade(edge,index,opening,press)
        let root = CGPoint.zero.applying(t)
        var stem = Path()
        let y: CGFloat
        if edge.joint {
            y = plate.compact ? -4*s : (plate.side ? -1.7 : -2.75)*s
        } else {
            y = min((plate.side ? 4.12 : 5.1)*s,plate.room(at:root.x)*0.55)
        }
        stem.move(to:pt(root.x-0.45*s,y))
        stem.addLine(to:pt(1.15,0).applying(t))
        g.line(stem,Clay.slip,1.35*s)
        let lift = (0.75+0.73*opening)*(1-0.86*press)*s
        g.relief(t,lift:lift)
        if plate.compact && !edge.joint && (index == 0 || index == rails-1) {
            g.relief(shoulder(index != 0,opening,press),lift:lift)
        }
    }
}
