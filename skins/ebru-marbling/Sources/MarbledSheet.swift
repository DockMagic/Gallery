import SwiftUI

// The bath runs along x. All dimensions here are points at a 77 pt spine.
struct MarbledSheet: Equatable {
    let scale: CGFloat
    let side: Bool
    let length: CGFloat

    let wells: [CGRect]

    func section(_ i: Int, tiles: [CGRect], plates: [Paper], size: CGSize) -> CGRect {
        func seam(_ index:Int)->CGFloat {
            if index <= 0 { return 0 }
            if index >= tiles.count { return length }
            let prev = plates[index-1].r
            let next = plates[index].r
            return ((side ? prev.maxY+next.minY : prev.maxX+next.minX)/2).rounded()
        }
        // Neighbouring pulls can share the exposed gutter on a side Dock.
        // These bounds limit the comb only. The ribbons are never cut here.
        let a = side && i > 0 ? plates[i-1].r.maxY : seam(i)
        let b = side && i+1 < plates.count ? plates[i+1].r.minY : seam(i+1)
        let width = b-a
        return side ? CGRect(x:0,y:a,width:size.width,height:width)
                    : CGRect(x:a,y:0,width:width,height:size.height)
    }

    init(_ size: CGSize, side: Bool, wells:[CGRect] = []) {
        self.wells = wells
        self.side = side
        let cross = side ? size.width : size.height
        scale = max(0.76, cross / 77) * (side ? 1.12 : 1)
        length = side ? size.height : size.width
    }

    func point(_ u: CGFloat, _ v: CGFloat) -> CGPoint {
        let x = u * scale
        let y = v * scale
        var p = side ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
        // Displacing the pigment with a clear drop leaves a light centre for
        // the control. The surrounding ribbons follow its circumference.
        if x < 52 || x > length-88 {
            for f in wells {
                let dx = p.x-f.midX
                let dy = p.y-f.midY
                let r = min(f.width,f.height)*0.49
                let d2 = dx*dx+dy*dy
                if d2 < 9*r*r {
                    let expansion = sqrt(1 + r*r/max(0.01,d2)*(1-d2/(9*r*r))) - 1
                    p.x += dx*expansion
                    p.y += dy*expansion
                }
            }
        }
        return p
    }

    // Rake through floating layers of colour, then pull diagonally.
    func comb(_ u: CGFloat, _ v: CGFloat, pulls: [Pull] = []) -> CGPoint {
        let wave = u * 0.158 + 0.89*sin(u*0.051) + 0.51*cos(u*0.107)
        let tooth = sqrt(1.06 + sin(wave))
        let width = 13.2 + 3.8*sin(u*0.073)
        var y = v + (tooth-0.8)*width + 3.6*sin(u*0.087 + v*0.067)
        y += 2.2*cos(u*0.036 - v*0.13)
        // A comb straightens the broad waves as the finer teeth take
        // their place. Work in the original bath coordinates, before
        // the diagonal drift, so that adjacent layers keep their order.
        if !pulls.isEmpty {
            let mix = min(1,max(0,(v-5)/67))
            var strength: CGFloat = 0
            for pull in pulls {
                let top = pull.tension(at: u*scale)
                let bottom = pull.tension(at: (u+49)*scale)
                strength = max(strength, top + (bottom-top)*mix)
            }
            y += (v+7.6-y)*strength
        }
        let x = u + y*0.71 + 6.8*sin(y*0.15 + 0.42*sin(u*0.039))
        // A stylus turns individual fans back into the neighbouring colours.
        let i = ((x-18)/57).rounded()
        let cx = i*57 + 18 + 5*sin(i*5.2)
        let cy = 8 + 7*cos(i*7.8)
        let dx = x-cx
        let dy = y < 37 ? y-cy : y-(side ? 68 : 77)+cy
        let r = 19.0 + 3*cos(i*3.7)
        let strength = max(0,1 - (dx*dx+dy*dy)/(r*r))
        // Release each resting swirl as a whole. Its angle depends on
        // radius alone, so all points on a circle turn together.
        var remaining: CGFloat = 1
        if strength > 0 {
            for pull in pulls { remaining = min(remaining, 1-pull.tension(at: cx*scale)) }
        }
        let a = remaining*strength*strength * (2.6 + cos(i*2.37)) * (y < 37 ? 1 : -1)
        return point(x+dx*(cos(a)-1)-dy*sin(a), y+dy*(cos(a)-1)+dx*sin(a))
    }

    struct Band {
        let color: Color
        let edge: [CGPoint]
        let samples: [CGFloat]
        let level: CGFloat
    }

    // Pigments range from concentrated ink through ochre to bare paper.
    static let recipe: [(CGFloat, Int)] = [
        (7.8,0x122550), (3.3,0x385F8D), (1.8,0xFFE2A0),
        (5.7,0xCB791F), (2.6,0xFFCC61), (3.0,0x76132C),
        (6.4,0xC02238), (2.7,0xFFE8BB), (6.7,0x18234E),
        (2.4,0x547A98), (2.2,0xF9DFB1), (4.5,0xA81A33),
        (1.7,0xFCA057), (4.2,0x181C40), (5.8,0x274B80),
        (2.0,0xFFE6B1), (5.3,0xE9992E), (2.7,0x871734)
    ]

    func bands(from: CGFloat, to: CGFloat) -> [Band] {
        var v: CGFloat = -32
        var i = 0
        var result = [Band]()
        while v <= 110 {
            let (depth, rgb) = Self.recipe[i % Self.recipe.count]
            let start = floor(from / scale - 45 - v * 0.71)
            let end = ceil(to / scale + 45 - v * 0.71)
            var points = [CGPoint]()
            var samples = [CGFloat]()
            var previous = comb(start,v)
            points.append(previous)
            samples.append(start)
            for u in stride(from: start+1, through: end, by: 1.0) {
                let next = comb(u,v)
                // A single unit in the bath may span a long arc after
                // the stylus has turned it. Preserve the original curve.
                let step = max(abs(previous.x-next.x), abs(previous.y-next.y))
                let n = step > 1.8 ? min(16, Int(ceil(step*1.6))) : 1
                for j in 1..<n {
                    let s = u-1+CGFloat(j)/CGFloat(n)
                    points.append(comb(s,v))
                    samples.append(s)
                }
                points.append(next)
                samples.append(u)
                previous = next
            }
            result.append(Band(color: ink(rgb), edge: points, samples: samples, level: v))
            v += depth
            i += 1
        }
        return result
    }
}

func ink(_ hex: Int) -> Color {
    Color(red: Double((hex >> 16) & 255)/255, green: Double((hex >> 8) & 255)/255, blue: Double(hex & 255)/255)
}

// A second comb, confined to the wet margin of one bookplate.
struct Pull {
    let frame: CGRect
    let side: Bool
    let progress: CGFloat
    let press: CGFloat

    private func ease(_ t: CGFloat) -> CGFloat {
        let s = min(1, max(0, t))
        return s*s*(3-2*s)
    }

    // The phase advances once per tooth. A slow variation in pitch
    // gives the same comb a little more room near one end of a plate.
    static func phase(_ x: CGFloat, seed: CGFloat) -> CGFloat {
        (2 * .pi / 10.25)*x + 0.58*sin(0.058*x + seed) + seed
    }

    func tension(at x: CGFloat) -> CGFloat {
        let margin = frame.width/2-abs(x-frame.midX)
        return 0.85*ease(margin/min(26,frame.width*0.4))*ease(progress/0.74)
    }

    // One shared vertical displacement for the whole bath. Round the
    // crests of the triangle wave and bias their tips to the right.
    func stroke(at x: CGFloat, in region: CGRect) -> CGFloat {
        let gap = min(x-region.minX, region.maxX-x)
        let u = x-frame.midX
        let falloff = side ? 1 : ease((gap-2)/12)*ease((frame.width/2+10-abs(u))/10)
        let lag = 0.24*min(1,abs(u)/max(1,frame.width/2))
        let t = ease((progress-lag)/(1-lag))
        let phase = Self.phase(u, seed: 0.45)
        let wave = 0.5 + asin(0.95*cos(phase))/(2*asin(0.95))
        return (11.8*t + 2.2*press)*falloff*wave
    }

    func bend(_ p: CGPoint, in region: CGRect) -> CGPoint {
        guard progress > 0 || press > 0 else { return p }
        let dy = frame.midY - p.y
        let gap = min(p.y-region.minY,region.maxY-p.y)
        let edge = side ? ease((gap-1)/5) : 1
        let radius = min(24,frame.height/2)
        guard radius > 0, edge > 0 else { return p }

        // The blend through the centre has maximum slope 1.5/radius.
        // Capping the travel below radius/1.5 keeps y strictly increasing.
        let amount = min(0.60*radius,stroke(at:p.x,in:region))
        let pull = amount*edge*ease(abs(dy)/radius)
        let y = p.y + (dy < 0 ? -pull : pull)
        // The comb finishes to the right. At a given final depth every
        // colour follows exactly the same turn. The 12 pt taper limits
        // the horizontal slope to well below 1 at either end.
        let margin = min(p.x-region.minX,region.maxX-p.x,frame.width/2+7-abs(p.x-frame.midX))
        let depth = frame.height/2 - abs(y-frame.midY)
        let turn = ease((depth + 0.5)/6.5)
        let x = p.x + 3.6*ease(progress)*ease((margin-2)/12)*turn
        return CGPoint(x:x,y:y)
    }
}

// SwiftUI interpolates a pair of values per tile, so a departing stroke
// can relax while another begins on the very same sheet of pigment.
struct Strokes: VectorArithmetic {
    private var values: [CGFloat] = []
    static let zero = Strokes(hover: nil, press: nil, count: 0, preview: false)

    init(hover: Int?, press: Int?, count: Int, preview: Bool) {
        for i in 0..<count {
            values.append(i == hover ? (preview ? 0.71 : 1) : 0)
            values.append(i == press ? 1 : 0)
        }
    }

    subscript(index: Int) -> CGFloat { values.indices.contains(index) ? values[index] : 0 }

    static func + (lhs: Self, rhs: Self) -> Self {
        var result = Self.zero
        result.values = (0..<max(lhs.values.count,rhs.values.count)).map { lhs[$0] + rhs[$0] }
        return result
    }

    static func - (lhs: Self, rhs: Self) -> Self {
        var difference = rhs
        difference.scale(by: -1)
        return lhs + difference
    }

    mutating func scale(by factor: Double) {
        for i in values.indices { values[i] *= factor }
    }

    var magnitudeSquared: Double { values.reduce(0) { $0 + $1*$1 } }
}

struct Pigment: View, Animatable {
    let bands: [MarbledSheet.Band]
    let sheet: MarbledSheet
    let frames: [CGRect]
    let regions: [CGRect]
    var strokes: Strokes
    var animatableData: Strokes {
        get { strokes }
        set { strokes = newValue }
    }

    var body: some View {
        Canvas { g, _ in
            let active = frames.indices.filter { strokes[2*$0] > 0 || strokes[2*$0+1] > 0 }
            let pulls = active.map {
                Pull(frame: frames[$0], side: sheet.side, progress: strokes[2*$0], press: strokes[2*$0+1])
            }
            var previous = [CGPoint]()
            for band in bands {
                var line = sheet.relaxed(band, pulls: pulls)
                for (pull,i) in zip(pulls,active) {
                    line = pull.deform(line, in: regions[i])
                }
                if !previous.isEmpty {
                    var ribbon = Path()
                    ribbon.addLines(previous + line.reversed())
                    ribbon.closeSubpath()
                    g.fill(ribbon, with: .color(band.color))
                }
                previous = line
            }
        }
    }
}

extension Pull {
    // Sample each segment on the same quarter-point comb grid, in
    // either direction, including where the original ink doubles back.
    func deform(_ points: [CGPoint], in region: CGRect) -> [CGPoint] {
        guard var last = points.first, progress > 0 || press > 0 else { return points }
        var result = [CGPoint]()
        result.reserveCapacity(points.count)
        let low = side ? region.minY : max(region.minX,frame.minX-10)
        let high = side ? region.maxY : min(region.maxX,frame.maxX+10)
        for p in points {
            let u = side ? p.y:p.x
            let v = side ? last.y:last.x
            if max(u,v) >= low && min(u,v) <= high {
                let dx = p.x-last.x
                if abs(dx) > 0.35 {
                    let step: CGFloat = dx > 0 ? 0.25 : -0.25
                    var x = (floor(last.x/step)+1)*step
                    while dx > 0 ? x < p.x : x > p.x {
                        let y = last.y+(p.y-last.y)*((x-last.x)/dx)
                        result.append(bend(CGPoint(x:x,y:y),in:region))
                        x += step
                    }
                }
                result.append(bend(p,in:region))
            } else {
                result.append(p)
            }
            last = p
        }
        return result
    }
}

extension MarbledSheet {
    func relaxed(_ band: Band, pulls: [Pull]) -> [CGPoint] {
        guard !side, !pulls.isEmpty else { return band.edge }
        // Locate the affected arc in the original, ordered bath samples.
        // Even after a curl turns back on itself, these remain monotonic.
        func lowerBound(_ u: CGFloat) -> Int {
            var lo = 0
            var hi = band.samples.count
            while lo < hi {
                let mid = (lo+hi)/2
                if band.samples[mid] < u { lo = mid+1 } else { hi = mid }
            }
            return lo
        }
        var line = band.edge
        var done = 0
        for pull in pulls {
            let first = max(done,lowerBound(pull.frame.minX/scale-92))
            let end = lowerBound(pull.frame.maxX/scale+48)
            guard end > first else { continue }
            for i in first..<end {
                line[i] = comb(band.samples[i],band.level,pulls:pulls)
            }
            done = end
        }
        return line
    }
}
