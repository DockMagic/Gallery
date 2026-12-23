import SwiftUI

enum Engine {
    // Both images use the same coordinates, measured along and across the bar.
    struct Surface {
        let silver: CGImage
        let response: CGImage
    }

    struct Field: Equatable {
        let length: Double
        let breadth: Double
        let side: Bool
        let start: Double
        let end: Double

        init(length: Double, breadth: Double, side: Bool, tiles: [CGRect]) {
            self.length = length
            self.breadth = breadth
            self.side = side
            // Carry the barleycorn all the way across the pin and control ends.
            start = tiles.map { side ? $0.minY : $0.minX }.min() ?? length
            end = tiles.map { side ? $0.maxY : $0.maxX }.max() ?? 0
        }

        var pitch: Double { side ? 4.72 : 4.38 }
        var scale: Double { side ? 1.08 : 1 }

        func barleyWeight(_ u: Double, _ v: Double) -> Double {
            let rim = min(v, breadth - v)
            let endDistance = min(u - start, end - u)
            let edgeBand = (side ? 4.35 : 6.35) - rim
            let innerBand = 3.8 - abs(rim - 19)
            return min(1, max(0, max(edgeBand, innerBand, 1 - endDistance) + 0.5))
        }

        // Two soft reflections on shorter bars, three on longer ones.
        func light(_ u: Double, _ v: Double) -> Double {
            let t = u / length
            let s = v / breadth
            let phase = (length > 680 ? 3.0 : 2.0) * t + 0.38 * s + 0.06 * sin(7 * t)
            let beam = cos(2 * .pi * (phase - 0.29))
            return 49 * beam + 13 * cos(2 * .pi * (s - 0.08 + 0.37 * t))
        }
    }

    @MainActor private static var last: (field: Field, surface: Surface)?

    @MainActor static func surface(_ field: Field) -> Surface? {
        if let last, last.field == field { return last.surface }
        guard let surface = texture(field) else { return nil }
        last = (field, surface)
        return surface
    }

    // A pair of parabolic arcs closes to a sharp point at either end.
    // The ridge runs between two oppositely lit facets of the cut.
    static func barley(_ u: Double, _ v: Double) -> Double {
        let row = (v / 2.1).rounded()
        let x = u / 3.46 - row * 0.5
        let along = (x - x.rounded()) * 2
        // Slightly lean the cut so its two facets stay visible at 1x.
        let across = (v - row * 2.1) / 1.05 - along * 0.27
        let halfWidth = 1 - along * along
        let depth = halfWidth - abs(across)
        let valley = max(0, 1 - abs(depth) * 4.4)
        let facet = min(1, max(0, depth * 4)) * min(1, halfWidth * 2.2)
        let normal = min(1, max(-1, across * 4 + along * 0.5))
        return -66 * valley + facet * (87 * normal + 18 * along + 12)
    }

    static func cut(_ d: Double, _ slope: Double) -> Double {
        let x = abs(d)
        let valley = max(0, 1 - x * 2.3)
        let wall = max(0, 1 - abs(x - 0.56) * 1.8)
        let lip = max(0, 1 - abs(x - 1.03) * 2.8)
        let normal = (d < 0 ? -1.0 : 1.0) * (0.8 - 0.48 * slope)
        return -89 * valley + wall * (74 * normal - 5) + lip * 28
    }

    static func waves(_ u: Double, _ v: Double, pitch: Double) -> Double {
        let turn = 0.365 * u + 0.54 * sin(0.063 * u) + 0.13 * v
        let amplitude = 1.48 + 0.21 * sin(0.081 * u)
        let base = v + 0.32 * sin(0.115 * u)
        let a = turn + 0.27 * sin(0.17 * v)
        let b = turn + 0.86 + 0.36 * cos(0.052 * u)
        let left = base - amplitude * sin(a)
        let right = base + amplitude * sin(b) + 0.32
        let d1 = left - (left / pitch).rounded() * pitch
        let d2 = right - (right / pitch).rounded() * pitch
        let pass1 = cut(d1, amplitude * 0.365 * cos(a))
        let pass2 = cut(d2, -amplitude * 0.365 * cos(b))
        return abs(d1) < abs(d2) ? pass1 + 0.36 * pass2 : pass2 + 0.36 * pass1
    }

    // Retain the shadow in each valley. Only the exposed walls take a strong tint.
    static func response(_ relief: Double) -> Double {
        min(1, max(0.065, 0.65 + relief / 111))
    }

    static func texture(_ field: Field) -> Surface? {
        let length = field.length, breadth = field.breadth
        guard length > 0, breadth > 12, length <= 16384, breadth <= 1024 else { return nil }
        let w = Int(ceil(length * 2)), h = Int(ceil(breadth * 2))
        var pixels = [UInt8](repeating: 255, count: w * h * 4)
        var mask = [UInt8](repeating: 0, count: w * h * 2)
        for j in 0..<h {
            let v = (Double(j) + 0.5) * breadth / Double(h)
            let grainV = (v - (field.side ? 3.2 : 3.36)) / field.scale
            for i in 0..<w {
                let u = (Double(i) + 0.5) * length / Double(w)
                let weight = field.barleyWeight(u, v)
                let grains = weight > 0 ? barley(u / field.scale, grainV) : 0
                let grooves = weight < 1 ? waves(u, v, pitch: field.pitch) : 0
                let relief = grooves + (grains - grooves) * weight
                let light = field.light(u, v)
                let l = 170 + light + relief * (1.09 + light * 0.003)
                let index = j * w + i
                pixels[4 * index] = UInt8(clamping: Int(l - 10))
                pixels[4 * index + 1] = UInt8(clamping: Int(l + 1))
                pixels[4 * index + 2] = UInt8(clamping: Int(l + 14))
                mask[2 * index] = UInt8(255 * response(relief))
                mask[2 * index + 1] = mask[2 * index]
            }
        }
        guard let source = CGDataProvider(data: Data(pixels) as CFData),
              let alpha = CGDataProvider(data: Data(mask) as CFData),
              let silver = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32,
                                   bytesPerRow: 4*w, space: CGColorSpaceCreateDeviceRGB(),
                                   bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                                   provider: source, decode: nil, shouldInterpolate: true, intent: .defaultIntent),
              let response = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 16,
                                     bytesPerRow: 2*w, space: CGColorSpaceCreateDeviceGray(),
                                     bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                     provider: alpha, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
        else { return nil }
        return Surface(silver: silver, response: response)
    }
}
