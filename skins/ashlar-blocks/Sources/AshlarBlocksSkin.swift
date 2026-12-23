import DockMagicKit
import SwiftUI

struct AshlarBlocksSkin: DockSkin {
    let id = "ashlar-blocks"
    let name = "Ashlar Blocks"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: sand(0x301907), secondaryText: sand(0x563319),
                   separator: sand(0x73411f))
    }
    func background(_ c: SkinContext) -> some View { Masonry(c: c) }
}

struct BlockPlan {
    let tile: CGRect
    let size: CGSize
    let direction: Int // 0 projects up, 1 right, -1 left
    var horizontal: Bool { direction == 0 }
    var scale: CGFloat { max(0.25,min(1.65, (horizontal ? size.height : size.width) / 77)) }
    var compact: Bool { horizontal ? tile.width < tile.height * 1.32 : tile.height < tile.width * 0.91 }
    var travel: CGFloat { min(7, scale * 7) }
    var ringRadius: CGFloat { tile.height * 0.355 }
    var clearY: CGFloat { max(0, size.height/2 - ringRadius - 8) }
    var sideLimit: CGFloat {
        compact ? min(11.15*scale, size.width/2-ringRadius-8) : 12.1*scale
    }
    var smallEnd: CGFloat { max(0, min(8.5*scale, (rest.width - 2*ringRadius - 16.1)/2)) }
    var crown: CGFloat {
        // Reserve enough face for a chart spanning just over half the tile height.
        size.height * 0.5 - tile.height * 0.26 - 5
    }
    var gaugeClearance: CGRect {
        let radius = ringRadius + 8
        return CGRect(x:tile.midX-radius,y:tile.midY-radius,width:radius*2,height:radius*2)
    }
    func returnDepth(_ lift: CGFloat) -> CGFloat {
        let v = max(0,lift)
        if horizontal && compact { return min(rest.minY-0.5,(1 + 5*v)*scale) }
        return max(0.6,1.35*scale + travel*v*(horizontal ? 0.8 : 0.93))
    }
    var bounds: CGRect {
        if horizontal {
            return CGRect(x: tile.minX - 5, y: 0, width: tile.width + 10, height: size.height)
        }
        return CGRect(x: 0, y: tile.minY - 2.5, width: size.width, height: tile.height + 5)
    }
    var rest: CGRect {
        let s = scale
        if horizontal {
            let cap = compact ? max(1,clearY - 1.45*s) : 9.7*s
            let foot = compact ? cap : 10.45*s
            return CGRect(x: tile.minX - 3.95, y: cap, width: tile.width + 7.9,
                          height: size.height - cap - foot)
        }
        return CGRect(x: (direction > 0 ? 4.1 : 6.1)*s, y: tile.minY - 1.55, width: size.width - 10.2*s,
                      height: tile.height + 3.1)
    }
    func front(_ lift: CGFloat) -> CGRect {
        let d = lift * travel
        let step = CGFloat(direction)
        if horizontal {
            if compact {
                // The gauge nearly touches both beds. Project the depth into the return.
                let edge = max(0,lift) * min(travel,rest.minY-0.65)
                return CGRect(x: rest.minX, y: rest.minY - edge, width: rest.width,
                              height: rest.height + edge)
            }
            // The front projects over the coping. Its lower lip advances less,
            // preserving the chart's clearance as the underside comes into view.
            let rise = max(0,d) * 0.42
            let face = rest.offsetBy(dx: 0, dy: -d)
            return CGRect(x: face.minX, y: face.minY, width: face.width, height: face.height + rise)
        }
        let s = scale
        let limit = max(0, min(6.8*s, sideLimit - 5.25*s))
        let back = min(d,limit*max(0,lift))
        let leading = min(d,5.45*s*max(0,lift))
        let shift = direction > 0 ? back : leading
        let width = rest.width - back + leading
        return CGRect(x: rest.minX + step*shift, y: rest.minY, width: width, height: rest.height)
    }
}

struct Masonry: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let direction = c.edge == .bottom ? 0 : (c.edge == .left ? 1 : -1)
        let moving = c.dockVisible && !reduced && !c.isPreview
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                wall(&g, size, c)
            }
            ForEach(Array(c.tiles.indices), id: \.self) { i in
                let plan = BlockPlan(tile: c.tiles[i], size: c.size, direction: direction)
                let hovered = c.hoveredIndex == i
                let pressed = c.pressedIndex == i
                ProjectingStone(plan: plan, index: i,
                                extent: hovered ? (c.isPreview ? 0.68 : 1) : 0,
                                pressure: pressed ? 1 : 0,
                                shedding: hovered && (moving || c.isPreview))
                    .frame(width: plan.bounds.width, height: plan.bounds.height)
                    .position(x: plan.bounds.midX, y: plan.bounds.midY)
                    .animation(moving ? .easeInOut(duration: 0.2) : nil, value: pressed)
                    .animation(moving ? .linear(duration: hovered ? 0.8 : 0.7) : nil, value: hovered)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .id(moving)
    }
}

struct ProjectingStone: View, Animatable {
    let plan: BlockPlan
    let index: Int
    var extent: CGFloat
    var pressure: CGFloat
    let shedding: Bool
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(extent, pressure) }
        set { extent = newValue.first; pressure = newValue.second }
    }

    static func depth(_ t: CGFloat, _ pressure: CGFloat) -> CGFloat {
        let eased = t*t*(3 - 2*t)
        // Two small hesitations as the block rubs against its bed.
        let drag = sin(t * .pi * 5) * t * (1-t) * 0.15
        return max(-0.18, eased + drag - pressure * (4/7))
    }

    var body: some View {
        let lift = Self.depth(extent, pressure)
        Canvas { g, _ in
            let b = plan.bounds
            g.translateBy(x: -b.minX, y: -b.minY)
            dress(&g, plan, index, lift)
            if shedding && extent > 0 && extent < 1 {
                grit(&g, plan, index, lift, extent)
            }
        }
    }
}
