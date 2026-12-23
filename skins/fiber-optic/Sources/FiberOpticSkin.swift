import DockMagicKit
import SwiftUI

struct FiberOpticSkin: DockSkin {
    let id = "fiber-optic"
    let name = "Fiber Optic"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear, selected: .clear,
                   text: .white, secondaryText: .white, separator: .white.opacity(0.72))
    }

    func background(_ c: SkinContext) -> some View {
        OpticalBar(c: c, loom: Loom(c), target: Target(c))
    }
}

struct Target: Equatable {
    let active: Int?
    let pressed: Bool
    let button: CGRect?

    init(_ c: SkinContext) {
        active = c.pressedIndex ?? c.hoveredIndex
        pressed = c.pressedIndex != nil || c.pressedControl != nil
        let control = c.pressedControl ?? c.hoveredControl
        let frame = control == .add ? c.addButton : control == .settings ? c.settingsButton : control == .pin ? c.pinButton : nil
        button = frame.map { c.edge == .bottom ? $0 : CGRect(x: $0.minY, y: $0.minX, width: $0.height, height: $0.width) }
    }
}

private struct Cable: View, Equatable {
    let loom: Loom
    var body: some View {
        Canvas { g, _ in loom.draw(in: &g) }
    }
}

struct OpticalBar: View {
    let c: SkinContext
    let loom: Loom
    let target: Target
    @Environment(\.accessibilityReduceMotion) private var reduce

    var body: some View {
        ZStack {
            Cable(loom: loom).equatable()
            if target.pressed || target.button != nil {
                Canvas { g, _ in loom.highlight(&g, target) }
            }
            if c.isPreview || reduce {
                Canvas { g, _ in loom.light(in: &g, target: target, time: 1.58) }
            } else {
                Transmission(c: c, loom: loom, target: target).id(target.active)
            }
        }
    }
}

private struct Transmission: View {
    let c: SkinContext
    let loom: Loom
    let target: Target
    @State private var start = Date()

    var body: some View {
        DMAnimation(c, fps: target.active == nil ? 9 : 16) { t in
            let elapsed = target.active == nil ? t : max(0, Date().timeIntervalSince(start))
            Canvas { g, _ in loom.light(in: &g, target: target, time: elapsed) }
        }
    }
}
