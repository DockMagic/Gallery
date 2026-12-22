import DockMagicKit
import SwiftUI

struct PointCloudSkin: DockSkin {
    let id = "point-cloud"
    let name = "Point Cloud"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: Color.indigo.opacity(0.11),
                   pressed: Color.indigo.opacity(0.2), selected: Color.blue.opacity(0.09),
                   text: .white, secondaryText: Color(red: 0.84, green: 0.88, blue: 1),
                   separator: .white.opacity(0.32))
    }
    func background(_ c: SkinContext) -> some View {
        CloudView(c: c)
    }
}

struct Summit {
    let frame: CGRect
    let start: Double
    let initial: Double
    let target: Double

    func strength(_ now: Double) -> Double {
        let p = min(1, max(0, (now - start) / (target > 0 ? 0.48 : 0.84)))
        return initial + (target - initial) * p*p*(3-2*p)
    }

    func weight(_ x: Double, _ y: Double, _ unit: Double) -> Double {
        let dx = (x-frame.midX) / max(unit*0.31, frame.width*0.29)
        let dy = (y-frame.midY-unit*0.13) / max(unit*0.57, frame.height*0.53)
        return exp(-0.5*(dx*dx+dy*dy))
    }
}

struct CloudView: View {
    let c: SkinContext
    @State private var peaks: [Summit] = []
    @Environment(\.accessibilityReduceMotion) private var reduce
    var focus: CGRect? {
        guard let i = c.pressedIndex ?? c.hoveredIndex, c.tiles.indices.contains(i) else { return nil }
        return c.tiles[i]
    }

    var body: some View {
        ZStack {
            Color.black
            DMAnimation(c, fps: 8) { time in
                let now = Date.timeIntervalSinceReferenceDate
                let active = peaks.isEmpty || reduce
                    ? focus.map { [Summit(frame: $0, start: now, initial: 1, target: 1)] } ?? []
                    : peaks
                Canvas { context, size in
                    context.withCGContext { cg in
                        Terrain.draw(cg, size, c.edge != .bottom, time, active, now)
                    }
                    for rect in c.occupied {
                        let mask = Path(roundedRect: rect, cornerRadius: min(9,rect.height*0.2))
                        context.fill(mask, with: .color(.black.opacity(0.63)))
                    }
                }
            }
            RoundedRectangle(cornerRadius: 13).strokeBorder(Color(white: 0.17), lineWidth: 1)
        }
        .clipShape(RoundedRectangle(cornerRadius: 13))
        .onChange(of: focus, initial: true) { old, new in
            let now = Date.timeIntervalSinceReferenceDate
            var next = peaks.filter { $0.strength(now) > 0 && $0.frame != new }.map {
                $0.target == 0 ? $0 : Summit(frame: $0.frame, start: now, initial: $0.strength(now), target: 0)
            }
            if let new {
                let level = peaks.first { $0.frame == new }?.strength(now) ?? (old == new ? 1 : 0)
                next.append(Summit(frame: new, start: now, initial: level, target: 1))
            }
            peaks = Array(next.suffix(5))
        }
    }
}

enum Terrain {
    static let ramp: [CGColor] = {
        let stops = [(0.025,0.13,0.62),(0.04,0.39,1.0),(0.36,0.55,1.0),
                     (0.73,0.42,0.94),(1.0,0.34,0.51),(1.0,0.51,0.37)]
        return (0...30).map { i in
            let k = min(4,i/6), a = stops[k], b = stops[k+1]
            let p = Double(i-k*6)/6
            return CGColor(red: a.0+(b.0-a.0)*p, green: a.1+(b.1-a.1)*p,
                           blue: a.2+(b.2-a.2)*p, alpha: 1)
        }
    }()

    static func height(_ x: Double, _ z: Double, _ t: Double) -> Double {
        let u = x - t*0.042
        return 0.48 + 0.26*sin(2.58*u + 3.8*z) + 0.17*cos(4.1*u - 4.5*z)
            + 0.09*sin(1.53*u + 8*z)
    }

    static func draw(_ cg: CGContext, _ size: CGSize, _ side: Bool, _ t: Double,
                     _ peaks: [Summit], _ now: Double) {
        let w = size.width, h = size.height, unit = min(w,h)
        let active = peaks.compactMap { peak -> (Summit,Double)? in
            let a = peak.strength(now)
            return a > 0 ? (peak,a) : nil
        }
        var bins = [[CGRect]](repeating: [], count: ramp.count*4)
        var y = unit*0.245
        let pitch = max(2.9, min(4.3,unit/20))
        while y < h + unit*0.48 {
            let z = y/unit
            let depth = side ? 0.51 - 0.37*cos(z*3.4) : min(1,z)
            let step = pitch*(0.76+0.59*depth)
            let count = Int(ceil(w/(2*step)))
            for i in -count...count {
                let x = w/2 + Double(i)*step
                var lift = 0.0
                for (peak,a) in active { lift = max(lift,a*peak.weight(x,y,unit)) }
                let base = height(x/unit,z,t)
                let rise = side ? lift : lift * min(1, z*1.65)
                let elevation = base + rise*(1.05-base*0.64)
                let py = y - unit*0.39*(elevation-0.45)
                if py < 0 || py > h { continue }
                let d = 1.03 + depth*0.50 + lift*0.68
                let tone = min(30,max(0,Int(elevation*36)))
                let brightness = min(3,Int(depth*2 + lift*4))
                bins[brightness*31+tone].append(CGRect(x:x-d/2,y:py-d/2,width:d,height:d))
            }
            y += pitch*(0.58+0.79*depth)
        }
        for (i,points) in bins.enumerated() where !points.isEmpty {
            cg.setAlpha(0.67 + Double(i/31)*0.11)
            cg.setFillColor(ramp[i%31])
            cg.fill(points)
        }
    }
}
