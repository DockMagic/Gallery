import DockMagicKit
import SwiftUI

struct VaultBoltsSkin: DockSkin {
    let id = "vault-bolts"
    let name = "Vault Bolts"
    var colors: SkinColors {
        SkinColors(palette: .graphite, hover: .clear, pressed: .clear, selected: .white.opacity(0.055),
                   text: .white, secondaryText: .white, separator: .white.opacity(0.8))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    func background(_ c: SkinContext) -> some View { VaultWall(c: c) }
}

struct VaultWall: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let horizontal = c.edge == .bottom
        let controls = [c.pinButton, c.addButton, c.settingsButton, c.separator].compactMap { $0 }
        ZStack(alignment: .topLeading) {
            Steel(horizontal: horizontal, controls: controls, size: c.size)
                .equatable()
            ForEach(c.tiles.indices, id: \.self) { index in
                let tile = c.tiles[index]
                let pressed = c.pressedIndex == index
                let open = c.hoveredIndex == index || pressed
                let door = Door(size: tile.size, progress: open ? 1 : 0, pressed: pressed)
                Group {
                    if c.dockVisible && !reduceMotion && !c.isPreview {
                        door.animation(.linear(duration: open ? 1.32 : 1.02), value: open)
                    } else {
                        door.transaction { $0.animation = nil }
                    }
                }
                .position(x: tile.midX, y: tile.midY)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipped()
    }
}

func metal(_ rgb: Int) -> Color {
    Color(red: Double((rgb >> 16) & 255) / 255,
          green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
}

extension CGRect {
    func inset(_ d: CGFloat) -> CGRect { insetBy(dx: d, dy: d) }
    func rounded(_ r: CGFloat) -> Path { Path(roundedRect: self, cornerRadius: max(0, r)) }
}

extension GraphicsContext {
    func sheen(_ stops: [Int], _ a: CGPoint, _ b: CGPoint) -> Shading {
        .linearGradient(Gradient(colors: stops.map(metal)), startPoint: a, endPoint: b)
    }
}

// Coordinates along and across the strip keep the grain parallel to the long edge.
struct Steel: View, Equatable {
    let horizontal: Bool
    let controls: [CGRect]
    let size: CGSize

    static func panels(length: CGFloat, width: CGFloat) -> Int {
        max(1, Int((length / max(1, width * 1.32)).rounded()))
    }

    var body: some View {
        Canvas { g, _ in
            let length = horizontal ? size.width : size.height
            let width = horizontal ? size.height : size.width
            guard width > 0, length > 0 else { return }
            if !horizontal {
                g.translateBy(x: width, y: 0)
                g.rotate(by: .degrees(90))
            }
            let bar = CGRect(x: 0, y: 0, width: length, height: width)
            let count = Self.panels(length: length, width: width)
            let pitch = length / CGFloat(count)
            let outline = bar.rounded(9)
            g.clip(to: outline)
            g.fill(outline, with: g.sheen([0x939eaa,0xcbd4da,0x919ea9,0x6a7683,0xb3bdc4,0xaab6c1,0x6d7c8b],
                                         .zero, CGPoint(x: 0, y: width)))
            for i in 0..<count {
                let x = pitch * CGFloat(i)
                let panel = CGRect(x: x, y: 0, width: pitch, height: width)
                let reflection = Gradient(colors: [.black.opacity(0.16),.clear,.white.opacity(0.26),.clear,.black.opacity(0.13)])
                g.fill(Path(panel), with: .linearGradient(reflection, startPoint: CGPoint(x: x, y: 0),
                                                         endPoint: CGPoint(x: x + pitch, y: width * 0.38)))
                if i > 0 {
                    let seam = CGRect(x: x.rounded() - 1, y: 0, width: 1, height: width)
                    g.fill(Path(seam.offsetBy(dx: -1, dy: 0)), with: .color(.black.opacity(0.24)))
                    g.fill(Path(seam), with: .color(metal(0x16222e)))
                    g.fill(Path(seam.offsetBy(dx: 1, dy: 0)), with: .color(.white.opacity(0.86)))
                }
            }
            // Smoked steel at the ends behind the system glyphs, including the pin.
            for start in [true, false] {
                let midpoints = controls.map { horizontal ? $0.midX : $0.midY }
                let distances = midpoints.map { start ? $0 : length - $0 }.filter { $0 < length * 0.5 }
                guard let reach = distances.max() else { continue }
                let x = start ? reach + 3 : length - reach - 3
                let end = x + (start ? 12 : -12)
                let wash = Gradient(colors: [metal(0x0e1925).opacity(0.70), .clear])
                g.fill(outline, with: .linearGradient(wash, startPoint: CGPoint(x:x,y:0), endPoint:CGPoint(x:end,y:0)))
            }
            // Batch short machining marks into just two strokes.
            var bright = Path()
            var dark = Path()
            var seed: UInt32 = 93
            func uniform() -> CGFloat {
                seed = seed &* 1664525 &+ 1013904223
                return CGFloat(seed >> 16) / 65536
            }
            for row in 0..<Int(width * 2) {
                let y = CGFloat(row) * 0.5 + 0.25
                var x = -uniform() * 50
                while x < length {
                    let b = x + 10 + uniform() * 72
                    let segment = [CGPoint(x:x, y:y), CGPoint(x:b, y:y)]
                    if uniform() < 0.5 { bright.addLines(segment) } else { dark.addLines(segment) }
                    x = b + uniform() * 12
                }
            }
            g.stroke(bright, with:.color(.white.opacity(0.155)), lineWidth: 0.42)
            g.stroke(dark, with:.color(.black.opacity(0.15)), lineWidth: 0.42)
            g.stroke(bar.inset(0.85).rounded(8), with: g.sheen([0xf8fcff,0xa4b0b8,0x34404d], .zero, CGPoint(x:0,y:width)), lineWidth: 1.1)
            g.stroke(outline, with:.color(metal(0x202b38)), lineWidth: 1)
        }
        .frame(width:size.width,height:size.height)
    }
}
