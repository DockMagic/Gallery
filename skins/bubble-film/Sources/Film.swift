import SwiftUI

extension Color {
    init(film rgb: Int) {
        self.init(red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
    }
}

struct Film {
    let box: CGRect
    let side: Bool
    let tiles: [CGRect]
    let controls: [CGRect?]
    let poses: [Pose]

    func pose(_ i: Int) -> Pose { poses.indices.contains(i) ? poses[i] : Pose() }

    // One moving division shared by the two membranes that meet here.
    func division(_ i: Int) -> Double {
        if i <= 0 {
            if let pin = controls.last ?? nil, let first = tiles.first {
                return (first.minX + pin.maxX)/2 - 1.2*pose(0).push
            }
            return 0
        }
        if i >= tiles.count {
            let end = tiles.last?.maxX ?? 0
            return min(box.width, end + 5 + 2 * pose(i-1).push)
        }
        let a = tiles[i-1].maxX
        let b = tiles[i].minX
        let travel = min(3.8, max(0, (b-a)*0.57))
        let pressure = pose(i-1).push - pose(i).push
        return seam(i) + travel*max(-1,min(1,pressure))
    }

    func seam(_ i: Int) -> Double {
        let before = tiles[i-1], after = tiles[i]
        let midpoint = (before.maxX + after.minX) / 2
        let gain = min(2.25,max(0,box.height-56)*0.067)
        let threshold = side ? 0.89 : 1.19
        let leading = before.width <= before.height*threshold
        let trailing = after.width <= after.height*threshold
        return midpoint + (leading ? gain : 0) - (trailing ? gain : 0)
    }

    enum Layer: Equatable {
        case all, bed(Int), flow(Int), edge
        var drawsGround: Bool {
            switch self {
            case .all, .bed: return true
            default: return false
            }
        }
        func draws(_ i: Int) -> Bool {
            switch self {
            case .all: return true
            case .bed(let selected): return i != selected
            case .flow(let selected): return i == selected
            case .edge: return false
            }
        }
    }

    func ground(_ g: inout GraphicsContext, _ skin: Path, _ u: Double) {
        let h = box.height
        g.fill(skin, with: .linearGradient(Gradient(colors: [
            Color(film: 0xfaf1ff), Color(film: 0xc2f7fa), Color(film: 0xb0b3d5),
            Color(film: 0xefceee), Color(film: 0xfff1cb), Color(film: 0x9589bf)
        ]), startPoint: .zero, endPoint: CGPoint(x: 0,y:h)))
        g.clip(to: skin)
        for i in 0...tiles.count {
            let x = division(i)
            for bottom in [false,true] {
                let location = CGPoint(x:x, y:bottom ? h*0.9 : h*0.10)
                let a = Color(film: (i.isMultiple(of:2) == bottom) ? 0xef9dca : 0x80d3e1)
                g.fill(Path(CGRect(x:x-18*u,y:location.y-18*u,width:36*u,height:36*u)),
                       with:.radialGradient(Gradient(colors:[.white, a, Color(film:0x8278ac).opacity(0.6),a.opacity(0)]),
                                            center:location,startRadius:0,endRadius:17*u))
            }
        }
        for rect in controls.compactMap({ $0 }) {
            let c = CGPoint(x:rect.midX,y:rect.midY)
            let outer = min(h*0.6,rect.width*1.65)
            g.fill(Path(rect.insetBy(dx:-outer,dy:-outer)),
                   with: .radialGradient(Gradient(colors:[Color(film:0x8171a8), Color(film:0xe3feff),
                        Color(film:0xfff5fa),Color.white.opacity(0)]), center:c,startRadius:rect.width*0.46,endRadius:outer))
        }
    }

    func draw(_ g: inout GraphicsContext, layer: Layer) {
        let h = box.height
        let u = min(1.65,h/48)
        let skin = contour(u)
        if layer.drawsGround { ground(&g, skin, u) }
        else { g.clip(to: skin) }
        for i in tiles.indices where layer.draws(i) {
            bubble(i).draw(&g)
        }
        for (i, rect) in controls.enumerated() {
            guard layer.draws(tiles.count+i), let rect else { continue }
            let extra = min(1.6, rect.height * 0.08)
            let frame = rect.insetBy(dx: -extra, dy: -extra)
            Bubble(frame: frame, slot: rect, state: pose(tiles.count+i), seed: Double(i)*2.1,
                   side: side, small: true).draw(&g)
        }
        guard layer == .edge || layer == .all else { return }
        g.stroke(skin, with: .linearGradient(Gradient(colors: [.white, Color(film:0xc7faff), Color(film:0x83759e)]),
                                             startPoint: .zero, endPoint: CGPoint(x:0,y:h)), lineWidth: 0.82*u)
    }

    func bubble(_ i: Int) -> Bubble {
        let a = division(i)
        let b = division(i+1)
        // The mouth of a junction moves less than the belly of the wall.
        func bow(_ j: Int) -> Double {
            guard j > 0, j < tiles.count else { return 0 }
            return division(j) - seam(j)
        }
        let r = CGRect(x:a,y:0,width:b-a,height:box.height)
        let seed = Double(i)*2.39 + (side ? 0.7 : 0.0)
        return Bubble(frame:r,slot:tiles[i],state:pose(i),seed:seed,side:side,small:false,
                      leftBow:bow(i),rightBow:bow(i+1))
    }

    func contour(_ u: Double) -> Path {
        let h = box.height
        var seams = [0.0]
        for i in 0...tiles.count {
            let x = division(i)
            if x - (seams.last ?? 0) > h*0.47 && box.width-x > h*0.47 { seams.append(x) }
        }
        seams.append(box.width)
        var outline = Path()
        for lower in [false,true] {
            func pt(_ x: Double,_ y: Double) -> CGPoint {
                CGPoint(x: lower ? box.width-x : x, y: lower ? h-y : y)
            }
            let xs = lower ? seams.reversed().map { box.width-$0 } : seams
            let first = min((xs[1]-xs[0])*0.37, h*0.38)
            if !lower { outline.move(to: pt(0.5,h*0.5)) }
            outline.addCurve(to: pt(first,2*u), control1: pt(0.4,7*u), control2: pt(first*0.34,2*u))
            for j in 1..<xs.count {
                let x = xs[j-1], y = xs[j], w = y-x
                let mid = (x+y)*0.5
                let index = tiles.firstIndex { $0.minX <= pt(mid,0).x && $0.maxX >= pt(mid,0).x }
                let lift = index.map { pose($0).push } ?? 0
                let compact = index.map { tiles[$0].width <= (side ? 0.89 : 1.19)*tiles[$0].height } ?? false
                let baseline = compact ? 1.35 : 4.05
                let crest = index == nil ? 2*u : max(0.23,baseline - 3.75*lift + 0.12*sin(mid))
                let dip = (3.26+0.39*cos(y))*u
                let start = j == 1 ? x+first : x
                let end = j == xs.count-1 ? y-min(w*0.49,h*0.37) : y
                let peak = (start+end)/2
                outline.addCurve(to: pt(peak,crest), control1: pt(start+(peak-start)*0.36,j==1 ? 2*u : (3.26+0.39*cos(x))*u),
                                 control2: pt(start+(peak-start)*0.25,crest))
                outline.addCurve(to: pt(end,j==xs.count-1 ? 2*u : dip), control1:pt(peak+(end-peak)*0.74,crest),
                                 control2: pt(end-(end-peak)*0.31,j==xs.count-1 ? 2*u : dip))
            }
            outline.addCurve(to: pt(box.width-0.5,h*0.5), control1: pt(box.width-5*u,2*u), control2:pt(box.width-0.5,8*u))
        }
        outline.closeSubpath()
        return outline
    }
}

struct Bubble {
    let frame: CGRect
    let slot: CGRect
    let state: Pose
    let seed: Double
    let side: Bool
    let small: Bool

    var leftBow = 0.0
    var rightBow = 0.0
    var compact: Bool { !small && slot.width <= (side ? 0.89 : 1.19)*slot.height }
    var unit: Double { min(1.7,min(frame.width, frame.height)/44) }
    var turn: Double { state.phase }
    var mix: Double { state.color }
    var swell: Double { state.lift }
    var press: Double { state.press }
    var scale: Double { small ? unit*1.45 : unit }
    var centre: CGPoint { CGPoint(x:frame.midX, y:frame.midY) }

    var quietRadius: Double {
        let d = min(slot.width,slot.height)
        return min(d*0.375+8.25,d*0.45 + max(0,d-40)*0.2)
    }

    var rimInset: Double {
        if small { return scale*(0.8-0.25*swell+1.8*press) }
        if compact { return max(0.8,3.82-3.0*swell+1.4*press) }
        return max(0.85,4.67-3.75*swell+1.8*press)
    }

    var faceInset: Double {
        if small { return scale*3.75 }
        if compact { return min((side ? 5.45 : 4.18)*unit + 0.4*mix, max(3.15,frame.height/2-quietRadius-0.2)) }
        if side { return min((5.36+0.44*mix)*unit, max(4.8,(frame.height-46.3)/2)) }
        return (6.5 + 0.92*mix)*unit
    }

    // Let different thickness contours pinch and pool independently along
    // the long walls. Only the outer and inner surfaces bound the content.
    func wall(_ path: inout Path, from start: Double, to end: Double,
              y: Double, sag: Double, depth: Double, lower: Bool) {
        let sign = lower ? -1.0 : 1.0
        let length = abs(end - start)
        let amplitude = min(1, length / (46*unit))
        let n = max(2,Int((slot.width/(16*min(1.7,frame.height/44))).rounded()))
        let sweep = seed + turn + (lower ? 1.9 : 0)
        let thickness = faceInset - rimInset
        let flow = thickness * min(depth,1-depth) * 0.96
        func point(_ t: Double) -> CGPoint {
            let envelope = sin(t * .pi)
            let a = length*t/(unit*8.6) + sweep + depth*3.2
            let b = length*t/(unit*14) - 2*sweep - depth
            let wave = 0.72*sin(a) + 0.28*cos(b)
            let drift = amplitude*flow*wave*min(1,3*envelope)
            let edge = sag*(1-envelope)
            let pool = (compact || small || side ? 0 : depth)*amplitude*unit*envelope*(lower ? 0.52 : 0.68)*(0.7+mix+0.5*sin(b))
            return CGPoint(x:start+(end-start)*t,y:y+sign*(edge+drift+pool))
        }
        var prev = point(0)
        for j in 1...n {
            let next = point(Double(j)/Double(n))
            let dx = (next.x-prev.x)*0.4
            path.addCurve(to:next,control1:CGPoint(x:prev.x+dx,y:prev.y),
                          control2:CGPoint(x:next.x-dx,y:next.y))
            prev = next
        }
    }

    func shortWall(_ path: inout Path, anchor: Double, belly: Double, from: Double, to: Double) {
        let dy = (to-from)*0.5
        let middle = from+dy
        path.addCurve(to:CGPoint(x:belly,y:middle),
                      control1:CGPoint(x:anchor,y:from+dy*0.23),
                      control2:CGPoint(x:belly,y:middle-dy*0.49))
        path.addCurve(to:CGPoint(x:anchor,y:to),
                      control1:CGPoint(x:belly,y:middle+dy*0.49),
                      control2:CGPoint(x:anchor,y:to-dy*0.23))
    }

    // A laminate of bowed surfaces. Their radii diverge at the corners,
    // collecting the reflected spectrum in deep, curved crescents.
    func shape(_ depth: Double) -> Path {
        let u = scale
        let breathe = mix*sin(turn + depth*2.7 + seed)
        let outer = rimInset
        let inner = faceInset
        let y = outer + (inner-outer)*depth
        let x = u*(0.48 + 0.56*press)
        var r = frame.insetBy(dx:x,dy:y)
        let border = small ? 3.4*u : (compact ? 2.23*u+1.5*mix : u*(3.7+2.2*mix))
        let sideSpace = min(21.5,slot.width*0.43)
        let left = compact ? min(border,slot.midX-quietRadius-r.minX) : small ? border : (side ? min(border,slot.midX-sideSpace-r.minX) : min(5.2,slot.minX-2.2-r.minX))
        let right = compact ? min(border,r.maxX-slot.midX-quietRadius) : small ? border : (side ? min(border,r.maxX-slot.midX-sideSpace) : min(5.2,r.maxX-slot.maxX-0.9))
        r.origin.x += left*depth
        r.size.width -= (left+right)*depth
        let limit = min(r.width,r.height)*0.49
        let bend = (small ? 0.55 : 0.92) + 0.58*swell
        func radius(_ i: Double) -> Double {
            let drift = 1.6*sin(seed+i*1.7) + 1.7*breathe*sin(i+2)
            let core = side ? 10.5 + 6.2*depth : 10.4 + 1.5*depth
            let rad = (compact ? 7.5 + 3.8*depth : core) + 1.6*swell + drift
            let innerLimit = (side ? 13.05 : (i == 0 ? 9.5 : (i == 3 ? 8.4 : 10.2))) * min(1.6,u)
            let cap = small || compact ? limit : innerLimit + 14*(1-depth)
            return max(0,min(limit, cap, u*rad))
        }
        let tl = radius(0), tr = radius(1), br = radius(2), bl = radius(3)
        let a = r.minX, b = r.maxX, top = r.minY, bot = r.maxY
        let pull = 1.06 * (1 - depth)
        let l = a - pull*leftBow
        let h = b - pull*rightBow
        let span = max(0,r.width-max(tl+tr,bl+br))
        let sag = min(span*0.048,u*bend*(1-depth*(side ? 0.88 : 0.84)))
        let k = 0.56 + 0.063*depth + 0.02*cos(seed)
        var p = Path()
        p.move(to: CGPoint(x:l+tl,y:top+sag))
        wall(&p,from:l+tl,to:h-tr,y:top,sag:sag,depth:depth,lower:false)
        p.addCurve(to: CGPoint(x:h,y:top+tr),
                   control1: CGPoint(x:h-tr*(1-k),y:top+sag),control2: CGPoint(x:h,y:top+tr*(1-k)+sag))
        shortWall(&p,anchor:h,belly:b,from:top+tr,to:bot-br)
        p.addCurve(to: CGPoint(x:h-br,y:bot-sag),control1: CGPoint(x:h,y:bot-br*(1-k)-sag),
                   control2: CGPoint(x:h-br*(1-k),y:bot-sag))
        wall(&p,from:h-br,to:l+bl,y:bot,sag:sag,depth:depth,lower:true)
        p.addCurve(to: CGPoint(x:l,y:bot-bl),control1: CGPoint(x:l+bl*(1-k),y:bot-sag),
                   control2: CGPoint(x:l,y:bot-bl*(1-k)-sag))
        shortWall(&p,anchor:l,belly:a,from:bot-bl,to:top+tl)
        p.addCurve(to: CGPoint(x:l+tl,y:top+sag),control1: CGPoint(x:l,y:top+tl*(1-k)+sag),
                   control2: CGPoint(x:l+tl*(1-k),y:top+sag))
        p.closeSubpath()
        return p
    }

    // A broad tongue folds back into the previous colour. The two edges
    // circulate in opposite directions while the wall itself holds still.
    func eddies(_ g: inout GraphicsContext, rim: Path) {
        guard !small else { return }
        var skin = g
        skin.clip(to:rim)
        let count = max(1,Int((slot.width/(57*min(1.7,frame.height/44))).rounded()))
        let pitch = frame.width / Double(count)
        let palette = [0xff4093,0xffdf42,0x00d4d6,0x8875ff,0xff599b,0xffec6b,0x21e6ce]
        for lower in [false,true] {
            let phase = turn + seed + (lower ? 3.3 : 0.0)
            for j in 0..<count {
                let drift = phase + 2.17*Double(j)
                let x = pitch*(Double(j)+0.5+0.19*sin(drift))
                let length = pitch*(0.45+0.09*cos(drift+seed))
                let height = max(1.5,faceInset-rimInset + (compact || side ? 0 : 0.97*scale))
                func p(_ dx: Double, _ dy: Double) -> CGPoint {
                    let along = x + dx*length
                    let across = rimInset + height*dy
                    return CGPoint(x: lower ? frame.maxX-along : frame.minX+along,
                                   y: lower ? frame.maxY-across : frame.minY+across)
                }
                let lift = 0.21*sin(drift)
                var curl = Path()
                curl.move(to:p(-1.15,1.36))
                curl.addCurve(to:p(0.14,0.13),control1:p(-0.49,1.04),control2:p(-0.5,0.03+lift))
                curl.addCurve(to:p(0.02,0.70+lift),control1:p(0.74,0.14),control2:p(0.39,1.02+lift))
                curl.addCurve(to:p(0.18,0.48),control1:p(-0.15,0.52+lift),control2:p(0.14,0.31))
                curl.addCurve(to:p(-0.50,1.18),control1:p(-0.17,0.23),control2:p(-0.18,0.96))
                curl.closeSubpath()
                let index = (j*2 + Int(seed*2) + (lower ? 2 : 0)) % palette.count
                let tint = Color(film:palette[index])
                let flash = Color(film:palette[(index+1)%palette.count])
                skin.opacity = 0.35 + 0.64*mix
                skin.fill(curl,with:.linearGradient(Gradient(colors:[tint.opacity(0),tint,flash,tint]),
                              startPoint:p(-0.86,0.6),endPoint:p(0.50,0.28)))
                skin.stroke(curl,with:.radialGradient(Gradient(colors:[.white.opacity(0.92),.clear]),
                            center:p(0.12,0.55),startRadius:0,endRadius:length*0.53),lineWidth:scale*(0.48+0.32*mix))
            }
        }
    }

    func draw(_ g: inout GraphicsContext) {
        guard min(frame.width,frame.height) > 4 else { return }
        let u = scale
        let rim = shape(0)
        let top = CGPoint(x: frame.midX, y:frame.minY)
        let base = CGPoint(x:frame.midX,y:frame.maxY)
        func light(_ shades: [Int]) -> GraphicsContext.Shading {
            .linearGradient(Gradient(colors:shades.map { Color(film:$0) }), startPoint:top, endPoint:base)
        }
        g.fill(rim, with: light([0x847594,0xad91bd,0x95c6d2,0x9484b2,0x776289]))
        let stops = [0xff228a,0xffadc6,0xffed72,0xa9ffe7,0x00c4ec,0x8575ef,0xff58b8,
                     0xff9c77,0xfff686,0x47ebca,0x65bfff,0xb682f1,0xff228a]
        let spectral = Gradient(colors:stops.map { Color(film:$0) })
        let angle = seed*0.43 + turn
        let wide = !small && slot.width > frame.height*1.4
        for depth in [0.06,0.48,0.84] {
            let layer = shape(depth)
            let a = angle + depth*(2.7 + 0.58*mix*sin(turn+seed))
            var film = g
            let stretch = wide ? frame.width/frame.height : 1.0
            film.translateBy(x:centre.x,y:centre.y)
            film.scaleBy(x:stretch,y:1)
            let transform = CGAffineTransform(a:1/stretch,b:0,c:0,d:1,tx:-centre.x/stretch,ty:-centre.y)
            let focus = CGPoint(x:3*u*sin(seed+turn),y:2*u*cos(seed-turn))
            film.fill(layer.applying(transform), with:.conicGradient(spectral,center:focus,angle:.radians(a)))
            var glaze = g
            glaze.opacity = (1-mix)*(compact ? 0.08 : 0.41)
            glaze.fill(layer,with:.color(.white))
        }
        eddies(&g,rim:rim)
        if mix > 0 && !small {
            var refraction = g
            refraction.clip(to:rim)
            refraction.opacity = mix * 0.90
            for right in [false,true] {
                let x = right ? frame.maxX : frame.minX
                let point = CGPoint(x:x,y:frame.midY+3*unit*sin(turn))
                let tint = Color(film:right ? 0x00bddd : 0xff3b93)
                refraction.stroke(rim,with:.radialGradient(Gradient(colors:[tint,.clear]),
                                  center:point,startRadius:2*unit,endRadius:frame.height*0.39),lineWidth:unit*4)
            }
        }
        g.stroke(rim,with: light([0xfeffff,0xa584b8,0x796492]),lineWidth:u*(compact ? 0.48 : 0.88))
        var reflections = g
        reflections.clip(to:rim)
        for lower in [false,true] {
            let start = lower ? CGPoint(x:frame.maxX-(wide ? 16 : 9)*u,y:frame.maxY-5*u) :
                CGPoint(x:frame.minX+(wide ? 15 : 8.5)*u,y:frame.minY+5.5*u)
            let length = (compact ? 7.25 : (lower ? 10.0 : 12.0)) + 1.85*cos(seed)
            let path = shape(lower ? 0.46 : 0.50)
            reflections.stroke(path,with:.radialGradient(Gradient(colors:[Color(film:0x674598).opacity(0.51),.clear]),
                               center:start,startRadius:3*u,endRadius:1.22*length*u),lineWidth:u*(lower ? 4.0 : 6.6))
            reflections.stroke(path,
                               with:.radialGradient(Gradient(colors:[.white,.white,.white.opacity(0)]),
                               center:start,startRadius:2.8*u,endRadius:length*u),
                               lineWidth:u*(compact ? 1.3 : (lower ? 2.2 : 3.75)))
        }
        let face = shape(1)
        if !small && !compact {
            let shine = CGPoint(x:frame.minX + (wide ? 7.5 : 6.0)*u,y:frame.minY+7.6*u)
            g.stroke(face, with: .radialGradient(Gradient(colors: [.white, .white, .white.opacity(0)]),
                center:shine, startRadius:0, endRadius:(10.0+2.0*sin(seed))*u),lineWidth:3.0*u)
        }
        g.fill(face, with: light([0xa3d8ef,0xf6faff,0xfffeff,0xfff6fd,0xcebbef]))
        if compact {
            var edge = g
            edge.clip(to:face, options:.inverse)
            edge.stroke(face,with:.conicGradient(spectral,center:centre,angle:.radians(angle+1.9)),lineWidth:u*1.72)
        } else {
            g.stroke(face,with: light([0xffffff,0xe9edff,0xffffff]),lineWidth: u*0.45)
        }
    }
}
