import SwiftUI

func tone(_ value: Int) -> Color {
    Color(red: Double(value >> 16) / 255, green: Double((value >> 8) & 255) / 255,
          blue: Double(value & 255) / 255)
}

let gilt = [0x88501a, 0xeaa234, 0xffea89, 0xfffccb, 0xe2a22a, 0xa4520e, 0xffda62, 0xfff4ad, 0xb96b15]

func polygon(_ points: [CGPoint]) -> Path {
    var path = Path()
    path.addLines(points)
    path.closeSubpath()
    return path
}

func sheen(_ colors: [Int], _ start: CGPoint, _ end: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(tone)), startPoint: start, endPoint: end)
}

// A staggered, jittered triangular mesh in points. Each crease belongs to
// both neighbouring facets, but the normals on either side are independent.
struct Foil {
    struct Dice {
        var value: UInt64 = 70219
        mutating func next() -> CGFloat {
            value = value &* 6364136223846793005 &+ 1442695040888963407
            return CGFloat(value >> 40) / 16777216
        }
    }

    struct Facet {
        let a, b, c: CGPoint
        let index: Int
        let crease: CGFloat
        var face: Path { polygon([a,b,c]) }
        var ridge: Path {
            let m = CGPoint(x:a.x*0.4 + b.x*0.6, y:a.y*0.4 + b.y*0.6)
            let tip = CGPoint(x:m.x+(c.x-m.x)*crease, y:m.y+(c.y-m.y)*crease)
            return polygon([a,tip,b])
        }
    }

    struct Glint {
        let point: CGPoint
        let size, phase: CGFloat
        let face: Path
        let highlight: Path

        init(on facet: Facet, at point: CGPoint, radius: CGFloat, phase: CGFloat) {
            self.point = point
            self.size = radius
            self.phase = phase
            face = facet.face
            if radius < 2 {
                highlight = Path(ellipseIn: CGRect(x:point.x-radius,y:point.y-radius,
                                                   width:radius*2,height:radius*2))
            } else {
                let tilt = sin(phase*19)*0.35
                highlight = polygon((0..<8).map { i in
                    let angle = CGFloat(i) * .pi/4 + tilt
                    let r = i%2 == 0 ? radius : radius*0.30
                    return CGPoint(x:point.x+cos(angle)*r, y:point.y+sin(angle)*r)
                })
            }
        }

        func intensity(_ seconds: CGFloat) -> CGFloat {
            let angle = 2 * CGFloat.pi * (phase + seconds / (5.8 + phase*3.1))
            let wave = 0.5 + 0.5*cos(angle)
            return wave*wave*wave*wave
        }
    }

    let facets: [Facet]
    let glints: [Glint]
    let bounds: CGRect
    init(length: CGFloat, breadth: CGFloat, side: Bool) {
        let step: CGFloat = side ? 11.2 : 10
        let rows = max(2,Int((breadth/(step*0.87)).rounded()))
        let pitch = breadth/CGFloat(rows)
        let columns = max(2, Int(ceil(length/step))+3)
        var dice = Dice()
        var faces = [Facet]()
        var lights = [Glint]()
        var lastLight: [CGFloat] = [-20,-20]
        var lastStar: [CGFloat] = [-50,-50]
        var line = [CGPoint]()
        for col in 0..<columns {
            var next = [CGPoint]()
            for row in 0...rows {
                let x = (CGFloat(col)-1 + (row%2 == 0 ? 0.48 : 0) + (dice.next()-0.5)*0.71)*step
                let y = CGFloat(row)*pitch + (dice.next()-0.5)*pitch*0.68
                next.append(CGPoint(x:x,y:row == 0 ? -0.5 : row == rows ? breadth+0.5 : y))
            }
            if col > 0 {
                for row in 0..<rows {
                    let a = line[row], b = next[row], c = next[row+1], d = line[row+1]
                    let across = row%2 == 0
                    let triangles = across ? [(a,c,b),(c,a,d)] : [(b,d,a),(d,b,c)]
                    let shade = Int(dice.next()*4)
                    for (j,tri) in triangles.enumerated() {
                        let index = (shade + (j == 0 ? 0 : 2) + (dice.next() < 0.2 ? 1 : 0))%4
                        let f = Facet(a:tri.0,b:tri.1,c:tri.2,index:index,crease:0.055+dice.next()*0.22)
                        faces.append(f)
                        guard row == 0 || row == rows-1 else { continue }
                        let bank = row == 0 ? 0 : 1
                        let tip = row == 0 ? (across ? c : d) : (across ? a : b)
                        let key = tip.x
                        if key-lastLight[bank] > 13 && dice.next() < 0.45 {
                            let star = key-lastStar[bank] > (side ? 28 : 57) && dice.next() < (side ? 0.75 : 0.58)
                            let radius = star ? (side ? 3.6 : 5.5) + (side ? 0.65 : 1.7)*dice.next() : 1.1 + 0.7*dice.next()
                            let inset = max(radius+0.93, (side ? 3.0 : 5.4)+dice.next()*(side ? 1.2 : 2))
                            let p = CGPoint(x:key, y:bank == 0 ? inset : breadth-inset)
                            lights.append(Glint(on:f, at:p, radius:radius, phase:dice.next()))
                            lastLight[bank] = key
                            if star { lastStar[bank] = key }
                        }
                    }
                }
            }
            line = next
        }
        bounds = CGRect(x:0,y:0,width:length,height:breadth)
        facets = faces
        glints = lights
    }

    static let reflections = [
        [0x00341f,0x00784b,0x001f18],
        [0x00965d,0x005634,0x009258],
        [0x49f5af,0x00ae68,0x006139],
        [0x00aa62,0x42ed98,0xb9ffdb]
    ].map { Gradient(colors: $0.map(tone)) }

    func draw(_ g: inout GraphicsContext) {
        g.fill(Path(bounds),with:.color(tone(0x00603f)))
        for f in facets {
            let edge = CGPoint(x:(f.a.x+f.b.x)*0.5, y:(f.a.y+f.b.y)*0.5)
            g.fill(f.face,with:.linearGradient(Self.reflections[f.index],startPoint:edge,endPoint:f.c))
            let light = f.index == 1 || f.index == 3
            g.fill(f.ridge,with:.color(light ? tone(0xc7ffed).opacity(0.74) : tone(0x001c17).opacity(0.75)))
        }
    }

    func sparkle(_ g: inout GraphicsContext, time: CGFloat, range: ClosedRange<CGFloat>) {
        for light in glints where range.contains(light.point.x) {
            let level = light.intensity(time)
            if level > 0.015 {
                g.fill(light.face,with:.color(tone(0xc5ffe6).opacity(0.83*level)))
            }
            let floor = light.size > 2 ? 0.62 : 0.23
            if light.size > 2 {
                g.stroke(light.highlight,with:.color(tone(0x003d2a).opacity(0.28+0.5*level)),style:.init(lineWidth:1.4,lineJoin:.round))
            }
            g.fill(light.highlight,with:.color(.white.opacity(floor+(1-floor)*level)))
            if level > 0.18 {
                let radius = min(2.1,light.size*0.58)
                let core = CGRect(x:light.point.x-radius, y:light.point.y-radius, width:radius*2, height:radius*2)
                g.fill(Path(ellipseIn:core),with:.color(.white.opacity(level)))
            }
        }
    }
}
