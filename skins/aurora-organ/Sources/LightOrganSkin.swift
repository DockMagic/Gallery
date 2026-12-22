import DockMagicKit
import SwiftUI

struct LightOrganSkin: DockSkin {
    let id = "light-organ"
    let name = "Light Organ"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 11) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: .white,
                   secondaryText: Color(red: 0.90, green: 0.93, blue: 1),
                   separator: .white.opacity(0.52))
    }
    func background(_ c: SkinContext) -> some View { OrganView(c: c) }
}

struct OrganScene {
    let banks: [Bank]

    let size: CGSize

    init(size: CGSize, side: Bool, tiles: [CGRect], separator: CGRect?) {
        self.size = size
        let length = side ? size.height : size.width
        let split = separator.map { side ? $0.midY : $0.midX } ?? (tiles.last.map { side ? $0.maxY : $0.maxX } ?? 0)
        var result = [Bank]()
        var start = 0
        func append(_ a: Double, _ b: Double, _ index: Int?) {
            guard b - a >= 6 else { return }
            let rect = side
                ? CGRect(x: 1, y: a, width: size.width - 2, height: b - a)
                : CGRect(x: a, y: 0, width: b - a, height: size.height)
            let bank = Bank(rect, index: index, side: side, size: size, start: start)
            result.append(bank)
            start += bank.pipes.count
        }
        for (i, rect) in tiles.enumerated() {
            let prev = i > 0 ? tiles[i - 1] : nil
            let next = i + 1 < tiles.count ? tiles[i + 1] : nil
            let a = side ? rect.minY : rect.minX
            let b = side ? rect.maxY : rect.maxX
            let low = prev.map { (a + (side ? $0.maxY : $0.maxX)) / 2 } ?? (side ? 3 : 5)
            let high = next.map { (b + (side ? $0.minY : $0.minX)) / 2 } ?? min(split - 1, b + 3)
            append(low, high, i)
        }
        if tiles.isEmpty && split > 12 { append(5, split - 1, nil) }
        append(split + 2, length - 5, nil)
        banks = result
    }
}

private struct OrganView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var changed: Date?
    @State private var previous: Int?
    @State private var releasedAge = 5.0

    var body: some View {
        let scene = OrganScene(size: c.size, side: c.edge != .bottom, tiles: c.tiles, separator: c.separator)
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack {
            Canvas { ctx, _ in
                for bank in scene.banks { bank.glass(&ctx) }
            }.background(Color.black)
            DMAnimation(c, fps: 9) { time in
                Canvas { ctx, _ in
                    let age = still ? 5 : -(changed?.timeIntervalSinceNow ?? -5)
                    for bank in scene.banks {
                        let focus = bank.index != nil && bank.index == active
                        let tail = bank.index != nil && bank.index == previous
                        bank.play(&ctx, time: time, age: focus ? age : releasedAge,
                                  power: focus ? 1 : (tail ? 1 - Music.smooth(age / 0.48) : 0))
                    }
                }
            }
            Canvas { ctx, _ in
                for bank in scene.banks {
                    guard let index = bank.index else { continue }
                    let frame = c.tiles[index]
                    let hover = index == active
                    bank.frost(&ctx, tile: frame, active: hover, pressed: index == c.pressedIndex)
                }
                func button(_ frame: CGRect?, _ hover: Bool, _ press: Bool) {
                    guard let frame else { return }
                    let plate = Path(roundedRect: frame, cornerRadius: frame.width * 0.34)
                    ctx.fill(plate, with: .color(.black.opacity(press ? 0.60 : hover ? 0.63 : 0.76)))
                    ctx.stroke(plate, with: .color(.white.opacity(hover ? 0.85 : 0.19)), lineWidth: hover ? 1.3 : 0.7)
                }
                button(c.addButton, c.hoveredControl == .add, c.pressedControl == .add)
                button(c.settingsButton, c.hoveredControl == .settings, c.pressedControl == .settings)
                button(c.pinButton, c.hoveredControl == .pin, c.pressedControl == .pin)
                let outline = CGRect(origin: .zero, size: scene.size).insetBy(dx: 0.5, dy: 0.5)
                ctx.stroke(Path(roundedRect: outline, cornerRadius: 10.5), with: .color(.white.opacity(0.22)))
            }
        }
        .onChange(of: active) { old, _ in
            releasedAge = still ? 5 : -(changed?.timeIntervalSinceNow ?? -5)
            previous = old
            changed = Date()
        }
    }
}
