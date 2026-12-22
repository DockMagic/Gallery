import SwiftUI

extension Lagoon {
    func backdrop(_ g: inout GraphicsContext) {
        let top = CGPoint.zero
        let bottom = CGPoint(x: 0, y: height)
        g.fill(Path(bounds), with: .linearGradient(Gradient(colors: [
            ink(0x53ffed), ink(0x00dfd5), ink(0x00c1c4), ink(0x00abbd), ink(0x0078a0)
        ]), startPoint: top, endPoint: bottom))
        if side {
            g.fill(Path(bounds), with: .linearGradient(Gradient(colors: [
                ink(0x0093ac,0.16), .clear,ink(0x00eff8,0.32),.clear,ink(0x007ba1,0.22)
            ]), startPoint: top, endPoint: CGPoint(x: width,y: 0)))
        }
        // Bands of refracted light just below the surface.
        for j in 0...2 {
            var water = Path()
            let step = CGFloat(49 + j*14) * scale
            var x = -step * (1 - 0.3 * CGFloat(j))
            let y = CGFloat(j*5) * scale
            water.move(to: CGPoint(x: x, y: y))
            while x < width {
                water.addCurve(to: CGPoint(x: x+step, y: y),
                               control1: CGPoint(x: x+step*0.29, y: y+scale*7),
                               control2: CGPoint(x: x+step*0.53, y: y-scale*6))
                x += step
            }
            g.stroke(water, with: .color(ink(0xcafffa,0.81-Double(j)*0.28)), lineWidth: scale*2.8)
        }
        // Layered reef ledges seen through open water.
        for j in 0...2 {
            let run = side ? height : width
            var path = Path()
            let right = j == 1
            func point(_ x: CGFloat, _ d: CGFloat) -> CGPoint {
                if side { return CGPoint(x: right ? width-d : d, y: x) }
                return CGPoint(x: x,y: height-d)
            }
            path.move(to: point(0,0))
            for x in stride(from: CGFloat(0), through: run+6*scale, by: 6*scale) {
                let a = x/scale + CGFloat(j)*83
                let ripple = 8*sin(a/32) + 5*cos(a/18) + 2*sin(a/3.8)
                let d = (CGFloat(28-j*6) + ripple) * scale
                path.addLine(to: point(x, side ? d*0.62 : d*0.78))
            }
            path.addLine(to: point(run,0))
            g.fill(path, with: .color(ink([0x00889d,0x006b8c,0x004268][j],0.35)))
        }
        for j in 0...2 {
            var p = Path()
            p.move(to: CGPoint(x: 0,y: height))
            let baseline = CGFloat(side ? 13 : 10) - CGFloat(j)*3.6
            for x in stride(from: CGFloat(0), through: width+scale*5, by: 5*scale) {
                let a = x/scale + CGFloat(j)*11
                let y = baseline + 2.8*sin(a/27) + 1.5*cos(a/11)
                p.addLine(to: CGPoint(x: x,y: height-scale*y))
            }
            p.addLine(to: CGPoint(x: width,y: height))
            g.fill(p, with: .color(ink([0xf2a450,0xffdf84,0xfff3be][j])))
        }
    }

    func pearls(_ g: inout GraphicsContext, obstacles: [CGRect]) {
        // Keep the control end underwater, with bubbles in its free margins.
        let sites: [(CGFloat,CGFloat,CGFloat)] = side ?
            [(14,10,4.4),(22,16,2.6),(width-13,14,3.4),(8,height-21,3.5),
             (width-7,height-30,3),(width-11,height-38,2)] :
            [(width-12,16,5),(width-17,7,2.5)]
        for (x,y,r) in sites {
            let center = CGPoint(x:x > width/2 ? width-(width-x)*scale : x*scale,
                                 y:y > height/2 ? height-(height-y)*scale : y*scale)
            let radius = r*scale
            let extent = CGRect(origin:center,size:.zero).insetBy(dx:-radius-1,dy:-radius-1)
            guard bounds.insetBy(dx:2,dy:2).contains(extent),
                  (side ? extent.maxY < start || extent.minY > end : extent.minX > end),
                  !obstacles.contains(where: { $0.intersects(extent) }) else { continue }
            bubble(&g,center.x,center.y,radius)
        }
    }

    func rays(_ g: inout GraphicsContext, _ t: Double) {
        let reach = height
        let spacing = (side ? 48 : 108) * scale
        for i in 0...Int(width/spacing)+1 {
            let a = Double(i)*1.93
            let pulse = sin(t*0.61+a)
            let x = spacing * (CGFloat(i)+0.24) + scale*9*pulse
            let drift = reach * ((side ? 0.089 : 0.26) + 0.061*cos(t*0.48+a))
            for j in 0...1 {
                let base = x + CGFloat(j)*25*scale
                let w = CGFloat(j==0 ? 17 : 5)*scale
                var p = Path()
                p.move(to: CGPoint(x: base,y: 0))
                p.addLine(to: CGPoint(x: base+w,y: 0))
                p.addLine(to: CGPoint(x: base+2*w-drift,y: reach))
                p.addLine(to: CGPoint(x: base-w-drift,y: reach))
                g.fill(p, with: .linearGradient(Gradient(colors: [
                    ink(0xf3ffff,(side ? 0.122 : 0.185)+0.035*pulse), ink(0x9efffb,0.0)
                ]), startPoint: .zero,endPoint: CGPoint(x: 0,y: reach)))
            }
        }
    }
}

struct Staghorn: Equatable {
    let root: CGPoint
    let size: CGFloat
    let breadth: CGFloat
    let mirror: CGFloat
    let species: Int
    let side: Bool
    var along: CGFloat { side ? root.y - size*0.48 : root.x }

    // Each fork is joined to its parent below the rounded tip.
    static func branches(_ limbs: [[CGFloat]]) -> Path {
        var p = Path()
        for a in limbs {
            p.move(to: CGPoint(x:a[0],y:a[1]))
            for i in stride(from: 2,to: a.count,by: 4) {
                p.addQuadCurve(to: CGPoint(x:a[i+2],y:a[i+3]), control: CGPoint(x:a[i],y:a[i+1]))
            }
        }
        return p
    }
    static let stems = branches([
        [0,0, -5,-8, 0,-15, 4,-20, 1,-29],
        [-1,-11, -12,-11,-11,-22],
        [1,-7, 14,-7, 13,-18]
    ])
    static let forks = branches([
        [1,-26, -4,-28,-3,-37], [1,-25, 8,-25, 7,-33],
        [-10,-18,-17,-18,-17,-25], [-11,-21,-12,-26,-9,-30],
        [11,-11, 7,-15,8,-19], [13,-17,18,-19,17,-26],
        [13,-17,11,-21,12,-24], [-3,-6,-15,-4,-17,-12]
    ])
    static let lights = branches([
        [-3,-34,-3,-36,-3,-37], [7,-31,7,-32,7,-33],
        [-17,-23,-17,-24,-17,-25], [-10,-28,-10,-29,-9,-30],
        [17,-23,17,-25,17,-26], [8,-18,8,-18,8,-19]
    ])
    // Low, spreading branches follow the sand below the labels.
    static let spray = branches([
        [0,-1, 6,-5,14,-4, 23,-2,26,-10],
        [13,-4,17,-6,17,-10], [21,-5,29,-3,34,-7]
    ])
    static let pigments = [(0xc51658,0xff4178,0xffadb0),(0xd44a0f,0xff8618,0xffdf69),
                           (0x6925c0,0xc462ff,0xf7bbff)]
    func ledge(_ context: inout GraphicsContext) {
        var g = context
        g.translateBy(x: root.x,y: root.y)
        g.scaleBy(x: mirror*breadth/41,y: size/41)
        var shelf = Path()
        shelf.move(to: CGPoint(x:-24,y:-8))
        shelf.addQuadCurve(to: CGPoint(x:9,y:0),control:CGPoint(x:-4,y:-7))
        shelf.addQuadCurve(to: CGPoint(x:-24,y:9),control:CGPoint(x:3,y:4))
        g.fill(shelf,with:.linearGradient(Gradient(colors:[ink(0x047f83),ink(0x003454)]),
                                         startPoint:CGPoint(x:0,y:-7),endPoint:CGPoint(x:0,y:6)))
    }

    func fringe(_ context: inout GraphicsContext, _ bend: CGFloat, scale: CGFloat, sign: CGFloat) {
        var g = context
        g.translateBy(x:root.x,y:root.y)
        g.scaleBy(x:scale*sign,y:scale)
        g.concatenate(CGAffineTransform(a:1,b:0,c:bend,d:1,tx:0,ty:0))
        let (base, hue, tip) = Self.pigments[(species+1)%3]
        let color = GraphicsContext.Shading.linearGradient(Gradient(colors:[ink(base),ink(hue),ink(tip)]),
                                                            startPoint:.zero,endPoint:CGPoint(x:0,y:-12))
        g.stroke(Self.spray,with:color,style:StrokeStyle(lineWidth:4.4,lineCap:.round))
    }

    func draw(_ context: inout GraphicsContext, _ bend: CGFloat) {
        let (base, hue, tip) = Self.pigments[species]
        var g = context
        g.translateBy(x: root.x,y: root.y)
        g.scaleBy(x: mirror*breadth/41,y: size/41)
        g.concatenate(CGAffineTransform(a: 1,b: 0,c: bend,d: 1,tx: 0,ty: 0))
        let body = GraphicsContext.Shading.linearGradient(Gradient(colors:[ink(base),ink(hue),ink(hue),ink(tip)]),
                                                         startPoint: .zero,endPoint: CGPoint(x:0,y:-40))
        func round(_ w: CGFloat) -> StrokeStyle { StrokeStyle(lineWidth:w,lineCap:.round,lineJoin:.round) }
        g.stroke(Self.stems,with:.color(ink(0x49214a,0.6)),style:round(9))
        g.stroke(Self.forks,with:.color(ink(0x49214a,0.5)),style:round(6.8))
        g.stroke(Self.stems,with:body,style:round(7.2))
        g.stroke(Self.forks,with:body,style:round(5.4))
        g.stroke(Self.lights,with:.color(ink(tip)),style:round(3.6))
    }
}

extension Lagoon {
    func gardens(_ tiles: [CGRect] = []) -> [Staghorn] {
        let span = end-start
        guard span > 14, scale > 0 else { return [] }
        var result = [Staghorn]()
        let s = scale
        // Follow the actual tile boundaries, including the corners of wide tiles.
        let stops = tiles.isEmpty ? [start, (start+end)/2, end] :
            [start] + zip(tiles,tiles.dropFirst()).map { (high($0)+low($1))*0.5 } + [end]
        for (i, a) in stops.enumerated() {
            let flip: CGFloat = i.isMultiple(of:2) ? 1 : -1
            let tip = CGFloat([36,41,32,39,34][i%5])*s
            let leading = !side && i == 0
            let breadth = min((leading ? 15 : (side ? 22 : 23))*s, span*0.44)
            let h = min(i == 0 ? 31*s : tip, side ? span*0.65 : depth*0.63)
            let root: CGPoint
            if side {
                let x = breadth*0.56 + s
                let y = min(end-h*0.23, max(start+h, a+h*0.44))
                root = CGPoint(x:flip > 0 ? x : width-x,y:y)
            } else {
                let x = min(end-breadth*0.58,max(start+breadth*0.58,a-1.8*s))
                root = CGPoint(x:x,y:height-5*s)
            }
            result.append(Staghorn(root:root,size:h,breadth:breadth,mirror:flip,species:i%3,side:side))
        }
        // Grow a separate colony in the open water beside the controls.
        if !side, let last = obstacles.max(by:{ $0.maxX < $1.maxX }) {
            let free = width - last.maxX
            let b = min(34*s,(free-3)/1.16)
            if b > 14*s {
                let root = CGPoint(x:width-b*0.58-1,y:height-5*s)
                result.append(Staghorn(root:root,size:36*s,breadth:b,mirror:-1,species:1,side:side))
            }
        }
        return result
    }

    func draw(_ p: Staghorn, in g: inout GraphicsContext, bend: CGFloat) {
        if !side {
            let sign: CGFloat = p.root.x < 40*scale ? 1 : -1
            let room = sign < 0 ? p.root.x : end-p.root.x
            if room > 76*scale && p.root.x <= end {
                p.fringe(&g,bend,scale:scale,sign:sign)
            }
        }
        p.draw(&g,bend)
    }

    func near(_ p: Staghorn, _ r: CGRect) -> Bool {
        distance(p.along, from:r) < 136*scale
    }

    func sway(_ p: Staghorn, _ currents: [(CGRect, CGFloat)], _ t: Double) -> CGFloat {
        var strength: CGFloat = 0
        for (r, weight) in currents {
            strength += weight * ease(1-distance(p.along,from:r)/(136*scale))
        }
        return strength * 0.13 * sin(t*1.54 + p.along/(scale*38))
    }
}
