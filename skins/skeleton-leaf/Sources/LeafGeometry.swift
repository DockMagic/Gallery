import SwiftUI

func mix(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint {
    CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
}

func span(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
    hypot(a.x - b.x, a.y - b.y)
}

struct Variation {
    var seed: UInt64
    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 32) / 4294967296
    }
}

// Sample by distance so the grain doesn't bunch at the shoulder of a long leaf.
struct Contour {
    var points: [CGPoint]
    var distances: [CGFloat] = [0]
    var length: CGFloat { distances.last ?? 0 }

    init(tip: CGPoint, first: CGPoint, second: CGPoint, shoulder: CGPoint, crest: CGPoint) {
        points = [tip]
        var previous = tip
        for i in 1...24 {
            let t = CGFloat(i) / 24
            let a = mix(tip, first, t)
            let b = mix(first, second, t)
            let c = mix(second, shoulder, t)
            let p = mix(mix(a,b,t), mix(b,c,t), t)
            distances.append(length + span(previous, p))
            points.append(p)
            previous = p
        }
        if shoulder != crest {
            let horizontal = abs(crest.x-shoulder.x) > abs(crest.y-shoulder.y)
            let mid = mix(crest,shoulder,0.61)
            let control = horizontal ? CGPoint(x:mid.x,y:crest.y) : CGPoint(x:crest.x,y:mid.y)
            for i in 1...12 {
                let t = CGFloat(i) / 12
                let p = mix(mix(shoulder, control, t), mix(control, crest, t), t)
                distances.append(length + span(previous,p))
                points.append(p)
                previous = p
            }
        }
    }

    func at(_ fraction: CGFloat) -> CGPoint {
        let d = max(0, min(1, fraction)) * length
        for i in 1..<distances.count where distances[i] >= d {
            return mix(points[i-1], points[i], (d - distances[i-1]) / max(0.001, distances[i] - distances[i-1]))
        }
        return points.last ?? .zero
    }
}

struct LeafSpace: Equatable {
    let rect: CGRect
    let vertical: Bool
    let half, breadth, innerHalf, innerBreadth, scale: CGFloat
    let compact: Bool

    init(rect: CGRect, vertical: Bool, extensionAtTip: CGFloat, extensionAtSide: CGFloat) {
        self.rect = rect
        self.vertical = vertical
        let x = (vertical ? rect.height : rect.width) / 2
        let y = (vertical ? rect.width : rect.height) / 2
        scale = min(1.6, max(0.55, y / 33))
        compact = x < y * 1.32
        half = x + extensionAtTip
        breadth = y + extensionAtSide
        if compact {
            // A softly squared window leaves enough room for the dial.
            innerHalf = half - min(half*0.24, max(5.4, (vertical ? 6.5 : 7.5)*scale))
            innerBreadth = y - (vertical ? 7.4 : 4.65)*scale
        } else {
            innerHalf = half - min(half*0.23, max(5.05, (vertical ? 7.2 : 5.22)*scale))
            innerBreadth = y - (vertical ? 6.45 : 8.45)*scale
        }
    }

    func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
        CGPoint(x: rect.midX + (vertical ? y : x), y: rect.midY + (vertical ? x : y))
    }

    func arc(end: CGFloat, flank: CGFloat, outer: Bool) -> Contour {
        let a = outer ? half : innerHalf
        let b = outer ? breadth : innerBreadth
        func p(_ u: CGFloat, _ v: CGFloat) -> CGPoint { point(end * (a-u), flank * v * b) }
        if compact {
            if outer {
                // Each side sweeps all the way from apex to crest.
                return Contour(tip:p(0,0),first:p(a*0.305,0.465),
                               second:p(a*0.354,1),shoulder:p(a,1),crest:p(a,1))
            }
            return Contour(tip:p(0,0),first:p(0,0.585),
                           second:p(a*0.391,1),shoulder:p(a,1),crest:p(a,1))
        }

        if outer {
            // One uninterrupted diagonal from the long edge to the stalk.
            let inset = min(a*0.67, max(12,min(16,0.445*b)))
            let rise = 1 - min(0.094,(a-inset)/b*0.08)
            return Contour(tip:p(0,0),first:p(inset*0.353,0.349),
                           second:p(inset*0.464,rise-0.035),
                           shoulder:p(inset,rise),crest:p(a,1))
        }
        let inset = min(a, vertical ? b : b*0.61)
        return Contour(tip:p(0,0),first:p(0,vertical ? 0.66 : 0.792),
                       second:p(inset*(vertical ? 0.38 : 0.20),0.96),
                       shoulder:p(inset,0.97),crest:p(a,1))
    }

    func outline(outer: Bool) -> Path {
        var pts = [CGPoint]()
        for sign: CGFloat in [1,-1] {
            pts += arc(end: sign, flank: sign, outer: outer).points
            pts += arc(end: -sign, flank: sign, outer: outer).points.reversed()
        }
        var path = Path()
        path.addLines(pts)
        path.closeSubpath()
        return path
    }
}

// A shared network of three-way junctions. The next row reuses the
// lower walls of the previous one, even across the centre of a leaf.
struct Tissue {
    struct Polygon {
        let vertices: [CGPoint]
        let center: CGPoint
        let tone: CGFloat
    }
    var net = Path()
    var polygons = [Polygon]()

    init(size: CGSize, vertical: Bool) {
        var random = Variation(seed: vertical ? 719 : 291)
        let pitch: CGFloat = vertical ? 4.92 : 4.53
        let step = pitch * 0.87
        let rows = Int(ceil(size.height / step)) + 6
        let cols = Int(ceil(size.width * 2 / pitch)) + 12
        var previous = [CGPoint]()
        for row in 0...rows {
            var current = [CGPoint]()
            let phase = 0.30 * sin(CGFloat(row) * 0.94)
            for col in 0...cols {
                let sign: CGFloat = (row + col).isMultiple(of: 2) ? 1 : -1
                let x = (CGFloat(col - 6) * 0.5 + phase + 0.46 * (random.next()-0.5)) * pitch
                let y = (CGFloat(row - 3) + sign * 0.17 + 0.43 * (random.next()-0.5)) * step
                let point = CGPoint(x:x + 1.8*sin(0.075*y+0.047*x),
                                    y:y + 2.1*sin(0.096*x+0.053*y) + 0.86*cos(0.15*x-0.12*y))
                current.append(point)
                if sign < 0 && row > 0 {
                    net.move(to: previous[col])
                    net.addLine(to:point)
                    if col >= 2 {
                        let vertices = [previous[col-2],previous[col-1],previous[col],
                                        point,current[col-1],current[col-2]]
                        polygons.append(Polygon(vertices: vertices,
                            center: mix(previous[col-1],current[col-1],0.5), tone: random.next()))
                    }
                }
            }
            net.addLines(current)
            previous = current
        }
    }
}

struct VeinCell {
    let shape: Path
    let origin: CGPoint
    let radius: CGFloat
    let arrival: Double
    let tone: CGFloat

    init(_ polygon: Tissue.Polygon, in space: LeafSpace) {
        let center = polygon.center
        let x = space.vertical ? center.y-space.rect.midY : center.x-space.rect.midX
        let y = space.vertical ? center.x-space.rect.midX : center.y-space.rect.midY
        let tip = space.point(x < 0 ? -space.half : space.half, 0)
        let source = polygon.vertices.min { span($0,tip) < span($1,tip) } ?? center
        origin = source
        radius = (polygon.vertices.map { span(source,$0) }.max() ?? 0) + 0.28
        var path = Path()
        path.addLines(polygon.vertices)
        path.closeSubpath()
        shape = path
        tone = polygon.tone
        // Count the bend around the shoulder as part of the journey.
        let run = space.half + 0.65 * space.breadth
        let shoulder = min(1, abs(x) / max(1,min(space.breadth,space.half)*0.82))
        let distance = space.half - abs(x) + 0.65 * (abs(y)*shoulder + space.breadth*(1-shoulder))
        arrival = Double(min(1, max(0, (distance - 3.7 + (tone-0.5)*4.2) / max(1,run-7.4))))
    }
}

struct Leaf {
    let space: LeafSpace
    let outside, face: Path
    var cells = [VeinCell]()
    var ribs = Path()
    var stem = Path()
    var twigs = Path()

    init(_ space: LeafSpace, seed: Int, tissue: Tissue) {
        self.space = space
        outside = space.outline(outer: true)
        face = space.outline(outer: false)
        let bounds = outside.boundingRect.insetBy(dx:-5,dy:-5)
        let core = face.boundingRect.insetBy(dx: space.vertical ? 20 : 22, dy:space.vertical ? 22 : 8)
        for cell in tissue.polygons where bounds.contains(cell.center) {
            // Keep all cells straddling either contour, including tip slivers.
            if core.contains(cell.center) { continue }
            let vein = VeinCell(cell, in:space)
            cells.append(vein)
        }
        var rng = Variation(seed:UInt64(seed+11))
        for end: CGFloat in [-1,1] {
            let depth = space.half-space.innerHalf
            func axis(_ t: CGFloat) -> CGPoint { space.point(end * (space.innerHalf+t*depth),0) }
            stem.move(to:axis(0))
            stem.addLine(to:axis(0.90))
            for flank: CGFloat in [-1,1] {
                let a = space.arc(end:end,flank:flank,outer:false)
                let b = space.arc(end:end,flank:flank,outer:true)
                // A few sweeping laterals run from the window to the leaf margin.
                var flight = 9 + 4*rng.next()
                while flight < a.length - 2 {
                    let u = flight / a.length
                    let offset = min(flight*0.53, 9 + rng.next()*11)
                    let start = a.at(u)
                    let finish = b.at(u-offset/b.length)
                    let control = mix(a.at(u-offset/a.length),b.at(u),0.33)
                    ribs.move(to:start)
                    ribs.addQuadCurve(to:finish,control:control)
                    let split = mix(mix(start,control,0.55),mix(control,finish,0.55),0.55)
                    twigs.move(to:split)
                    twigs.addQuadCurve(to:b.at(u+0.012),control:mix(split,b.at(u-0.035),0.7))
                    flight += (18 + 14*rng.next()) * space.scale
                }
            }
        }
    }
}
