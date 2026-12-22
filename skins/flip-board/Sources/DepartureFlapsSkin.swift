import DockMagicKit
import SwiftUI

struct DepartureFlapsSkin: DockSkin {
    let id = "departure-flaps"
    let name = "Departure Flaps"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0) }
    var colors: SkinColors {
        SkinColors(palette: .obsidian, hover: .clear, pressed: .clear,
                   selected: .white.opacity(0.045), text: .white, secondaryText: .white,
                   separator: Color(metal: 0xbbbfc0))
    }

    func background(_ c: SkinContext) -> some View { DepartureBoard(c: c) }
}

private struct DepartureBoard: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let layout = FlapLayout(size:c.size, side:c.edge != .bottom, tiles:c.tiles,
                                controls:[c.addButton,c.settingsButton,c.pinButton].compactMap { $0 },
                                divider:c.separator)
        let leaves = layout.leaves
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                g.housing(size, rim:layout.rim, side:layout.side)
            }
            if !leaves.isEmpty {
                DMAnimation(c, fps: 12) { t in
                    SignalFlaps(frames:leaves, roll:Roll(time:t)).equatable()
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                cell(c.tiles[i], hot:c.hoveredIndex == i, down:c.pressedIndex == i)
            }
            if let r = c.addButton {
                cell(r, hot:c.hoveredControl == .add, down:c.pressedControl == .add, button:true)
            }
            if let r = c.settingsButton {
                cell(r, hot:c.hoveredControl == .settings, down:c.pressedControl == .settings, button:true)
            }
            if let r = c.pinButton {
                cell(r, hot:c.hoveredControl == .pin, down:c.pressedControl == .pin, button:true)
            }
        }
        .frame(width:c.size.width, height:c.size.height)
    }

    func cell(_ r: CGRect, hot: Bool, down: Bool, button: Bool = false) -> some View {
        let active = hot || down
        return TileFlap(progress:active ? 1 : 0, active:active, pressed:down, button:button)
            .frame(width:r.width, height:r.height)
            .position(x:r.midX, y:r.midY)
            .animation(active && !reduceMotion ? .linear(duration:Turn.hoverDuration) : nil, value:active)
    }
}

private struct SignalFlaps: View, Equatable {
    let frames: [CGRect]
    let roll: Roll
    var body: some View {
        Canvas { g, _ in
            for (i, r) in frames.enumerated() {
                let (from, to, progress) = roll.state(i, count:frames.count)
                g.plate(r, old:Face(from), new:Face(to), progress:progress, small:true)
            }
        }
    }
}

private struct TileFlap: View, Animatable {
    var progress: Double
    let active: Bool
    let pressed: Bool
    let button: Bool
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        Canvas { g, size in
            let r = CGRect(origin:.zero, size:size).insetBy(dx:0.7, dy:0.7)
            let matte = Face(0x232528, 0x090a0b, alpha:0.81)
            let light = pressed ? Face(0x43464a, 0x232629, alpha:0.86)
                                : Face(0x616469, 0x36393e, alpha:0.9)
            g.plate(r, old:matte, new:active ? light : matte, progress:active ? progress : 1,
                    small:false, button:button)
            if active {
                g.edge(r, min(5, min(r.width,r.height)*0.15), Color(metal:0xffcf24), button ? 1.35 : 2.15)
            }
            if !button { g.hinges(r, active:active) }
        }
    }
}
