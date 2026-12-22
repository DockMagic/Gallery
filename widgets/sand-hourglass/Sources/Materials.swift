import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255) / 255, green: Double(rgb >> 8 & 255) / 255, blue: Double(rgb & 255) / 255)
    }
    static let umber = Color(0x392b20)
    static let walnut = Color(0x735a42)
}

extension Sand {
    var tones: [Color] {
        let colors: [Int]
        switch self {
        case .honey: colors = [0xffe7a0, 0xefae3a, 0xba6919, 0x864512]
        case .rose: colors = [0xffc8a0, 0xdc7052, 0xb04229, 0x762d21]
        case .jade: colors = [0xc3e9be, 0x60a788, 0x2b7866, 0x164c45]
        case .tide: colors = [0xb5e5ff, 0x569cc7, 0x29598c, 0x1c375c]
        case .dusk: colors = [0xe4c7f5, 0xa085c5, 0x735097, 0x462a66]
        }
        return colors.map { Color($0) }
    }
}

enum MaterialArt {
    static let brass = [0x56321a, 0xb17a34, 0xf4cb7a, 0xffedb7, 0xe0ad58, 0xbe8236, 0x8f5424, 0x613916, 0xb78337, 0xf9d795, 0x764117].map { Color($0) }

    // Use one small, repeatable grain texture for the stone, metal and individual grains.
    private static let grain: CGImage = {
        var seed: UInt32 = 3641
        var bytes = [UInt8]()
        for _ in 0..<(256 * 256) {
            seed = seed &* 1664525 &+ 1013904223
            bytes.append(UInt8(seed >> 24))
        }
        let provider = CGDataProvider(data: Data(bytes) as CFData)!
        let cg = CGImage(width: 256, height: 256, bitsPerComponent: 8, bitsPerPixel: 8,
            bytesPerRow: 256, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [],
            provider: provider, decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
        return cg
    }()

    static let noise = Image(decorative: grain, scale: 1)

    // Composite the three grain scales once within the actual Retina popup bounds.
    static let stone: Image = {
        let width = 732, height = 976
        let bounds = CGRect(x: 0, y: 0, width: width, height: height)
        let rgb = CGColorSpaceCreateDeviceRGB()
        let colors: [CGFloat] = [
            1, 0.988, 0.949, 1,
            0.933, 0.910, 0.867, 1,
            0.890, 0.851, 0.784, 1
        ]
        guard let context = CGContext(data: nil, width: width, height: height,
                    bitsPerComponent: 8, bytesPerRow: width * 4, space: rgb,
                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let gradient = CGGradient(colorSpace: rgb, colorComponents: colors,
                                       locations: nil, count: 3) else { return noise }
        context.drawLinearGradient(gradient, start: CGPoint(x:0, y:bounds.height),
                                   end: CGPoint(x:bounds.width, y:0), options: [])
        context.interpolationQuality = .low
        for (side, opacity) in [(256.0, 0.076), (32.0, 0.045), (8.0, 0.055)] {
            let origin = (256 - side) / 2
            let crop = CGRect(x:origin, y:origin, width:side, height:side)
            if let layer = grain.cropping(to:crop) {
                context.setAlpha(opacity)
                context.draw(layer, in: bounds)
            }
        }
        return Image(decorative: context.makeImage() ?? grain, scale: 2)
    }()
}

struct Limestone: View {
    var body: some View {
        MaterialArt.stone.resizable().allowsHitTesting(false)
    }
}

extension GraphicsContext {
    mutating func wash(_ path: Path, _ colors: [Color], _ a: CGPoint, _ b: CGPoint) {
        fill(path, with: .linearGradient(Gradient(colors: colors), startPoint: a, endPoint: b))
    }

    mutating func shine(_ path: Path, _ color: Color, _ width: Double) {
        stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
