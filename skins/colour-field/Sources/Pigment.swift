import SwiftUI

// All paint coordinates are in points. The noise belongs to the paint and
// never changes with time. A wash can move without its grain sparkling.
enum Pigment {
    typealias RGB = SIMD3<Float>

    static func ramp(_ a: Float, _ b: Float, _ x: Float) -> Float {
        let t = max(0, min(1, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    static func mix(_ a: RGB, _ b: RGB, _ amount: Float) -> RGB {
        a + (b - a) * amount
    }

    static func fleck(_ x: Int, _ y: Int, _ seed: Int) -> Float {
        var bits = UInt32(truncatingIfNeeded: x &* 31259317 &+ y &* 1924861 &+ seed &* 92183)
        bits = (bits ^ (bits >> 16)) &* 0x7feb352d
        bits = (bits ^ (bits >> 15)) &* 0x846ca68b
        return Float((bits ^ (bits >> 16)) & 65535) / 32768 - 1
    }

    static func cloud(_ x: Float, _ y: Float, _ seed: Int) -> Float {
        let i = Int(floor(x)), j = Int(floor(y))
        let u = ramp(0, 1, x - Float(i)), v = ramp(0, 1, y - Float(j))
        let a = fleck(i, j, seed) * (1-u) + fleck(i+1, j, seed) * u
        let b = fleck(i, j+1, seed) * (1-u) + fleck(i+1, j+1, seed) * u
        return a + (b-a) * v
    }

    // Reserve the middle of each short side for round gauges. On a long
    // label the type can start just five points inside the tile.
    static func guardFace(x: Float, y: Float, w: Float, h: Float, side: Bool, span: Float) -> Float {
        if !side && w > 1.55*h {
            return ramp(0.5, 4.8, min(x,w-x)) * ramp(6, 13, min(y,h-y))
        }
        let a = x-w/2, b = y-h/2
        let safe = span * 0.38 + 8
        let distance = sqrt(sqrt(a*a*a*a + b*b*b*b))
        return ramp(safe + 7, safe, distance)
    }

    // A bounded cache keeps raster work out of both animation loops.
    @MainActor private static let cache: NSCache<NSString, CGImage> = {
        let result = NSCache<NSString, CGImage>()
        result.totalCostLimit = 12 * 1024 * 1024
        return result
    }()

    enum Coat: String { case ground, rust, plum, ember, sienna }

    static let padding: CGFloat = 6

    // Carry the wash beyond the resting brush edge before it disperses.
    // Along the bar it also tapers to zero in the gap before the next tile.
    static func halo(distance: Float, along: Float, side: Bool, button: Bool) -> Float {
        let width: Float = button ? 4.8 : (side ? 10 : 9.5)
        let outside: Float = button ? 0 : (side ? 2.4 : 3.8)
        let gap = ramp(-outside, button ? 2 : 4.5, along)
        let spread: Float = button ? 0.5 : 3.6
        let wash = ramp(-width, 0, distance + spread)
        let mist = ramp(-width, 0, distance + spread * 1.8)
        return (0.68 * wash + 0.32 * mist) * gap
    }

    @MainActor static func texture(_ coat: Coat, size: CGSize, seed: Int = 0,
                                   side: Bool, button: Bool = false, span: Float = 0) -> CGImage? {
        guard size.width > 0, size.height > 0, size.width < 10922, size.height < 10922 else { return nil }
        let pad = coat == .ember ? Int(padding * 1.5) : 0
        let width = Int(ceil(size.width * 1.5)) + 2*pad
        let height = Int(ceil(size.height * 1.5)) + 2*pad
        guard width * height < 4_000_000 else { return nil }
        let key = "\(coat.rawValue)-\(width)-\(height)-\(seed)-\(side)-\(button)-\(span)" as NSString
        if let hit = cache.object(forKey: key) { return hit }
        let w = Float(size.width), h = Float(size.height)
        let short = min(w,h)
        let scale: Float = button ? 0.68 : max(0.78, min(1.65, short / 62))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        // Keep the grain registered with the face across the extra margin.
        for j in -pad..<(height-pad) {
            let y = (Float(j) + 0.5) * h / Float(height-2*pad)
            for i in -pad..<(width-pad) {
                let x = (Float(i) + 0.5) * w / Float(width-2*pad)
                let tooth = fleck(i,j,seed+65)
                let weave = fleck(i, j/5, seed+1) + fleck(i/6, j, seed+2)
                let grain = tooth * 6 + weave * 3
                let rgb: RGB
                let alpha: Float
                if coat == .ground {
                    let a = (side ? y : x) / scale, b = (side ? x : y) / scale
                    let stain = cloud(a/85, b/29, 53)
                    let drag = cloud(a/31, b/6, 36) + 0.5 * cloud(a/13, b/2, 46)
                    let under = mix(RGB(46, 5, 27), RGB(88, 15, 32), 0.49 + 0.38*stain)
                    let wash = 0.18 + 0.15 * drag + 0.1 * cloud(a/15, b/14, 35)
                    var base = mix(under, RGB(134, 28, 34), wash)
                    let light = ramp(16, 0, b) * (0.3 + 0.18*drag)
                    let shade = ramp(13, 0, min(w-x, h-y) / scale)
                    base = mix(base, RGB(188, 54, 40), light)
                    base = mix(base, RGB(30, 2, 20), 0.43 * shade)
                    rgb = base + RGB(repeating: grain)
                    alpha = 1
                } else {
                    let u = x/scale, v = y/scale
                    let mottling = cloud(u/14, v/13, seed+12)
                    let drag = side ? cloud(u/2.3, v/15, seed+91) : cloud(u/16, v/2.6, seed+91)
                    let turbulence = cloud(u/5, v/5, seed+42)
                    let dry = 0.4 * tooth + 0.34 * weave
                    let dx = min(x,w-x) / scale
                    let dy = min(y,h-y) / scale
                    let wide = !side && w > h * 1.55
                    let hot = coat == .ember
                    let warm = coat == .sienna
                    // The paint has a broken, slightly tilted soft edge. The
                    // ends next to wide labels use a shorter transition.
                    let tilt = (y/h-0.5) * fleck(52, 37, seed) * 1.8
                    let inX: Float = button ? 6.4 : (wide ? 4.9 : 8.0)
                    let inY: Float = button ? 6.4 : (side ? 6.3 : 8.9)
                    let rx = dx - inX + tilt
                    let ry = dy - inY + (x/w-0.5) * fleck(15,37,seed)*2
                    let radius: Float = 5 + 1.5 * fleck(52,21,seed)
                    let cx = max(0, radius-rx), cy = max(0, radius-ry)
                    let edge = min(rx,ry) - sqrt(cx*cx + cy*cy) + max(cx,cy)
                    let bleed = 1.55*mottling + 0.86*turbulence + 0.65*drag + dry * 1.22
                    let d = edge + bleed
                    let fade = ramp(0, 3, min(dx,dy))
                    let feather = ramp(-5.3, 5.6, d)
                    let illumination = 0.5 - 0.23 * (y/h) + 0.23*mottling + 0.15*drag
                    let rust = coat == .rust
                    let face = warm ? RGB(165, 57, 12) : (rust ? RGB(146, 47, 29) : RGB(109, 34, 72))
                    let glaze = warm ? RGB(250, 95, 9) : (rust ? RGB(202, 59, 22) : RGB(149, 46, 85))
                    let tint = warm ? RGB(255, 145, 24) : (rust ? RGB(255, 113, 40) : RGB(223, 90, 128))
                    let deposit = mix(glaze, tint, illumination)
                    let softness = ramp(12, -3, d + 1.2*drag)
                    let edgeLight = warm ? 1.0 : 0.21 + illumination * 0.65
                    let colour = mix(face, deposit, softness * edgeLight)
                    let surface = grain * (0.38 + softness * 0.8) + (mottling*5 + drag*3)
                    if hot {
                        let fire = mix(RGB(180, 52, 8), RGB(248, 116, 18), 0.20 + illumination * 0.9 + 0.16*mottling)
                        rgb = fire + RGB(repeating: grain + 9 * turbulence)
                        let along = side ? min(y,h-y) : min(x,w-x)
                        let brokenEnd = along + bleed * ramp(side ? -2.4 : -3.8, 2, along)
                        alpha = halo(distance: d * scale, along: brokenEnd, side: side, button: button)
                    } else {
                        let painted = fade * min(1, feather + 0.13 * ramp(-9,0,d))
                        if warm {
                            let clear = button ? 0 : guardFace(x: x, y: y, w: w, h: h, side: side, span: span)
                            let inside = min(x,w-x,y,h-y)
                            let cover = ramp(0, button ? 5 : 10, inside + bleed)
                            rgb = mix(face, colour, 0.50 * (1 - clear)) + RGB(repeating: surface)
                            alpha = max(ramp(-6, 4, d), clear * cover) * fade
                        } else {
                            // A deeper transparent stain is offset below the
                            // brush, giving the suspended colour a soft shadow.
                            let shadow = ramp(-9, -2, d + 3*y/h + x/w) * fade * (1-painted)
                            alpha = painted + shadow * 0.34
                            let ink = RGB(31, 3, 20)
                            let fill = mix(face, colour, 1) + RGB(repeating: surface)
                            rgb = mix(ink, fill, painted / max(0.001, alpha))
                        }
                    }
                }
                let n = ((j+pad) * width + (i+pad)) * 4
                bytes[n] = UInt8(clamping: Int(min(255, rgb.x) * alpha))
                bytes[n+1] = UInt8(clamping: Int(min(255, rgb.y) * alpha))
                bytes[n+2] = UInt8(clamping: Int(min(255, rgb.z) * alpha))
                bytes[n+3] = UInt8(clamping: Int(alpha * 255))
            }
        }
        guard let provider = CGDataProvider(data: Data(bytes) as CFData),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let result = CGImage(width: width, height: height, bitsPerComponent: 8,
                                   bitsPerPixel: 32, bytesPerRow: width * 4, space: space,
                                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                   provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        cache.setObject(result, forKey: key, cost: bytes.count)
        return result
    }
}
