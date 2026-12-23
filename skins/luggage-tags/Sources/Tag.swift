import SwiftUI

struct Pose: Equatable {
    var lift: Double = 0
    var swing: Double = 0
    var push: Double = 0
    static let peak = Pose(lift:1,swing:1)
    static let pinched = Pose(lift:0,swing:-0.12,push:1)
    static let raised = Pose(lift:0.78,swing:0.055)
    static let departure: [(Double,Pose)] = [
        (0.30,Pose(lift:0.08,swing:-0.26)), (0.24,Pose(lift:0.03,swing:0.12)), (0.20,Pose())
    ]
    static let arrival: [(Double,Pose)] = [
        (0.30,.peak), (0.43,Pose(lift:0.71,swing:-0.60)),
        (0.39,Pose(lift:0.83,swing:0.30)), (0.26,Pose(lift:0.77,swing:-0.11)),
        (0.12,.raised)
    ]
}

struct HangingTag: View {
    let tag: Tag
    let preview, visible, hover, press, left: Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var pose = Pose()

    enum Mode { case rest, lifting, down, still }
    var mode: Mode {
        if preview || reduce || !visible { return .still }
        return press ? .down : hover ? .lifting : .rest
    }
    var fixed: Pose {
        if !visible && !preview { return Pose() }
        if press { return .pinched }
        return hover ? (preview ? .peak : .raised) : Pose()
    }
    var body: some View {
        CardLayer(tag:tag, left:left, pose:mode == .still ? fixed : pose)
            .task(id:mode) {
                let steps: [(Double,Pose)]
                switch mode {
                case .still:
                    pose = fixed
                    return
                case .rest:
                    if pose == Pose() { return }
                    steps = Pose.departure
                case .lifting: steps = Pose.arrival
                case .down: steps = [(0.10,.pinched)]
                }
                for (duration, next) in steps {
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeInOut(duration:duration)) { pose = next }
                    do { try await Task.sleep(for:.seconds(duration)) }
                    catch { return }
                }
            }
    }
}

struct CardLayer: View, Animatable {
    let tag: Tag
    let left: Bool
    var pose: Pose
    var animatableData: AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(pose.lift,.init(pose.swing,pose.push)) }
        set { pose = Pose(lift:newValue.first,swing:newValue.second.first,push:newValue.second.second) }
    }
    var body: some View {
        Canvas { g, _ in
            if tag.side { turn(&g,left,tag.depth) }
            g.translateBy(x:8,y:0)
            tag.draw(&g,pose)
        }
    }
}

struct Tag {
    let side: Bool
    let width, depth, top, foot, cut, radius: Double
    let eye: CGPoint
    let seed: Int
    var line: Double { side ? 2.7 : 3.4 }
    var wide: Bool { !side && !tight }
    var tight: Bool { width < depth * (side ? 0.82 : 1.04) }
    let margin: Double
    var border: Double { tight ? 1.3 : 1.7 }
    var lip: Double { wide || side ? 2.2 : 3.4 }
    var height: Double { foot-eye.y }

    init(_ slot: CGRect, side: Bool, index: Int, depth: Double, room: Double = 4) {
        self.side = side
        self.depth = depth
        width = slot.width
        seed = index
        let small = width < depth * (side ? 0.82 : 1.04)
        // Share the gap if the next card also needs room for a compact dial.
        margin = small ? -min(room,side ? 3.15 : 2.65) : side ? 0.95 : -min(room,2.1)
        let scale = min(1.24,max(0.75,depth/76))
        if !side && !small {
            // A horizontal luggage tag has both cuts on the short end by the eye.
            // Reserve the strip above the 8 pt inset even at maximum cord tension.
            top = slot.minY + 0.8
            foot = min(depth-3,slot.maxY-0.8)
            cut = min(10.7, 0.29*(foot-top)) - (2.1+margin)
            let band = slot.minY + 8
            radius = min(4.85*scale, (band-3.95)/2)
            eye = pt(cut+1.1+Double(index%4)*0.7, band-radius-2.1)
        } else if side {
            // The side gutter plus the tile inset is the whole hardware budget.
            // Leave space for the pressed pivot and the backing below the rim.
            let band = slot.minY + 8
            radius = min(4.0, (band-3)/2)
            top = slot.minY + 2.3
            foot = min(depth-3,slot.maxY-(small ? 0 : 0.25))
            cut = min(width*0.21, (small ? 8.35 : 7.15) - margin)
            let mount = cut+margin+1.7+Double(index%4)*0.45
            eye = pt(index % 5 == 3 ? width-mount : mount,band-radius-1.85)
        } else {
            top = 5.2
            foot = min(depth-3,slot.maxY+2)
            cut = min(width*0.21,10*scale)
            radius = min(width*0.11,4.8*scale)
            let shoulder = min(width*0.24,9.1*scale)
            eye = pt(index % 5 != 3 ? shoulder : width-shoulder,7.15)
        }
    }

    // Perspective projection of the free end, with roll limited by the long corners.
    func transform(_ p: Pose) -> CGAffineTransform {
        let reach = max(1,height)
        let close = tight && margin > -1.8
        let swing = min(reach*0.105,close ? 3.0 : side ? 4.0 : wide ? 5.5 : 5.0)
        let arc = tight ? 2.05 : side ? 2.9 : 4.45
        let roll = min(swing/reach, arc/max(eye.x,width-eye.x,1)) * p.swing
        let shear = swing/reach*p.swing
        let pitch = asin(min(0.38,14/reach)) * p.lift
        if tight && !side {
            // Keep the middle of a compact gauge on the axis as the ends swing past it.
            let cx = width/2, cy = depth/2
            let projection = cos(pitch)+0.022*p.lift
            return CGAffineTransform(a:1,b:roll,c:-shear,d:projection,
                                     tx:shear*cy,ty:-roll*cx+(1-projection)*cy+0.3*p.push)
        }
        if side {
            // Keep the eye on the cord even for a compact dial. Let the free
            // edge rise only as far as the higher of its two corners permits.
            let rise = max(roll*eye.x, -roll*(width-eye.x))
            let shorten = max(cos(pitch)-0.034*p.lift, 1-(4.6-rise)/reach)
            let along = tight ? 1 : 1-min(0.026,0.85/width)*p.lift
            let shift = tight ? shear*(depth/2-eye.y) : 0.38*swing*p.swing
            let dip = p.push*0.6 + p.lift*0.4
            return CGAffineTransform(a:along,b:roll,c:-shear,d:shorten,
                                     tx:shift+(1-along)*eye.x+shear*eye.y,
                                     ty:dip-roll*eye.x+(1-shorten)*eye.y)
        }
        // As the free end swings back up, unfold the paper slightly so the
        // printed lower edge never crosses the fixed content rectangle.
        let projection = 3.55*p.lift + 1.55*min(0,p.swing)
        let shorten = max(cos(pitch)-0.054*p.lift,1-max(0,projection)/reach)
        let x = 0.38*swing*p.swing
        let y = p.push*0.55 + p.lift*0.4
        return CGAffineTransform(a:1,b:roll,c:-shear,d:shorten,
                                 tx:x+shear*eye.y,ty:y-roll*eye.x+(1-shorten)*eye.y)
    }

    func outline(_ inset: Double) -> Path {
        let l = margin+inset
        let r = width-(wide ? 1.15+inset : l)
        let t = top+inset
        let b = foot-inset
        let d = cut-0.58*inset
        let drop = wide ? d*1.1 : d
        let corner = max(1.1,3.2-inset)
        var path = Path()
        // A little more of the shoulder can be cut away at the tethered
        // end, which travels less than the opposite corner.
        let extra = side ? (tight ? 0.65 : 1.6) : 0
        let leftCut = eye.x < width/2 ? extra : 0
        let rightCut = extra-leftCut
        path.move(to:pt(l,t+drop+leftCut))
        path.addLine(to:pt(l+d+leftCut,t))
        if wide {
            path.addLine(to:pt(r-corner,t))
            path.addQuadCurve(to:pt(r,t+corner),control:pt(r,t))
        } else {
            path.addLine(to:pt(r-d-rightCut,t))
            path.addLine(to:pt(r,t+drop+rightCut))
        }
        path.addLine(to:pt(r,b-corner))
        path.addQuadCurve(to:pt(r-corner,b),control:pt(r,b))
        if wide {
            path.addLine(to:pt(l+d,b))
            path.addLine(to:pt(l,b-drop))
        } else {
            path.addLine(to:pt(l+corner,b))
            path.addQuadCurve(to:pt(l,b-corner),control:pt(l,b))
        }
        path.closeSubpath()
        return path
    }

    func sag(_ p: Pose) -> Double {
        (side ? 1.6 : 2.0)*p.lift + 1.2*p.push
    }

    func draw(_ g: inout GraphicsContext, _ p: Pose) {
        let pivot = eye.applying(transform(p))
        let dip = sag(p)
        cord(&g,0,width,line,eye.x,dip)
        let shape = outline(0)
        var paper = g
        paper.concatenate(transform(p))
        let lift = p.lift
        var shadow = paper
        shadow.translateBy(x:1.4*lift, y:1.6+4*lift)
        shadow.fill(shape,with:.color(.black.opacity(0.72)))
        var edge = paper
        edge.translateBy(x:0,y:1.4+1.25*lift-0.75*p.push)
        edge.fill(shape,with:.color(dye(0x683918)))
        edge.translateBy(x:0,y:-0.85)
        edge.fill(shape,with:.color(dye(0xbe7835)))
        let stocks = [0xeac081,0xe4b676,0xf0c98d,0xeabc7e,0xe8b773]
        let base = stocks[seed%stocks.count]
        paper.fill(shape,with:ramp([0xd99d56,base,base,base,0xd9a15e],pt(0,top),pt(0,foot)))
        var grain = paper
        grain.clip(to:shape)
        fibres(&grain)
        if lift > 0 {
            grain.opacity = lift
            grain.fill(shape,with:.linearGradient(
                Gradient(colors:[.black.opacity(0.14),.clear,dye(0xffdf92).opacity(0.52),dye(0xffbe5e).opacity(0.28)]),
                startPoint:pt(0,top),endPoint:pt(12,foot)))
            grain.fill(Path(CGRect(x:0,y:foot-lip,width:width,height:lip+0.1)),
                       with:ramp([0xca6a24,0xffcb67,0xffe0a1],pt(0,foot-lip),pt(0,foot)))
        }
        paper.stroke(shape,with:.color(dye(0x77401f)),lineWidth:0.85)
        paper.stroke(outline(0.58),with:.color(dye(0xffdfa1)),lineWidth:0.88)
        paper.stroke(outline(border),with:.color(dye(0x733415)),lineWidth:borderWidth)
        hardware(&paper)
        tie(&g,pivot,line+dip)
    }

    func fibres(_ g: inout GraphicsContext) {
        var n = UInt64(seed+25)
        func rand() -> Double {
            n = n &* 6364136223846793005 &+ 1
            return Double(n >> 40)/16777216
        }
        for ink in [dye(0x76411b).opacity(0.15),dye(0xfff2cb).opacity(0.36)] {
            var path = Path()
            for _ in 0..<Int(width*depth/34) {
                let x = rand()*width
                let y = top+rand()*(foot-top)
                path.move(to:pt(x,y))
                path.addLine(to:pt(x+0.45+rand()*2.3,y+rand()*1.5-0.75))
            }
            g.stroke(path,with:.color(ink),lineWidth:0.54)
        }
    }

    var reinforcementRadius: Double { radius + (side ? 0.7 : 0.95) }
    var reinforcementCenter: CGPoint { pt(eye.x,eye.y+(side ? 0.2 : 0.35)) }
    var borderWidth: Double { tight ? 1.0 : 1.12 }
    var loopStroke: StrokeStyle { StrokeStyle(lineWidth:side ? 2.9 : 3.7,lineCap:.round,lineJoin:.round) }

    func hardware(_ g: inout GraphicsContext) {
        let x = eye.x, y = eye.y, r = radius
        func disc(_ radius: Double, _ stops: [Int], _ dy: Double = 0) {
            let path = Path(ellipseIn:CGRect(x:x-radius,y:y-radius+dy,width:2*radius,height:2*radius))
            g.fill(path,with:ramp(stops,pt(x-radius*0.56,y-radius+dy),pt(x+radius*0.56,y+radius+dy)))
        }
        disc(reinforcementRadius,[0x9f5927,0x6b3115,0xe2a75f],reinforcementCenter.y-y)
        disc(r+0.4,[0x43311c,0x42220e])
        disc(r,[0xfff6dc,0xf4d592,0x80562d,0xffedbf,0xe39835])
        disc(r*0.73,[0x523616,0x674b29,0xffebae])
        disc(r*0.55,[0x140e0a,0x342016])
    }

    func loop(_ pivot: CGPoint, _ y: Double) -> Path {
        let x = pivot.x
        let dir = eye.x < 15 ? 1.0 : eye.x > width-15 ? -1.0 : seed%2 == 0 ? -1.0 : 1.0
        let root = x+dir*(tight ? 4.2 : 6.0)
        var p = Path()
        p.move(to:pt(x+dir*0.65,pivot.y-0.8))
        p.addCurve(to:pt(root,y-0.18),control1:pt(x+dir*0.4,pivot.y-2.5),
                   control2:pt(root+dir*1.5,y+1.8))
        p.addQuadCurve(to:pt(root-dir*3.5,y+0.15),control:pt(root-dir*2,y-1.35))
        return p
    }

    func tie(_ g: inout GraphicsContext, _ pivot: CGPoint, _ y: Double) {
        let p = loop(pivot,y)
        g.stroke(p,with:.color(dye(0x630e08)),style:loopStroke)
        g.stroke(p,with:.color(dye(0xed321b)),style:StrokeStyle(lineWidth:side ? 2.0 : 2.45,lineCap:.round))
        g.translateBy(x:-0.5,y:-0.4)
        g.stroke(p,with:.color(dye(0xff9070)),style:StrokeStyle(lineWidth:side ? 0.7 : 0.85,lineCap:.round))
    }
}
