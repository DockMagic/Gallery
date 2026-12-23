import DockMagicKit
import SwiftUI

struct ShyrdakScrollsSkin: DockSkin {
    let id = "shyrdak-scrolls"
    let name = "Shyrdak Scrolls"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: wool(0xffefd0), secondaryText: wool(0xf6d8aa), separator: wool(0xffda99))
    }
    func background(_ c: SkinContext) -> some View { Rug(c: c) }
}

func wool(_ hex: Int, _ opacity: Double = 1) -> Color {
    Color(red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
          blue: Double(hex & 255) / 255, opacity: opacity)
}

struct Rug: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var animate: Bool { c.dockVisible && !reduce && !c.isPreview }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                BindingEdge.draw(&g, c)
                for rect in c.tiles {
                    let plate = Plate(size: rect.size, side: c.edge != .bottom)
                    var local = g
                    local.translateBy(x: rect.minX, y: rect.minY)
                    plate.base(&local)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let r = c.tiles[i]
                let active = c.hoveredIndex == i || c.pressedIndex == i
                let down = c.pressedIndex == i
                let plate = Plate(size: r.size, side: c.edge != .bottom)
                Inlay(plate: plate, phase: active ? (c.isPreview ? 0.51 : 1) : 0,
                      pressure: down ? 1 : 0)
                    .frame(width: r.width + 10, height: r.height + 10)
                    .animation(animate ? .easeInOut(duration: 0.6) : nil, value: active)
                    .animation(animate ? .easeOut(duration: 0.14) : nil, value: down)
                    .position(x: r.midX, y: r.midY)
                    .id(animate)
            }
            Canvas { g, size in
                g.clip(to: BindingEdge.outline(size))
                Nap.draw(&g, size)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .transaction { if !animate { $0.disablesAnimations = true } }
    }
}

// The texture is generated once, independent of pointer state or strip length.
enum Nap {
    static let fleece: CGImage? = {
        let n = 384
        var seed: UInt64 = 728441
        func sample() -> Double {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return Double(seed >> 48) / 65535 - 0.5
        }
        let grain = (0..<(n*n)).map { _ in sample() }
        var data = [UInt8]()
        for i in 0..<(n*n) {
            let a = grain[i] + 0.5 * grain[(i+n+1) % grain.count] + 0.23 * sample()
            let v = UInt8(min(255, abs(a)*64))
            let c: UInt8 = a < 0 ? 0 : v
            data.append(contentsOf: [c, c, c, v])
        }
        guard let provider = CGDataProvider(data: Data(data) as CFData) else { return nil }
        return CGImage(width:n, height:n, bitsPerComponent:8, bitsPerPixel:32, bytesPerRow:n*4,
                       space:CGColorSpaceCreateDeviceRGB(),
                       bitmapInfo:CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider:provider, decode:nil, shouldInterpolate:true, intent:.defaultIntent)
    }()
    static func draw(_ g: inout GraphicsContext, _ size: CGSize) {
        guard let fleece else { return }
        let texture = Image(decorative:fleece, scale:1)
        let area = Path(CGRect(origin:.zero, size:size))
        g.opacity = 0.73
        g.fill(area, with:.tiledImage(texture, scale:0.6))
        g.opacity = 0.32
        g.fill(area, with:.tiledImage(texture, scale:1.6))
    }
}
