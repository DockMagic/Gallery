import SwiftUI

struct SandView: View, Equatable {
    let map: LayoutMap
    let phase: Phase
    let pressed: Bool

    var body: some View {
        Canvas { g, _ in
            for (i, tile) in map.tiles.enumerated() {
                let response = phase.response(at: i)
                Plate.relief(&g, tile: tile, phase: phase, strength: response,
                             progress: i == phase.previous ? 1-phase.ripple : phase.ripple,
                             pressed: pressed && i == phase.focus)
            }
            var dust = Sand()
            for field in map.figures { dust.resonate(in: field, phase: phase) }
            for band in map.channels { dust.trace(band, map: map, phase: phase) }
            g.withCGContext { ctx in
                ctx.setFillColor(CGColor(red: 0.13, green: 0.16, blue: 0.18, alpha: 0.80))
                ctx.fill(dust.fines)
                ctx.setFillColor(CGColor(red: 0.026, green: 0.037, blue: 0.051, alpha: 1))
                ctx.fill(dust.iron)
            }
        }
    }
}

struct Sand {
    var iron = [CGRect]()
    var fines = [CGRect]()

    mutating func drop(_ point: CGPoint, size: Double, fine: Bool) {
        let rect = CGRect(x: point.x-size/2, y: point.y-size/2, width: size, height: size)
        if fine { fines.append(rect) } else { iron.append(rect) }
    }

    mutating func resonate(in field: Field, phase: Phase) {
        let count = Int(5.6 * (field.bounds.width+field.bounds.height))
        var rng = Noise()
        for i in 0..<count {
            let t = (Double(i)+rng.unit()) * 2 * .pi / Double(count)
            for branch in [-1.0,1.0] {
                var (p,room) = field.node(t, branch:branch, phase:phase)
                let fine = i%3 == 0
                let size = min(room*1.3, (fine ? 0.55 : 1.13) + rng.unit()*0.65)
                let jitter = min(room-size/2, fine ? 2.1 : 0.94)
                p.x += rng.centered()*jitter
                p.y += rng.centered()*jitter
                if room > 0.47 { drop(p, size:size, fine:fine) }
            }
        }
    }

    mutating func trace(_ band: Channel, map: LayoutMap, phase: Phase) {
        let rail = band.alongX == map.bottom
        let w = band.breadth, l = band.length
        func target(_ index: Int?) -> CGRect? {
            guard let i = index, map.tiles.indices.contains(i), i == band.low || i == band.high else { return nil }
            return map.tiles[i]
        }
        let old = target(phase.previous), new = target(phase.focus)
        let surge = old != nil || new != nil ? phase.scatter : 0
        let weight = (old == nil ? 0 : 1-phase.gather) + (new == nil ? 0 : phase.gather)
        let count = Int(l * (rail ? 4.3 : 5.0))
        let lobes = max(1,(l/(rail ? 23 : 24)).rounded())
        var rng = Noise(seed: UInt64(band.rect.midX*1301 + band.rect.midY*997))
        for i in 0..<count {
            let u = (Double(i)+rng.unit())/Double(count)
            let fine = rng.unit() < 0.33
            let noise = rng.centered()
            let shift = rng.centered()
            let grain = rng.unit()
            let fling = rng.centered()
            let toss = rng.unit()
            let branch = i.isMultiple(of: 2) ? 1.0 : -1.0
            let angle = Double.pi*u
            // Two intersecting families of nodes. The spacing follows the
            // length of this opening, never the width of the whole Dock.
            func wave(_ mode: Int) -> Double {
                switch mode%4 {
                case 0: return branch*sin(lobes*angle)
                case 1: return cos((lobes+1)*angle) * (0.77 + branch*0.23)
                case 2: return branch*cos(lobes*angle)
                default: return branch*sin((lobes+1)*angle)
                }
            }
            let v = phase.mix == 0 ? wave(phase.mode) : wave(phase.mode)*(1-phase.mix)+wave(phase.mode+1)*phase.mix
            let base = (fine ? 0.52 : 1.08) + grain*0.66
            let scale = min(1.28,0.52 + w*0.082)
            let focusSize = (fine ? 0.68 : 1.18) + grain*0.56
            // On the narrow sides concentrate sand at the nodes so that
            // the two branches leave silver openings between crests.
            let taper = w < 4 ? 1.0 - 0.67*abs(v) : 1.0 - 0.22*abs(v)
            let size = min(w*0.62, base*scale*taper*(1-weight) + weight*focusSize)
            let edge = size/2
            let clearance = min(w*0.34, map.bottom ? 2.02 : 0.72)
            var along = u*l + shift*0.58
            var across = w/2 + (w/2-min(1.28,w*0.20))*v + noise*scale*(fine ? 1.65 : 0.55)
            let origin = across
            let start = along
            // Two crests bow out from the middle of each side, curving
            // around all four corners. The outer crest travels out last.
            func move(_ tile: CGRect, low: Bool, amount: Double, progress: Double) {
                let a = band.alongX ? tile.minX-band.rect.minX : tile.minY-band.rect.minY
                let length = band.alongX ? tile.width : tile.height
                let d = min(w, rail ? 7 : 11)
                let extra = rail ? 0.0 : min(a,l-length-a)*0.84
                let pos = u*(length+2*extra)-extra
                let bow = 1-pow(2*u-1, 4)
                let inner = i%5 < 2 && w >= 4
                let reach = inner ? 0.06 : 0.96
                let front = 1.7*progress - abs(2*u-1)
                let sweep = ease(front/0.7)
                let distance = clearance + edge + (d-clearance-size)*reach*bow*sweep + noise*(fine ? 0.94 : 0.32)
                across += ((low ? distance : w-distance)-origin)*amount
                along += (a + pos-start)*amount
            }
            if let old { move(old, low: phase.previous == band.low, amount: 1-phase.gather, progress: 1-phase.ripple) }
            if let new { move(new, low: phase.focus == band.low, amount: phase.gather, progress: phase.ripple) }
            along += surge*fling*min(l*0.35,24) + weight*shift*0.65
            across += surge*(toss*w-across)
            func padding(_ tile: Int?) -> Double {
                guard let tile else { return 0 }
                if tile == phase.focus { return clearance * phase.gather }
                if tile == phase.previous { return clearance * (1-phase.gather) }
                return 0
            }
            let p = band.point(Self.reflect(along, edge, l-edge),
                               Self.reflect(across,edge+padding(band.low),
                                            w-edge-padding(band.high)))
            drop(p, size: size, fine: fine)
        }
    }

    static func reflect(_ x: Double, _ lo: Double, _ hi: Double) -> Double {
        if x >= lo && x <= hi { return x }
        let width = hi-lo
        let d = abs(x-lo).truncatingRemainder(dividingBy: 2*width)
        return lo + min(d, 2*width-d)
    }
}
