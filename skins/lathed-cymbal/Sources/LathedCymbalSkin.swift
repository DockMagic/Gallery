import DockMagicKit
import SwiftUI

struct LathedCymbalSkin: DockSkin {
    let id = "lathed-cymbal"
    let name = "Lathed Cymbal"

    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.105, green: 0.049, blue: 0.018),
                   secondaryText: Color(red: 0.20, green: 0.105, blue: 0.041),
                   separator: Color(red: 0.23, green: 0.10, blue: 0.02))
    }

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }

    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let shape = Blank(size:c.size, side:side,
                          plates:c.tiles.map { Turning($0, side:side) },
                          seats:[c.addButton, c.settingsButton, c.pinButton].compactMap { rect in
                              rect.map { Turning($0, side:side, control:true) }
                          })
        return LathedBar(c:c, shape:shape)
    }
}

private final class Surface {
    private var key: Blank?
    private var texture: CGImage?
    func image(_ shape: Blank) -> CGImage? {
        if key != shape {
            texture = Bronze(shape).render()
            key = shape
        }
        return texture
    }
}

private struct LathedBar: View {
    let c: SkinContext
    let shape: Blank
    @State private var surface = Surface()

    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var entry: Date?
    @State private var hit: Date?

    private func target(_ pressed: Bool) -> Turning? {
        if let index = pressed ? c.pressedIndex : c.hoveredIndex,
           shape.plates.indices.contains(index) { return shape.plates[index] }
        let button: CGRect?
        switch pressed ? c.pressedControl : c.hoveredControl {
        case .add: button = c.addButton
        case .settings: button = c.settingsButton
        case .pin: button = c.pinButton
        default: button = nil
        }
        return button.map { Turning($0,side:shape.side,control:true) }
    }

    private var moving: Bool { c.dockVisible && !reduce && !c.isPreview }

    private func light(_ active: Turning, down: Bool, elapsed: Double, impact: Double?) -> some View {
        Canvas { g, _ in
            g.clip(to:shape.faces, options:.inverse)
            Orbit(active).reflection(&g, elapsed:elapsed, impact:impact, down:down)
        }.blendMode(.hardLight)
    }

    var body: some View {
        let down = target(true)
        let active = down ?? target(false)
        ZStack {
            Color(red:0.98,green:0.83,blue:0.53)
            if let metal = surface.image(shape) {
                Image(decorative:metal, scale:2).resizable()
            }
            if moving {
                DMAnimation(c, fps: 6) { t in
                    Canvas { g, _ in shape.glints(&g, time:t) }
                }.blendMode(.hardLight)
            }
            if let active {
                if moving && (entry != nil || hit != nil) {
                    DMAnimation(c, fps: 30) { _ in
                        let now = Date()
                        light(active, down:down != nil,
                              elapsed:entry.map { now.timeIntervalSince($0) } ?? 1.6,
                              impact:hit.map { now.timeIntervalSince($0) })
                    }
                } else {
                    light(active, down:down != nil, elapsed:c.isPreview ? 0.635 : 1.6, impact:nil)
                }
            }
        }
        .compositingGroup()
        .task(id: moving ? active : nil) {
            entry = nil
            hit = nil
            guard moving && active != nil else { return }
            entry = Date()
            do { try await Task.sleep(nanoseconds:1_600_000_000) } catch { return }
            entry = nil
        }
        .onChange(of: down) { _, next in
            if next != nil && moving { hit = Date() }
        }
        .task(id:hit) {
            guard hit != nil else { return }
            do { try await Task.sleep(nanoseconds:400_000_000) } catch { return }
            hit = nil
        }
        .frame(width:c.size.width,height:c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: shape.corner, style:.circular))
    }
}
