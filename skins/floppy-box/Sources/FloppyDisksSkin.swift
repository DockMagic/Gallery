import DockMagicKit
import SwiftUI

struct FloppyDisksSkin: DockSkin {
    let id = "floppy-disks"
    let name = "Floppy Disks"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 6) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear, text: .black,
                   secondaryText: Color(white: 0.19), separator: Color(white: 0.24))
    }
    func background(_ c: SkinContext) -> some View { DiskBox(c: c) }
}

// In tray coordinates x runs along the row. The desktop-facing edge is y = 0.
struct DiskBox: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduce
    var side: Bool { c.edge != .bottom }
    var depth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    func local(_ r: CGRect) -> CGRect {
        guard side else { return r }
        return CGRect(x: r.minY, y: c.edge == .left ? depth - r.maxX : r.minX,
                      width: r.height, height: r.width)
    }
    func orient(_ g: inout GraphicsContext) {
        if side {
            if c.edge == .left { g.translateBy(x: depth, y: 0) }
            g.rotate(by: .degrees(90))
            if c.edge == .right { g.scaleBy(x: 1, y: -1) }
        }
    }

    // Do not borrow space occupied by a pin or the disk above this one.
    func headroom(_ i: Int) -> CGFloat {
        guard side else { return 0 }
        let prior = i > 0 ? c.tiles[i-1] : nil
        let gap = c.tiles[i].minY - (prior?.maxY ?? c.pinButton?.maxY ?? 0)
        let tail: CGFloat = prior.map { $0.height < depth*0.8 ? 2.5 * min(1.6,depth/77) : 0 } ?? 1.7
        return max(0, min(5.25, gap - tail - 0.5))
    }

    var body: some View {
        let moving = !reduce && !c.isPreview && c.dockVisible
        ZStack(alignment: .topLeading) {
            Canvas { g, _ in
                orient(&g)
                let tray = Tray(g: g, w: length, h: depth, side: side)
                tray.base()
                let frames = c.tiles.map(local)
                for (i, f) in frames.enumerated() {
                    tray.slot(f)
                    if i > 0 { tray.divider(from: frames[i-1].maxX, to: f.minX, index: i) }
                }
                if let r = c.separator {
                    tray.partition(local(r))
                }
                if let pin = c.pinButton {
                    tray.shoulders(local(pin))
                }
                if let add = c.addButton, let settings = c.settingsButton {
                    let keys = local(add).union(local(settings))
                    if side {
                        tray.shoulders(keys)
                    } else {
                        tray.keyBank(keys, after: c.separator?.maxX ?? frames.last?.maxX ?? 0)
                    }
                }
                if let r = c.pinButton {
                    tray.key(local(r), c.hoveredControl == .pin, c.pressedControl == .pin)
                }
                if let r = c.addButton {
                    tray.key(local(r), c.hoveredControl == .add, c.pressedControl == .add)
                }
                if let r = c.settingsButton {
                    tray.key(local(r), c.hoveredControl == .settings, c.pressedControl == .settings)
                }
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let f = c.tiles[i]
                let down = c.pressedIndex == i && (c.dockVisible || c.isPreview)
                let up = (c.hoveredIndex == i && (c.dockVisible || c.isPreview)) || down
                let span = side ? f.height : f.width
                let offset = side ? f.minY : f.minX
                DiskLayer(span: span, depth: depth, side: side, index: i,
                          phase: up ? (c.isPreview ? 0.48 : 1) : 0, press: down ? 1 : 0, headroom: headroom(i))
                    .animation(moving ? .linear(duration: up ? 0.4 : 0.3) : nil, value: up)
                    .animation(moving ? .easeOut(duration: 0.14) : nil, value: down)
                    .transaction { if !moving { $0.disablesAnimations = true; $0.animation = nil } }
                    .frame(width: side ? depth : span + 6, height: side ? span + 12 : depth)
                    .offset(x: side ? 0 : offset - 3, y: side ? offset - 6 : 0)
            }
        }
        .id(moving)
        .frame(width: c.size.width, height: c.size.height, alignment: .topLeading)
    }
}

struct DiskLayer: View, Animatable {
    let span, depth: CGFloat
    let side: Bool
    let index: Int
    var phase, press: CGFloat
    var headroom: CGFloat = 4.5
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(phase, press) }
        set { phase = newValue.first; press = newValue.second }
    }
    var body: some View {
        Canvas { g, _ in
            let fit = DiskFit(span: span, depth: depth, side: side, phase: phase, press: press, headroom: headroom)
            g.translateBy(x: side ? 0 : 3, y: side ? 6 : 0)
            DiskArt(g: g, fit: fit, index: index).draw()
        }
    }
}

struct DiskFit {
    let span, depth: CGFloat
    let side: Bool
    let phase, press: CGFloat
    var headroom: CGFloat = 4.5
    var unit: CGFloat { min(1.6, depth / 77) }
    var width: CGFloat { side ? depth : span }
    var height: CGFloat { side ? span : depth }
    var square: Bool { !side && span <= depth * 0.89 }
    var narrow: Bool { side && span < depth * 0.8 }
    var tight: Bool { square || narrow }
    var small: Bool { !side && span < depth * 1.25 }
    static func ease(_ t: CGFloat) -> CGFloat {
        let x = min(1, max(0, t))
        return x * x * (3 - 2*x)
    }
    var lift: CGFloat { Self.ease(phase / 0.76) * (1 - press * 0.64) }
    var slide: CGFloat {
        let t = phase
        let extensionRatio = 1 + overshoot / travel
        if t < 0.66 { return extensionRatio * Self.ease((t - 0.08) / 0.58) }
        if t < 0.88 { return extensionRatio - (extensionRatio - 0.975) * Self.ease((t - 0.66) / 0.22) }
        return 0.975 + 0.025 * Self.ease((t - 0.88) / 0.12)
    }
    // The front edge comes out of the deep pocket. The back edge has
    // less travel, especially where a gauge fills the center of the label.
    var top: CGFloat {
        if narrow { return -headroom + 0.95 * (1 - lift) }
        if side { return max(-headroom, (2.3 - 4.55 * lift) * unit) }
        return (0.68 + (square ? 0.92 : 3.45) * (1 - lift)) * unit
    }
    var seatedFoot: CGFloat {
        if narrow { return height + 0.95 * unit }
        return height - (side ? 2.3 : 3.6) * unit
    }
    var foot: CGFloat {
        let distance: CGFloat = narrow ? 3.85 : square ? 7.45 : side ? 8.4 : 9.5
        return seatedFoot - distance * unit * lift
    }
    var shutterH: CGFloat {
        if narrow { return min(6.2, height * 0.11, 2.6*unit + headroom) }
        if square { return 7.7 * unit }
        if side { return min(14 * unit, height * 0.174) }
        return 12.3 * unit
    }
    var labelTop: CGFloat { top + shutterH + (tight ? 0.6 : 1.55) * unit }
    var labelBase: CGFloat {
        if narrow { return foot }
        if square { return min(foot, height - 9.5*unit) }
        let minimum = side ? height * 0.81 : height - 16.4 * unit
        return min(foot - 2.5*unit, max(minimum, foot - 9.7*unit))
    }
    var overhang: CGFloat { side ? -3.5*unit : small ? 2.28 : 0.65 }
    var labelX: CGFloat {
        if side { return (narrow ? 9.3 : 10.3) * unit }
        return square ? 0.4 : small ? 3.6*unit : 1.6*unit
    }
    var notch: CGFloat { tight ? min(width*0.14,8.3*unit) : 0 }
    var cut: CGFloat { min(11.5*unit, width*0.179) }
    var overshoot: CGFloat { min(2*unit, width * 0.026) }
    var slotW: CGFloat { min(width*0.334, max(15, min(width*0.244, 24*unit))) }
    var travel: CGFloat { slotW + min(width * (width < 50 ? 0.034 : 0.043), 8*unit) }
    var metalW: CGFloat {
        let room = width + 2*overhang - cut - 3.8*unit - travel - overshoot
        return min(room, width * 0.475, 63*unit)
    }
    var laneWidth: CGFloat { metalW + travel + overshoot + 1.8*unit }
    var laneX: CGFloat { min((width-laneWidth)/2, width+overhang-cut-laneWidth-0.8*unit) }
    var metalX: CGFloat { laneX + 0.9*unit + slide * travel }
    var slotX: CGFloat { laneX + 1.95*unit }
    var window: CGFloat { max(0, min(shutterH*0.69, metalW - slotW - 3.5*unit, 10*unit)) }
}
