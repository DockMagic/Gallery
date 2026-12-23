import SwiftUI

// The perimeter coordinate runs clockwise from the top tangent. It keeps a
// flute continuous where a straight edge meets a corner.
struct Rim {
    let w, h, r, horizontal, vertical, length: Double
    init(_ size: CGSize, radius: Double) {
        w = size.width
        h = size.height
        r = min(radius, min(w, h) * 0.45)
        horizontal = w - 2*r
        vertical = h - 2*r
        length = 2*(horizontal + vertical) + 2 * .pi * r
    }
    func sample(_ x: Double, _ y: Double) -> (depth: Double, s: Double, nx: Double, ny: Double) {
        let u = x - w*0.5, v = y - h*0.5
        let a = abs(u) - horizontal*0.5, b = abs(v) - vertical*0.5
        let arc = Double.pi * r * 0.5
        let half = length*0.5
        if a > 0 && b > 0 {
            let l = sqrt(a*a + b*b)
            let t = atan2(a,b)*r
            let s = v < 0 ? (u > 0 ? horizontal+t : length-t)
                : (u > 0 ? half-t : half+horizontal+t)
            return (r-l, s, (u < 0 ? -a : a)/l, (v < 0 ? -b : b)/l)
        }
        if b >= a {
            return (r-b, v < 0 ? x-r : half+w-r-x, 0, v < 0 ? -1 : 1)
        }
        return (r-a, horizontal+arc+(u > 0 ? y-r : half+h-r-y), u < 0 ? -1 : 1, 0)
    }
}

func unit(_ x: Double) -> Double { min(1, max(0, x)) }
func smooth(_ x: Double) -> Double {
    let t = unit(x)
    return t*t*(3-2*t)
}
func square(_ x: Double) -> Double { x*x }
func bell(_ x: Double) -> Double { abs(x) < 2.8 ? exp(-x*x) : 0 }

struct Crumbs {
    var seed: UInt64
    mutating func next() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 40) / 16777216
    }
}

// Bake the materials at 2x. Reuse the same pixels through every hover.
struct Pixels {
    let w, h: Int
    var bytes: [UInt8]
    init(_ size: CGSize) {
        w = max(1, Int(ceil(size.width*2)))
        h = max(1, Int(ceil(size.height*2)))
        bytes = Array(repeating: 0, count: w*h*4)
    }
    mutating func set(_ i: Int, _ r: Double, _ g: Double, _ b: Double, _ alpha: Double = 1) {
        let k = i*4
        bytes[k] = UInt8(min(255,max(0,r))*alpha)
        bytes[k+1] = UInt8(min(255,max(0,g))*alpha)
        bytes[k+2] = UInt8(min(255,max(0,b))*alpha)
        bytes[k+3] = UInt8(255*alpha)
    }
    func image() -> Image {
        guard let source = CGDataProvider(data: Data(bytes) as CFData),
              let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                                  bytesPerRow: 4*w, space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                  provider: source, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return Image(decorative: "Unavailable") }
        return Image(decorative: image, scale: 2, orientation: .up)
    }
}

struct Bake {
    let gold: Image
    let toast: Image
}

@MainActor
final class Bakery {
    static let shared = Bakery()
    private var tarts: [Tart: Bake] = [:]
    private var lastCloth: (CGSize,Image)?
    func pastry(_ tart: Tart) -> Bake {
        if let ready = tarts[tart] { return ready }
        if tarts.count >= 48 { tarts.removeAll(keepingCapacity: true) }
        let ready = tart.bake()
        tarts[tart] = ready
        return ready
    }
    func cloth(_ size: CGSize) -> Image {
        if let lastCloth, lastCloth.0 == size { return lastCloth.1 }
        let image = linen(size)
        lastCloth = (size,image)
        return image
    }
}
