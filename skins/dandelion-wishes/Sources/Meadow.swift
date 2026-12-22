import SwiftUI
import DockMagicKit

struct ClockFlower {
    let center: CGPoint
    let radius: CGFloat
    let root: CGPoint
    let lean: CGFloat
    let crown: CrownArt
}

struct Meadow {
    let size: CGSize
    let side: Bool
    let breadth: CGFloat
    let length: CGFloat
    let sky: CGRect
    let moon: CGRect?
    let flowers: [ClockFlower]
    let controls: [CGRect]

    init(_ c: SkinContext) {
        self.init(size: c.size, side: c.edge != .bottom, tiles: c.tiles, pin: c.pinButton,
                  divider: c.separator, add: c.addButton, settings: c.settingsButton)
    }

    init(size: CGSize, side: Bool, tiles: [CGRect], pin: CGRect?, divider: CGRect?, add: CGRect?, settings: CGRect?) {
        self.size = size
        self.side = side
        let b = side ? size.width : size.height
        let l = side ? size.height : size.width
        breadth = b
        length = l
        controls = [pin, divider, add, settings].compactMap { $0 }
        let start = pin.map { (side ? $0.maxY : $0.maxX) + 1 } ?? 0
        let end = [divider, add, settings].compactMap { $0 }.map { side ? $0.minY : $0.minX }.min() ?? l
        // A whole seed must fit in this interval before it becomes visible.
        let span = max(0, end - start - 1)
        sky = side ? CGRect(x: 0, y: start, width: b, height: span)
                   : CGRect(x: start, y: 0, width: span, height: b)

        var crescent: CGRect?
        if side {
            let left = pin?.minX ?? b * 0.54
            let d = min(18, b * 0.29, left - 2, (tiles.first?.minY ?? end) - 3)
            if d >= 8 {
                crescent = CGRect(x: (left-d)*0.52, y: max(2, (min(18,tiles.first?.minY ?? end)-d)/2), width: d, height: d)
            }
        } else {
            let limit = min(add?.minX ?? l, settings?.minX ?? l)
            let left = divider?.maxX ?? tiles.last?.maxX ?? (limit - b*0.4)
            let d = min(20, b*0.34, limit-left-3)
            if d >= 8 {
                crescent = CGRect(x: (limit+left-d)/2, y: b*0.10, width: d, height: d)
            } else {
                let right = max(add?.maxX ?? 0, settings?.maxX ?? 0, divider?.maxX ?? 0)
                let m = min(17, b*0.3, l-right-3)
                if m >= 8 { crescent = CGRect(x: l-m-2, y: b*0.15, width: m, height: m) }
            }
        }
        if let disk = crescent, !controls.contains(where: { $0.intersects(disk) }) {
            moon = disk
        } else {
            moon = nil
        }

        // Distribute across actual gaps, leaving enough distance for the seed fans.
        var gaps: [CGFloat] = []
        for (a,z) in zip(tiles, tiles.dropFirst()) {
            let mid = side ? (a.maxY+z.minY)/2 : (a.maxX+z.minX)/2
            if mid-start > b*0.28 && end-mid > b*0.30 { gaps.append(mid) }
        }
        let count = min(gaps.count, max(1, min(5, Int((span/(b * (side ? 2.6 : 5.4))).rounded()))))
        var positions: [CGFloat] = []
        for i in 0..<count {
            let target = start + span * (CGFloat(i)+0.5)/CGFloat(count)
            if let nearest = gaps.min(by: { abs($0-target) < abs($1-target) }) {
                if positions.allSatisfy({ abs($0-nearest) > b*1.12 }) { positions.append(nearest) }
            }
        }
        if positions.isEmpty && span > 17 {
            // On a single tile, keep the centre free for a glyph or a reading.
            let inset = min(span*0.5,b*0.27+2)
            positions = [side ? start+inset : start+span-inset]
        }
        var blooms: [ClockFlower] = []
        for (i,p) in positions.enumerated() {
            let r = min(21, b * (side ? 0.236 : 0.27) * [1.0,0.84,0.94,0.78,0.9][i], (p-start-0.6)/1.13, (end-p-0.6)/1.13)
            guard r >= 6 else { continue }
            let lean: CGFloat = i%2 == 0 ? 1 : -1
            let margin = max(r+3,r*1.14+1)
            let x = side ? (lean > 0 ? margin : b-margin) : p
            let y = side ? p : b * [0.338,0.53,0.365,0.47,0.38][i]
            let root = side ? CGPoint(x: lean > 0 ? 0 : b, y: min(end-1,p+b*0.9))
                            : CGPoint(x: x-lean*r*0.73,y: b)
            blooms.append(ClockFlower(center: CGPoint(x:x,y:y), radius:r, root:root, lean:lean,
                                      crown:CrownArt(r:r,growth:1,phase:Double(i)*2.3)))
        }
        flowers = blooms
    }

    func nearest(to rect: CGRect) -> Int? {
        func distance(_ f: ClockFlower) -> CGFloat {
            let a = side ? f.center.y : f.center.x
            let lo = side ? rect.minY : rect.minX
            let hi = side ? rect.maxY : rect.maxX
            return max(0, lo-a, a-hi)
        }
        guard let i = flowers.indices.min(by: { distance(flowers[$0]) < distance(flowers[$1]) }),
              distance(flowers[i]) < breadth*0.55 else { return nil }
        return i
    }
}

struct SeedFlight {
    let age: Double
    var growth: Double { Self.ease((age - 3.6)/4.8) }
    var travel: Double { 1 - pow(1 - min(1,max(0,age/6.4)), 2.2) }
    var opacity: Double { Self.ease(age/0.28) * (1-Self.ease((age-3.2)/3.2)) }
    // Start around the clock, then fan into separate currents at different speeds.
    func location(from p: CGPoint, radius r: Double, index: Int, side: Bool, phase: Double) -> CGPoint {
        let k = Double(index)
        let lane = Double(index % 4)
        let sign: Double = index < 4 ? -1 : 1
        let u = travel
        let along = 0.55 + u*(1.15 + lane*1.95)
        let drift = sin(age*1.22 + phase + k)*0.22
        let across = (index % 2 == 0 ? -0.55 : 0.66) + drift
        if side {
            let inward: Double = p.x < 2*r ? 1 : -1
            let x = p.x + inward*r*(across+u*(1.0+0.31*sin(k*2.5)))
            let y = p.y + r*(sign*along - 1.7*u*u)
            return CGPoint(x:x,y:y)
        }
        let x = p.x + sign*r*along
        let y = p.y + r*(across - u*0.32 + 0.18*sign)
        return CGPoint(x:x,y:y)
    }

    static func ease(_ x: Double) -> Double {
        let u = max(0,min(1,x))
        return u*u*(3-2*u)
    }
}
