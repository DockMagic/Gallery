import SwiftUI

struct Pool {
    let rect: CGRect
    let slot: CGRect
    let key: Double
    let side: Bool

    init(_ slot: CGRect, _ index: Int, _ vertical: Bool) {
        self.slot = slot
        side = vertical
        key = Double(index) * 5.128 + (vertical ? 1.72 : 0.38)
        let compact = slot.height < slot.width*0.89 && vertical
        let short = slot.width < 1.25*slot.height && !vertical
        let squareInset = min(-1.4, slot.width*0.13-8.45)
        let capInset = min(0.5, slot.height*0.13-8.0)
        let sideCap = min(-1.0, slot.height*0.12-6.75)
        let x = vertical ? (compact ? 1.15 : 2.85) : (short ? squareInset : -0.85)
        let y = vertical ? (compact ? sideCap : 3.4) : (short ? capInset : min(5.4,slot.height*0.085))
        rect = slot.insetBy(dx:max(-2.8,x),dy:max(-2.5,y))
    }

    var gaugeSpace: CGRect? {
        guard side ? slot.height < slot.width*0.89 : slot.width < 1.25*slot.height else { return nil }
        let radius = min(slot.width,slot.height)*(side ? 0.38 : 0.37)+8
        return CGRect(x:slot.midX-radius,y:slot.midY-radius,width:radius*2,height:radius*2)
    }

    // Each shoulder has its own radius. Parallel contours form the cut, meniscus and gloss.
    var channel: CGSize {
        let s = min(1.15, min(slot.width,slot.height)/56)
        if side {
            return slot.height < slot.width*0.89 ?
                CGSize(width: 4.2*s,height: 3.5*s) : CGSize(width:3.3*s,height:5*s)
        }
        return slot.width < slot.height*1.25 ?
            CGSize(width:4.0*s,height:4.0*s) : CGSize(width:2.5*s,height:6.45*s)
    }

    func contour(_ inset: CGFloat = 0, channelEdge: Bool = false) -> Path {
        let r = channelEdge ? rect.insetBy(dx:channel.width,dy:channel.height) :
            rect.insetBy(dx: inset,dy: inset)
        let x = r.minX, X = r.maxX, y = r.minY, Y = r.maxY
        let base = min(22, min(rect.width,rect.height) * (side ? 0.355 : 0.312))
        func radius(_ seed: Double) -> CGFloat {
            max(1,min(min(r.width,r.height)*0.48, base*(1 + 0.21*sin(key + seed))-(channelEdge ? 0.3 : inset)))
        }
        let a=radius(0), b=radius(2.2), c=radius(3.4), d=radius(5.1)
        let tight = gaugeSpace != nil
        let bow: Double = side ? 2.12 : 0.65
        var p=Path()
        p.move(to: CGPoint(x:x+a,y:y))
        p.addCurve(to: CGPoint(x:X-b,y:y), control1: CGPoint(x:r.midX-r.width*0.18,y:tight ? y-bow : y+3.0),
                   control2: CGPoint(x:r.midX+r.width*0.18,y:tight ? y-bow : y-1.8))
        p.addCurve(to: CGPoint(x:X,y:y+b),control1: CGPoint(x:X-b*0.35,y:y),control2: CGPoint(x:X,y:y+b*0.55))
        p.addQuadCurve(to: CGPoint(x:X,y:Y-c),control: CGPoint(x:tight ? X+0.45 : X-1.1,y:r.midY))
        p.addCurve(to: CGPoint(x:X-c,y:Y),control1: CGPoint(x:X,y:Y-c*0.37),control2: CGPoint(x:X-c*0.61,y:Y))
        p.addCurve(to: CGPoint(x:x+d,y:Y), control1: CGPoint(x:r.midX+r.width*0.14,y:tight ? Y+bow : Y-2.8),
                   control2: CGPoint(x:r.midX-r.width*0.14,y:tight ? Y+bow : Y+1.6))
        p.addCurve(to: CGPoint(x:x,y:Y-d),control1: CGPoint(x:x+d*0.32,y:Y),control2: CGPoint(x:x,y:Y-d*0.42))
        p.addQuadCurve(to: CGPoint(x:x,y:y+a),control: CGPoint(x:tight ? x-0.45 : x+1.3,y:r.midY))
        p.addCurve(to: CGPoint(x:x+a,y:y),control1: CGPoint(x:x,y:y+a*0.51),control2: CGPoint(x:x+a*0.33,y:y))
        p.closeSubpath()
        return p
    }

    func pour(_ g: inout GraphicsContext) {
        let rim=contour()
        g.stroke(rim,with:wash(rect,[0x612205,0x8d4517,0xffcd78]),lineWidth: 3.2)
        g.stroke(rim,with:wash(rect,[0x270b03,0x411808,0x732e09]),lineWidth: 2.4)
        g.fill(rim,with:wash(rect,[0x080407,0x492619,0x2e1711,0x643522]))
        let smoke = wash(rect,[0x50372b,0x211613,0x170f0f,0x191112,0x301b15])
        g.fill(contour(1.65),with:smoke)
        var glass = g
        if let space = gaugeSpace {
            glass.clip(to:rim)
            glass.fill(Path(ellipseIn:space),with:smoke)
            glass.clip(to:Path(ellipseIn:space),options:.inverse)
        }
        gloss(&glass, false)
    }

    func gloss(_ g: inout GraphicsContext,_ teal: Bool) {
        let shine = Color(wood: teal ? 0xbffff4 : 0xffe4bd)
        let p = contour(1.65)
        let start = CGPoint(x:rect.minX,y:rect.minY)
        let end = CGPoint(x:rect.minX + min(rect.width*0.88,100),y:rect.minY+rect.height*0.93)
        let light = Gradient(stops: [.init(color: .clear,location:0),
            .init(color:shine.opacity(0.95),location:0.115),.init(color:shine.opacity(0.28),location:0.27),
            .init(color:.clear,location:0.41)])
        g.stroke(p,with:.linearGradient(light,startPoint:start,endPoint:end),lineWidth:1.48)
    }
}
