import DockMagicKit
import SwiftUI

struct GaugedArchesSkin: DockSkin {
    let id = "gauged-arches"
    let name = "Gauged Arches"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.136, green: 0.126, blue: 0.125),
                   secondaryText: Color(red: 0.283, green: 0.261, blue: 0.247),
                   separator: Color.stone(0x634433))
    }

    func background(_ c: SkinContext) -> some View { WallView(c: c) }
}

private struct WallView: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var body: some View {
        let side = c.edge != .bottom
        let left = c.edge == .left
        let plan = Masonry(size: c.size, tiles: c.tiles, side: side, left: left, separator: c.separator)
        let moves = c.dockVisible && !c.isPreview && !reduce
        ZStack {
            BrickWall(masonry: plan)
            ForEach(plan.runs.indices, id: \.self) { index in
                let run = plan.runs[index]
                let hover = run.owners.contains { c.hoveredIndex == $0 || c.pressedIndex == $0 }
                let down = run.owners.contains { c.pressedIndex == $0 }
                BrickCourse(run:run, phase:hover ? (c.isPreview ? 0.57 : 1) : 0,
                            pressure: down ? 1 : 0)
                    .frame(width:run.bounds.width, height:run.bounds.height)
                    .position(x:run.bounds.midX,y:run.bounds.midY)
                    .animation(moves ? .linear(duration:run.duration) : nil, value:hover)
                    .animation(moves ? .easeInOut(duration:down ? 0.14 : 0.26) : nil, value:down)
            }
            WindowLight(c:c, masonry:plan, moves:moves)
            Coping(masonry:plan,side:side,left:left)
            if let r = c.addButton {
                Seat(box:r, hot:c.hoveredControl == .add, pressed:c.pressedControl == .add)
            }
            if let r = c.settingsButton {
                Seat(box:r, hot:c.hoveredControl == .settings, pressed:c.pressedControl == .settings)
            }
            if let r = c.pinButton {
                Seat(box:r, hot:c.hoveredControl == .pin, pressed:c.pressedControl == .pin)
            }
        }
        .id(moves)
    }
}

private struct Seat: View {
    let box: CGRect
    let hot, pressed: Bool
    var body: some View {
        Canvas { g, _ in
            let d = min(box.width,box.height)
            let rad = d*0.49
            let offset: CGFloat = pressed ? 1.0 : (hot ? -0.6 : 0)
            let disc = CGRect(x: box.midX-rad, y: box.midY-rad, width:2*rad, height:2*rad)
            g.flat(Path(ellipseIn:disc.insetBy(dx:-1.3,dy:-1.3)),0x60281a)
            g.wash(Path(ellipseIn:disc),0xfff6df,0xad8867)
            g.wash(Path(ellipseIn:disc.insetBy(dx:1.3,dy:1.5).offsetBy(dx:0,dy:offset)),
                   0xfff6e1,0xe5ceb1)
        }
    }
}
