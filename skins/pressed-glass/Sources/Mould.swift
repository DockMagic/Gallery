import SwiftUI
import DockMagicKit

extension CGPoint {
    func to(_ end: CGPoint, _ t: CGFloat) -> CGPoint {
        CGPoint(x: x + (end.x-x)*t, y: y + (end.y-y)*t)
    }
    func shift(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint {
        CGPoint(x:x+dx,y:y+dy)
    }
}

// Stable variations in the press. Changing hover never re-rolls the facets.
func variation(_ i: Int) -> CGFloat {
    var v = UInt32(truncatingIfNeeded: i) &* 0x9e3779b9
    v ^= v >> 16
    v &*= 0x7feb352d
    v ^= v >> 15
    return CGFloat(v & 65535) / 65535
}

struct Lobe {
    let a, b, u, v, crest: CGPoint

    func append(to path: inout Path) {
        let mid = a.to(b,0.5)
        let ctrl = mid.to(crest,1.33)
        path.addCurve(to:b,control1:ctrl.shift((a.x-b.x)*0.36,(a.y-b.y)*0.36),
                      control2:ctrl.shift((b.x-a.x)*0.36,(b.y-a.y)*0.36))
    }
    var outline: Path {
        var p = Path()
        p.move(to:a)
        append(to:&p)
        return p
    }
    var flute: Path {
        var p = outline
        p.addLine(to:v)
        p.addLine(to:u)
        p.closeSubpath()
        return p
    }
    var foot: CGPoint { u.to(v,0.5) }
    var light: CGPoint { crest.to(foot,0.35) }
}

struct Press {
    let bounds: CGRect
    let basin: CGRect
    let radius: CGFloat
    var lobes: [Lobe] = []
    var lip = Path()
    var face: Path {
        Path(roundedRect:basin,cornerRadius:radius,style:.circular)
    }

    // Corresponding points on two rounded rectangles form a fluted wall.
    // Each bend is split radially so the glass continues around the corners.
    static func bar(_ size: CGSize, unit s: CGFloat) -> Press {
        let box = CGRect(origin:.zero,size:size).insetBy(dx:0.5*s,dy:0.5*s)
        return Press(box,inside:box.insetBy(dx:4*s,dy:4*s),pitch:max(1,23*s),depth:2.1*s,seed:811)
    }

    init(_ box: CGRect, inside: CGRect, pitch: CGFloat, depth: CGFloat, seed: Int, cornerRadius: CGFloat? = nil) {
        bounds = box
        basin = inside
        let r = min(pitch*0.98, min(box.width,box.height)*0.32, (cornerRadius ?? pitch) + 6.2*pitch/16)
        let ri = cornerRadius ?? min(min(inside.width,inside.height)*0.39, max(2,r - (box.height-inside.height)*0.34))
        radius = ri
        func corner(_ rect: CGRect,_ rad: CGFloat,_ n: Int) -> CGPoint {
            CGPoint(x:(n==0 || n==3) ? rect.minX+rad : rect.maxX-rad,
                    y:n<2 ? rect.minY+rad : rect.maxY-rad)
        }
        func point(_ rect: CGRect,_ rad: CGFloat,_ n: Int,_ angle: CGFloat,_ inset: CGFloat) -> CGPoint {
            corner(rect,rad,n).shift(cos(angle)*(rad-inset),sin(angle)*(rad-inset))
        }
        for side in 0..<4 {
            let next = (side+1)%4
            let angle = CGFloat(side-1) * .pi/2
            let margins = [inside.minY-box.minY,box.maxX-inside.maxX,box.maxY-inside.maxY,inside.minX-box.minX]
            let d = min(depth,margins[side]*0.60)
            let start = point(box,r,side,angle,d)
            let end = point(box,r,next,angle,d)
            let q = point(inside,ri,side,angle,0)
            let w = point(inside,ri,next,angle,0)
            let count = max(1,Int((hypot(end.x-start.x,end.y-start.y)/pitch).rounded()))
            var t: CGFloat = 0
            for j in 1...count {
                let k = seed+side*413+j
                let f = j == count ? 1 : (CGFloat(j)+0.48*(variation(k)-0.5))/CGFloat(count)
                let m = (t+f)/2
                let h = d*(0.83+0.17*variation(k+97))
                let tip = start.to(end,m+(variation(k+90)-0.5)*0.10/CGFloat(count)).shift(cos(angle)*h,sin(angle)*h)
                lobes.append(Lobe(a:start.to(end,t),b:start.to(end,f),u:q.to(w,t),v:q.to(w,f),crest:tip))
                t = f
            }
            let other = min(depth,margins[next]*0.60)
            for j in 0..<2 {
                let a = angle+CGFloat(j)*CGFloat.pi/4
                let b = a + .pi/4
                let m = (a+b)/2
                lobes.append(Lobe(a:point(box,r,next,a,j==0 ? d : (d+other)/2),
                                  b:point(box,r,next,b,j==1 ? other : (d+other)/2),
                                  u:point(inside,ri,next,a,0), v:point(inside,ri,next,b,0),
                                  crest:point(box,r,next,m,0.25)))
            }
        }
        rebuildLip()
    }

    mutating func rebuildLip() {
        lip = Path()
        if let first = lobes.first {
            lip.move(to:first.a)
            for l in lobes { l.append(to:&lip) }
            lip.closeSubpath()
        }
    }

    var lapSeconds: Double { max(2.6,Double(lobes.count)*0.155) }

    // Hold on each crest, then cross the groove to the next one.
    func catchWeight(_ position: CGFloat) -> CGFloat {
        let distance = abs(position)
        let t = min(1,max(0,(distance-0.24)/0.52))
        return 1 - t*t*(3-2*t)
    }

    func catchLight(_ phase: CGFloat) -> CGPoint {
        let step = phase * CGFloat(lobes.count)
        let i = Int(floor(step))
        let t = step - floor(step)
        let a = lobes[(i%lobes.count + lobes.count)%lobes.count]
        let b = lobes[((i+1)%lobes.count + lobes.count)%lobes.count]
        let blend = 1-catchWeight(t)
        let path = a.light.to(b.light,blend)
        return path.to(a.foot.to(b.foot,blend),sin(.pi*blend)*0.22)
    }
}

struct Tray {
    let mold: Press
    let travel: CGFloat
    let unit: CGFloat
    let upright: Bool
    init(_ rect: CGRect, bar: CGSize, side: Bool, seed: Int) {
        let cross = side ? bar.width : bar.height
        let s = max(0.1,min(cross/76,min(rect.width,rect.height)/60))
        upright = side
        unit = s
        travel = 2.75
        let compact = side ? rect.height < rect.width*1.12 : rect.width < rect.height*1.35
        roomForLight = side
            ? CGRect(x:0,y:rect.minY-3.2*s,width:bar.width,height:rect.height+6.4*s)
            : CGRect(x:rect.minX-5*s,y:0,width:rect.width+10*s,height:bar.height)
        // Keep a fixed pool of clear glass at the content bounds through the lift.
        let box: CGRect
        let desiredCorner: CGFloat
        if side {
            let extra = compact ? min(2.75*s,max(0,8*(1-s))) : 0
            let dx = min(3.55,5*s)-extra
            let dy = min(4.35,(compact ? 5 : 5.7)*s)-extra
            safe = rect.insetBy(dx:dx,dy:dy)
            desiredCorner = compact ? 14*s : 8*s
            let sideMargin = max(2.1*s,safe.minX-4.95)
            let header = max(travel-2.5*s,safe.minY-rect.minY-4.65)
            box = CGRect(x:sideMargin,y:rect.minY+header,width:bar.width-2*sideMargin,
                         height:rect.height-header+0.75*s)
        } else {
            let dy = min(5.5,5.5*s)
            let r = min(rect.width/2+3.45*s,max(32*s,23.6*s+8.01))
            let hx = max(compact ? r : 0,rect.width/2-min(0.4*s,0.5))
            let hy = max(compact ? r : 0,rect.height/2-dy)
            safe = CGRect(x:rect.midX-hx,y:rect.midY-hy,width:2*hx,height:2*hy)
            desiredCorner = compact ? min(18,0.69*r) : min(5.9,8*s)
            let top = compact ? max(travel+0.85*s,safe.minY-4.65) : max(7.1*s,travel+4.1*s,safe.minY-4.9)
            let bottom = max(compact ? 1.65*s : 6.85*s,bar.height-safe.maxY-5.2)
            let end = (compact ? 4.68 : 4.35)*s
            box = CGRect(x:rect.minX-end,y:top,width:rect.width+2*end,height:bar.height-top-bottom)
        }
        // A single fixed face masks the relief through the full travel of the wall.
        // Even the corners of the six-point inset must fit inside the round well.
        // Solve (radius - x)^2 + (radius - y)^2 = radius^2 for the larger root.
        let x = max(0,rect.minX+5.55-safe.minX)
        let y = max(0,rect.minY+5.55-safe.minY)
        corner = min(desiredCorner,x+y+sqrt(2*x*y))
        let pool = safe.intersection(box.insetBy(dx:0.3*s,dy:1.2*s))
        mold = Press(box,inside:pool,pitch:(side ? 17 : 16)*s,depth:min(2.45*s,2.15),seed:seed,
                     cornerRadius:corner)
    }
    var shadowDrop: CGFloat { 4.5 }
    var flashStroke: CGFloat { min(unit,(safe.minX-roomForLight.minX)*0.34) }
    let safe: CGRect
    let corner: CGFloat
    let roomForLight: CGRect
    var clearance: Path { Path(roundedRect:safe,cornerRadius:corner,style:.circular) }

    // Compute the room for a flash between the clear well and outer glass.
    func flareSize(_ pt: CGPoint, angle: CGFloat, scale: CGFloat, beat: CGFloat, room: CGFloat) -> (CGFloat, CGFloat, CGFloat) {
        let span = scale*(5.4+beat*0.85)
        let across = scale*(4.5+beat*0.85)
        let area = roomForLight.insetBy(dx:min(scale,flashStroke),dy:min(scale,flashStroke))
        let dx = max(0,min(pt.x-area.minX,area.maxX-pt.x))
        let dy = max(0,min(pt.y-area.minY,area.maxY-pt.y))
        let x = max(0.001,abs(cos(angle)))
        let y = max(0.001,abs(sin(angle)))
        let along = min(span,dx/x,dy/y)
        let outer = min(across,dx/y,dy/x)
        let inner = min(across,room-flashStroke)
        return (along,outer,inner)
    }

    // Translate every crest and groove together. The feet meet the fixed floor.
    func raised(_ lift: CGFloat) -> Press {
        guard lift > 0 else { return mold }
        func rise(_ p: CGPoint) -> CGPoint { p.shift(0,-lift) }
        var wall = mold
        wall.lobes = mold.lobes.map { l in
            Lobe(a:rise(l.a),b:rise(l.b),u:l.u,v:l.v,crest:rise(l.crest))
        }
        wall.rebuildLip()
        return wall
    }

    func glint(at phase: CGFloat, lift: CGFloat) -> (CGPoint, CGFloat, CGFloat) {
        glint(from:raised(lift).catchLight(phase))
    }

    func glint(from target: CGPoint) -> (CGPoint, CGFloat, CGFloat) {
        let mid = safe.insetBy(dx:corner,dy:corner)
        let x = target.x-min(mid.maxX,max(mid.minX,target.x))
        let y = target.y-min(mid.maxY,max(mid.minY,target.y))
        let dist = max(0.001,hypot(x,y))
        let edgeX = safe.minX-roomForLight.minX
        let edgeY = safe.minY-roomForLight.minY
        let edgeRoom = (abs(x)*edgeX + abs(y)*edgeY)/max(0.001,abs(x)+abs(y))
        let free = min(max(flashStroke*1.65,edgeRoom-unit*1.55), max(3.75*flashStroke,dist-corner))
        let amount = free + corner - dist
        let p = target.shift(x*amount/dist,y*amount/dist)
        return (p,atan2(x,-y),free)
    }
}
