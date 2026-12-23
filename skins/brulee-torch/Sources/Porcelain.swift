import SwiftUI

func cc(_ hex: Int, _ alpha: Double = 1) -> Color {
    Color(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255,
          blue: Double(hex & 255)/255, opacity: alpha)
}

func ramp(_ stops: [(Double,Int)]) -> Gradient {
    Gradient(stops: stops.map { .init(color: cc($0.1), location: $0.0) })
}

func unit(_ v: Double) -> Double { max(0,min(1,v)) }

struct Grain {
    var seed: UInt64
    mutating func next() -> Double {
        seed = 6364136223846793005 &* seed &+ 1442695040888963407
        return Double(seed >> 32) / 4294967296
    }
}

struct RimPoint {
    var x, y, nx, ny: Double
    func offset(_ outward: Double = 0, _ along: Double = 0) -> CGPoint {
        CGPoint(x:x + nx*outward - ny*along, y:y + ny*outward + nx*along)
    }
}

// Clockwise arc length, beginning at the left end of the top straight.
// All ridges, the meniscus, and the torch share this coordinate system.
struct Mould: Equatable {
    var face: CGRect
    var radius: Double
    var lipX, lipY, pitch: Double
    var seed: Int
    var side = false
    var control = false
    var flutedEnds = false
    var leadingLip: Double? = nil
    var w: Double { face.width - 2*radius }
    var h: Double { face.height - 2*radius }
    var bend: Double { radius * .pi / 2 }
    var half: Double { w + h + 2*bend }
    var length: Double { 2*half }
    var corners: [Double] { [w+bend*0.5,half-bend*0.5,half+w+bend*0.5,length-bend*0.5] }

    func point(_ distance: Double) -> RimPoint {
        var d = distance.truncatingRemainder(dividingBy:length)
        if d < 0 { d += length }
        let sign = d >= half ? -1.0 : 1.0
        if sign < 0 { d -= half }
        var x,y,nx,ny: Double
        if d < w {
            x = d-w/2; y = -face.height/2; nx = 0; ny = -1
        } else if d < w+bend {
            let a = (d-w)/radius
            nx = sin(a); ny = -cos(a); x = w/2 + radius*nx; y = -h/2 + radius*ny
        } else if d < w+bend+h {
            x = face.width/2; y = d-w-bend-h/2; nx = 1; ny = 0
        } else {
            let a = (d-w-bend-h)/radius
            nx = cos(a); ny = sin(a); x = w/2 + radius*nx; y = h/2 + radius*ny
        }
        return RimPoint(x:face.midX+sign*x, y:face.midY+sign*y, nx:sign*nx, ny:sign*ny)
    }
    func round(_ inset: Double = 0) -> Path {
        Path(roundedRect: face.insetBy(dx: inset,dy: inset),cornerRadius:max(0,radius-inset))
    }
    func edge(_ p: RimPoint, _ amount: Double) -> CGPoint {
        let width = p.nx < 0 ? (leadingLip ?? lipX) : lipX
        return CGPoint(x:p.x + p.nx*width*amount, y:p.y + p.ny*lipY*amount)
    }

    static func tile(_ r: CGRect, side: Bool, index: Int) -> Mould {
        let scale = max(0.65,min(1.45,(side ? r.width : r.height)/65))
        let insetX = side ? 6.5*scale : -0.22
        let gaugeSize = side ? r.height < r.width*0.83 : r.width < r.height*1.4
        let insetY = (gaugeSize ? 3.1 : (side ? 4.7 : 4.2))*scale
        let f = r.insetBy(dx:insetX,dy:insetY)
        return Mould(face:f,radius:min(min(f.width,f.height)*0.32,17*scale),
                     lipX:side ? insetX+min(1.1,max(0,r.minX-1.8)) : 3.75,
                     lipY:side ? insetY-0.9 : insetY+min(4.1,max(0,r.minY-1.9)),
                     pitch:(side ? 17.5 : 17)*scale,seed:43+index*753,side:side,flutedEnds:!side,
                     leadingLip: !side && index == 0 ? max(3.75,min(10,f.minX-1.9)) : nil)
    }
}

extension GraphicsContext {
    func wash(_ path: Path, _ colors: [(Double,Int)], _ rect: CGRect) {
        fill(path,with:.linearGradient(ramp(colors),startPoint:CGPoint(x:rect.midX,y:rect.minY),
                                       endPoint:CGPoint(x:rect.midX,y:rect.maxY)))
    }
    func spot(_ p: CGPoint, _ rx: Double, _ ry: Double, _ color: Color) {
        fill(Path(ellipseIn:CGRect(x:p.x-rx,y:p.y-ry,width:rx*2,height:ry*2)),with:.color(color))
    }
}

extension Mould {
    // The short sides have their own mould. Each groove sits at the
    // junction of two lobes, regardless of the length of the panel.
    var endLength: Double { 2*bend+h }
    var endCount: Int { max(6,Int((endLength/(pitch*0.56)).rounded())) }
    var endStep: Double { endLength/Double(endCount) }

    func endPoint(_ i: Int, _ t: Double) -> CGPoint {
        let p = point(Double(i)*half + w + t*endStep)
        // Keep the joined left edge flush with the bar.
        let indent = i == 1 && leadingLip != nil ? 0 : 0.41*p.nx*p.nx
        let groove = pow(abs(cos(.pi*t)), 4)
        return edge(p,1-indent*groove)
    }

    var wall: Path {
        let r = face.insetBy(dx:-lipX,dy:-lipY)
        guard flutedEnds else {
            return Path(roundedRect:r,cornerSize:CGSize(width:radius+lipX,height:radius+lipY))
        }
        var outline = Path()
        outline.move(to:edge(point(0),1))
        for i in 0...1 {
            for j in 0...(endCount*10) {
                outline.addLine(to:endPoint(i,Double(j)/10))
            }
        }
        outline.closeSubpath()
        return outline
    }

    func porcelain(_ g: GraphicsContext) {
        let ceramic = wall
        let outside = ceramic.boundingRect
        var clay = g
        clay.clip(to:ceramic)
        clay.wash(ceramic,[(0,0xfffef9),(0.54,0xfffbf3),(1,0xeee0cc)],outside)
        // One continuous bevel. The sugar covers the inside half of these strokes.
        let thickness = max(lipX,lipY)
        for (fraction,ink) in [(0.93,0xfffef9),(0.57,0xfaf2e5),(0.31,0xf2e6d5),(0.15,0xe5d5c0)] {
            clay.stroke(round(),with:.color(cc(ink)),lineWidth:2*thickness*fraction)
        }
        var random = Grain(seed:UInt64(seed+7))
        var grooves = Path()
        var ends = Path()
        var ridges = Path()
        if flutedEnds {
            for i in 0...1 {
                let origin = Double(i)*half+w
                for j in 0...endCount {
                    let t = Double(j)
                    let p = point(origin+t*endStep)
                    ends.move(to:p.offset(-0.2))
                    ends.addLine(to:endPoint(i,t))
                    if j < endCount {
                        let crest = point(origin+(t+0.5)*endStep)
                        ridges.move(to:crest.offset(0.35))
                        ridges.addLine(to:edge(crest,1))
                    }
                }
            }
            clay.stroke(ridges,with:.color(cc(0xfffefa,0.93)),lineWidth:endStep*0.55)
            let groove = StrokeStyle(lineWidth:2.25,lineCap:.round)
            clay.stroke(ends,with:.color(cc(0xd8cfc6,0.45)),lineWidth:4.6)
            clay.stroke(ends,with:.color(cc(0xd8cfc6)),style:groove)
        }
        let run = flutedEnds ? w : length
        let count = flutedEnds ? max(1,Int((run/pitch).rounded())) :
            max(6,Int(((length + .pi*(lipX+lipY)*0.58)/pitch).rounded()))
        let spacing = run/Double(count)
        for i in 0..<(flutedEnds ? count*2 : count) {
            if flutedEnds && i%count == 0 { continue }
            let start = flutedEnds && i >= count ? half : 0
            let d = start+spacing*(Double(i%count) + 0.23*(random.next()-0.5))
            let p = point(d)
            let lean = (random.next()-0.5)*1.6
            grooves.move(to:p.offset(-0.2))
            grooves.addQuadCurve(to:edge(point(d+lean),1.04),control:edge(point(d+lean*0.28+0.7),0.53))
        }
        // Feather a single shallow channel between the broad white flutes.
        let width = control ? 0.83 : min(1.42,0.09*pitch)
        for (extent,alpha) in [(4.6,0.14),(3.1,0.24),(1.95,0.42),(1.0,0.95)] {
            clay.stroke(grooves,with:.color(cc(0xd8cfc6,alpha)),lineWidth:width*extent)
        }
    }

    func custard(_ g: GraphicsContext, base: Bool) {
        let surface = round()
        if base {
            g.wash(surface,[(0,0xc6771c),(0.14,0xffc248),(0.49,0xffe58b),(0.84,0xffc644),(1,0xc5651d)],face)
        } else {
            g.wash(surface,[(0,0xffdb83),(0.14,0xffecae),(0.43,0xfff3c5),(0.8,0xffebad),(1,0xffd471)],face)
        }
        var layer = g
        layer.clip(to:surface)
        let k = control ? 0.48 : 1.0
        for (width, ink, opacity) in [(13.0,0xfaa721,0.12),(7.0,0xf7a113,0.24),(3.2,0xb5590e,0.39),(1.4,0x83390e,0.53)] {
            layer.stroke(surface,with:.color(cc(ink,opacity)),lineWidth:width*k)
        }
        if control { return }
        var random = Grain(seed:UInt64(seed))
        var d = random.next()*6
        while d < length {
            let p = point(d)
            let depth = random.next()
            let pos = p.offset(-0.6-depth*depth*(base ? 15 : 6))
            let size = 0.48+random.next()*0.86
            let dark = random.next() < 0.36
            layer.spot(pos,size, size*(0.44+0.6*random.next()),cc(dark ? 0x63250b : 0xfffcdb, dark ? 0.59:0.87))
            d += 1+random.next()*(base ? 3:6)
        }
        if base {
            // Vanilla flecks in the exposed channels and around the controls.
            for _ in 0..<Int(face.width*face.height/80) {
                let pos = CGPoint(x:face.minX+random.next()*face.width,y:face.minY+random.next()*face.height)
                layer.spot(pos,0.5+random.next()*0.8,0.5+random.next()*0.45,cc(0x763108,0.55))
            }
        } else {
            for _ in 0..<Int(face.width*face.height/105) {
                let pos = CGPoint(x:face.minX+random.next()*face.width,y:face.minY+random.next()*face.height)
                layer.spot(pos,0.38+random.next()*0.5,0.5,cc(0x854611,0.16))
            }
        }
    }
}
