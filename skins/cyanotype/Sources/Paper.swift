import SwiftUI

struct PrintRandom {
    var seed: UInt64

    mutating func next() -> CGFloat {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat(seed >> 40) / 16777216
    }

    mutating func between(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
        a + (b - a) * next()
    }
}

func unit(_ x: CGFloat) -> CGFloat { min(1, max(0, x)) }

/// Interpolate scattered pigment deposits at several scales.
private struct Wash {
    let grid: [CGFloat]
    init() {
        var rng = PrintRandom(seed: 681)
        grid = (0..<65536).map { _ in rng.between(-1, 1) }
    }

    func at(_ x: CGFloat, _ y: CGFloat) -> CGFloat {
        let i = Int(floor(x)), j = Int(floor(y))
        let u = x - CGFloat(i), v = y - CGFloat(j)
        let a = u*u*(3-2*u), b = v*v*(3-2*v)
        let k = j * 251 + i
        let top = grid[k & 65535] * (1-a) + grid[(k+1) & 65535] * a
        let bottom = grid[(k+251) & 65535] * (1-a) + grid[(k+252) & 65535] * a
        return top * (1-b) + bottom * b
    }
}

/// Make the fibre and pigment map once. It does not take part in the rinse.
enum Paper {
    private static let cache: NSCache<NSString, CGImage> = {
        let c = NSCache<NSString, CGImage>()
        c.totalCostLimit = 8 * 1024 * 1024
        return c
    }()

    static func sheet(length: CGFloat, breadth: CGFloat, side: Bool = false) -> CGImage? {
        let w = min(8192, max(1, Int(ceil(length * 2))))
        let h = min(1024, max(1, Int(ceil(breadth * 2))))
        let key = "\(w)-\(h)-\(side)" as NSString
        if let existing = cache.object(forKey: key) { return existing }
        var rng = PrintRandom(seed: 883)
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        let wash = Wash()
        let ends = (0..<h).map { row -> (CGFloat, CGFloat) in
            let y = CGFloat(row)
            func rag(_ phase: CGFloat) -> CGFloat {
                11 + 5 * wash.at(y/30, phase) + 3.2 * wash.at(y/6, phase+1) + rng.between(-1.6, 1.6)
            }
            return (rag(5), rag(33))
        }
        for x in 0..<w {
            let u = CGFloat(x)
            func rag(_ phase: CGFloat) -> CGFloat {
                (side ? 6.35 : 7.8) + 3.5 * wash.at(u/47, phase) + 2.3 * wash.at(u/10, phase+1) + 1.25 * wash.at(u/3, phase+2)
            }
            let upper = rag(1), lower = rag(46)
            let sweep = 19 * wash.at(u/106, 79) + 5 * wash.at(u/38, 86)
            for y in 0..<h {
                let v = CGFloat(y)
                let tooth = 0.63 * rng.between(-1, 1) + 0.57 * wash.at(u/2.8, v/2.6)
                let cloud = wash.at(u/18, v/15)
                let salt = wash.at(u/6, v/7)
                let edges = min(v-upper, CGFloat(h-1-y)-lower)
                let end = min(u-ends[y].0, CGFloat(w-1-x)-ends[y].1)
                let inside = min(edges,end) + 2.1 * tooth + 1.5 * salt
                let ink = unit(0.50 + 0.32 * inside)
                // Broad overlapping strokes. A darker tide line collects where
                // a stroke dries. The paper tooth breaks up both boundaries.
                let band = wash.at(u/105, (v+sweep+cloud*3)/29)
                let pool = unit(1 - abs(band+0.22) * 7)
                let bloom = unit(1 - abs(inside-6) / 5)
                let value = 43 * band + 26 * cloud + 14 * salt + 24 * tooth + 23 * bloom - 33 * pool
                let paper = 248 + 12 * tooth + 3 * cloud
                let i = (y * w + x) * 4
                pixels[i] = UInt8(clamping: Int(paper + ink * (12 + 0.38 * value - paper)))
                pixels[i+1] = UInt8(clamping: Int(paper - 2 + ink * (86 + value - paper)))
                pixels[i+2] = UInt8(clamping: Int(paper - 10 + ink * (166 + value - paper)))
            }
        }
        guard let source = CGDataProvider(data: Data(pixels) as CFData),
              let result = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                                   bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                   provider: source, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        cache.setObject(result, forKey: key, cost: pixels.count)
        return result
    }
}
