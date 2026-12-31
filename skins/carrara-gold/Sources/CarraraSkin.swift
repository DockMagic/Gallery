import DockMagicKit
import SwiftUI

struct CarraraSkin: DockSkin {
    let id = "carrara"
    let name = "Carrara Gold"

    var colors: SkinColors {
        let honey = Color(red: 0.78, green: 0.51, blue: 0.11)
        return SkinColors(hover: honey.opacity(0.11), pressed: honey.opacity(0.23),
                          selected: honey.opacity(0.16), text: Color(white: 0.09),
                          secondaryText: Color(white: 0.24),
                          separator: Color(red: 0.52, green: 0.36, blue: 0.13))
    }

    func background(_ c: SkinContext) -> some View {
        Canvas { context, size in
            let side = c.edge != .bottom
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(white: 0.97)))
            if let stone = Self.stone {
                var slab = context
                if side {
                    slab.translateBy(x: size.width, y: 0)
                    slab.rotate(by: .degrees(90))
                }
                let length = side ? size.height : size.width
                let depth = side ? size.width : size.height
                let scale = max(1, length / 1440, depth / 160)
                slab.draw(Image(decorative: stone, scale: 2), in:
                    CGRect(x: 0, y: 0, width: 1440 * scale, height: 160 * scale))
            }

            let gold = Gradient(colors: [
                Color(red: 0.53, green: 0.32, blue: 0.06),
                Color(red: 0.94, green: 0.78, blue: 0.40),
                Color(red: 0.66, green: 0.43, blue: 0.10),
                Color(red: 0.89, green: 0.69, blue: 0.27),
                Color(red: 0.46, green: 0.29, blue: 0.06)
            ])
            for rect in c.occupied {
                let small = min(rect.width, rect.height) < 30
                let frame = rect.insetBy(dx: -1, dy: -1)
                let radius = min(11, min(frame.width, frame.height) * 0.28)
                let path = Path(roundedRect: frame, cornerRadius: radius, style: .continuous)
                context.fill(path, with: .color(.white.opacity(0.49)))
                context.stroke(path, with: .color(Color.brown.opacity(0.32)), lineWidth: small ? 1.3 : 1.8)
                context.stroke(path, with: .linearGradient(gold,
                    startPoint: CGPoint(x: frame.minX, y: frame.minY),
                    endPoint: CGPoint(x: frame.maxX, y: frame.maxY)), lineWidth: small ? 0.85 : 1.15)
            }
        }
    }

    // A single slab cut along warped mineral seams, sampled once at Retina resolution.
    private static let stone: CGImage? = {
        let width = 2880, height = 320
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        var seed: UInt32 = 3271
        let field = (0..<65536).map { _ -> Double in
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed >> 16) / 32768 - 1
        }
        func noise(_ x: Double, _ y: Double) -> Double {
            let i = Int(floor(x)), j = Int(floor(y))
            let fx = x - Double(i), fy = y - Double(j)
            let u = fx * fx * (3 - 2 * fx), v = fy * fy * (3 - 2 * fy)
            func row(_ k: Int) -> Double {
                let base = (k & 255) * 256
                let a = field[base + (i & 255)]
                return a + u * (field[base + ((i+1) & 255)] - a)
            }
            return row(j) * (1-v) + row(j+1) * v
        }
        for j in 0..<height {
            for i in 0..<width {
                let x = Double(i)/2, y = Double(j)/2
                let u = x * 0.58 + y * 0.82, v = x * 0.82 - y * 0.58
                let cloud = noise(x/39, y/32)
                let grain = noise(x, y)
                let warp = 16 * noise(u/27, v/40) + 6 * noise(u/11, v/17)
                    + 2.4 * noise(u/4, v/6) + 0.95 * noise(u/1.6, v/2.5) + 0.4 * grain
                let p = u + warp
                let d = abs(noise(p/49, v/88) + 0.19 * noise(p/13, v/30))
                let branch = abs(noise(p/23, v/47))
                let vein = 47/(1 + 2200*d*d) + 26/(1 + 60*d*d)
                let haze = 17/(1 + 800*branch*branch) + 8 * noise(p/9, v/25)
                let shade = (vein + haze) * (0.88 + 0.4 * cloud) + 10 * cloud + 4 * grain
                let value = max(128, min(252, Int(245 - shade)))
                let k = (j * width + i) * 4
                pixels[k] = UInt8(value)
                pixels[k+1] = UInt8(value+1)
                pixels[k+2] = UInt8(value+3)
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width*4, space: CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
                       provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }()
}
