import SwiftUI

struct Tower {
    let frame: CGRect
    let roof: Int
    let seed: Int
    let district: Int

    var cap: CGFloat {
        min(frame.width * [0, 0.5, 0.59, 0.28][roof], frame.height * 0.30)
    }

    var profile: Path {
        let r = frame, h = cap
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + h))
        switch roof {
        case 1:
            let arc = CGRect(x: r.minX, y: r.minY, width: r.width, height: 2*h)
            p.addRelativeArc(center: CGPoint(x: 0, y: 0), radius: 1, startAngle: .degrees(180),
                             delta: .degrees(180), transform: CGAffineTransform(a: arc.width/2, b: 0,
                                c: 0, d: h, tx: arc.midX, ty: arc.midY))
        case 2:
            p.addLine(to: CGPoint(x: r.midX, y: r.minY))
        case 3:
            for (u,v) in [(0.18,1.0),(0.18,0),(0.82,0),(0.82,1)] {
                p.addLine(to: CGPoint(x: r.minX + u*r.width, y: r.minY + v*h))
            }
        default: break
        }
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + h))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        return p
    }

    func panes(unit: CGFloat) -> [(CGRect,Double)] {
        let r = frame
        let available = r.height - cap - 1.4
        let w = min(4.8,max(2.4,unit*0.072))
        let h = min(w * 1.22, max(2.4,min(available/2.51,(available - 1.41)/2)))
        guard available >= h, r.width >= w + 2 else { return [] }
        let cols = max(1, Int(r.width / (w * 1.84)))
        let gap = max(1.4,h*0.5)
        let rows = max(1, Int((available + gap) / (h+gap)))
        let dy = rows > 1 ? (available - h) / CGFloat(rows - 1) : 0
        let dx = r.width / CGFloat(cols)
        var result: [(CGRect,Double)] = []
        for row in 0..<rows {
            let y = r.maxY - 0.9 - CGFloat(row)*dy - h
            let start = 0.72 * Double(row) / Double(max(1,rows-1))
            for column in 0..<cols {
                let x = r.minX + (CGFloat(column)+0.5)*dx - w/2
                let delay = Double((seed + column * 3) % 5) * 0.021
                result.append((CGRect(x:x,y:y,width:w,height:h),start + delay))
            }
        }
        return result
    }
}

struct City {
    let size: CGSize
    let side: Bool
    let unit: CGFloat
    let orb: CGRect
    let districts: [CGRect]
    let layers: [[Tower]]

    init(size: CGSize, side: Bool, tiles: [CGRect], stop: CGRect?, light: Daylight, pin: CGRect? = nil) {
        self.size = size
        self.side = side
        let width = size.width, height = size.height
        let u = max(1,side ? width : height)
        unit = u
        let limit = side ? width : max(0,stop?.minX ?? width)
        let top = pin.map { $0.maxY + 2 } ?? 0
        let emptySky = CGRect(x:0,y:top,width:width,height:max(0,(stop?.minY ?? height)-top))
        let sky = side ? (tiles.first ?? emptySky) : CGRect(origin:.zero,size:size)
        let d = min(u * (side ? 0.51 : 0.46), sky.height * 0.47, limit * 0.58)
        let margin = min((limit-d)/2, u * 0.13)
        let x = margin + (limit - 2*margin - d) * light.phase
        let y = sky.minY + (side ? 0 : 1) + min(u,sky.height) * 0.08 * (1 - light.elevation)
        let disc = CGRect(x:x,y:y,width:d,height:d)
        orb = d >= 10 ? disc : .zero
        var bands: [CGRect] = []
        if tiles.isEmpty {
            bands = [CGRect(origin:.zero,size:size)]
        } else {
            for (i,tile) in tiles.enumerated() {
                if side {
                    let edge = i == 0 ? tile.minY : (tile.minY + tiles[i-1].maxY)/2
                    let base = i+1 == tiles.count ? tile.maxY + 1 : (tile.maxY + tiles[i+1].minY)/2
                    bands.append(CGRect(x:0,y:edge,width:width,height:base-edge))
                } else {
                    let edge = i == 0 ? 0 : (tile.minX + tiles[i-1].maxX)/2
                    let next = i+1 == tiles.count ? tile.maxX + 1 : (tile.maxX + tiles[i+1].minX)/2
                    bands.append(CGRect(x:edge,y:0,width:next-edge,height:height))
                }
            }
            if let last = bands.last {
                let tail = side ? CGRect(x:0,y:last.maxY,width:width,height:height-last.maxY)
                                : CGRect(x:last.maxX,y:0,width:width-last.maxX,height:height)
                if min(tail.width,tail.height) > 5 { bands.append(tail) }
            }
        }
        districts = bands
        var result = [[Tower]](repeating: [], count: 3)
        for (i,band) in bands.enumerated() {
            for depth in 0...2 {
                let density = [0.218,0.327,0.45][depth]
                let n = (side && depth == 2 && i%3 != 2) ? 3 : max(1,Int((band.width / (u*density)).rounded()))
                let weights = (0..<n).map { j in
                    0.78 + 0.44 * Self.variation(17*i + j + depth*73)
                }
                let step = band.width / weights.reduce(0,+)
                var left = band.minX
                for j in 0..<n {
                    let seed = i*59 + depth*97 + j*7 + (side ? 11 : 0)
                    let w = weights[j]*step
                    var roof = [1,0,2,3,0,1,0,2,1,3,2,0,0][seed % 13]
                    let base = [0.57,0.38,0.23][depth]
                    var ratio = base + [0.33,0.37,0.39][depth]*Self.variation(seed)
                    if depth == 2 && (n == 1 || j%2 == i%2) { ratio = max(ratio,0.65) }
                    if side && i > 0 {
                        let slope = (left+w/2) / width
                        let high = i%2 == 0 ? slope : 1-slope
                        ratio += 0.29 * (high - 0.35)
                    }
                    if side && depth == 2 {
                        let hero = i % n
                        let distance = abs(j-hero)
                        ratio = distance == 0 ? 0.72 : (distance == 1 ? 0.45 : 0.56)
                        roof = distance == 0 ? [2,1,3,2,1][i%5] : [0,3,1,0,2][(i+j)%5]
                    }
                    var h = min(0.98,ratio) * band.height
                    // Open a valley under the moving disc. Scale the whole roof with its tower.
                    if d >= 10 && (!side || i == 0) {
                        let gap = max(0, max(disc.minX-left-w,left-disc.maxX))
                        let clearance = max(0,band.maxY - disc.maxY - 1)
                        let fraction = depth == 2 && ratio > 0.59 ? 0.97 : [1,0.86,0.69][depth]
                        let low = min(h, clearance * fraction)
                        let t = min(1, gap / (0.45*u))
                        h = low + (h-low)*t*t*(3-2*t)
                    }
                    let r = CGRect(x:left,y:band.maxY-h,width:w,height:h)
                    result[depth].append(Tower(frame:r,roof:roof,seed:seed,district:i))
                    left += w
                }
            }
        }
        layers = result
    }

    static func variation(_ index: Int) -> Double {
        let f = sin(Double(index+5)*78.233)*31415.926
        return f - floor(f)
    }
}
