import DockMagicKit
import SwiftUI

struct SplitToneSkin: DockSkin {
    static let riseTime = 0.18
    static let fallTime = 0.22
    let id = "split-tone"
    let name = "Split Tone"
    static let bone = Color(red: 0.986, green: 0.961, blue: 0.906)
    static let clay = Color(red: 0.887, green: 0.634, blue: 0.598)

    var shell: SkinShell { SkinShell(material: false, cornerRadius: 14, shadow: false) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(white: 0.15), secondaryText: Color(white: 0.235),
                   separator: Color(white: 0.15).opacity(0.4))
    }

    func background(_ c: SkinContext) -> some View { SplitToneBackground(c: c) }
}

// Measure depth from the screen edge and length along the row or column.
struct SplitAxis {
    let size: CGSize
    let vertical: Bool
    let left: Bool
    var depth: CGFloat { vertical ? size.width : size.height }
    var length: CGFloat { vertical ? size.height : size.width }
    // Keep even the pressed edge inside the margin beside small labels and icons.
    var band: CGFloat { min(5, (depth * 0.10).rounded()) }

    func point(_ along: CGFloat, _ inward: CGFloat) -> CGPoint {
        if vertical { return CGPoint(x: left ? inward : depth - inward, y: along) }
        return CGPoint(x: along, y: depth - inward)
    }

    func rise(pressed: Bool) -> CGFloat {
        let lift = min(4, (depth * 0.085).rounded())
        return lift + (pressed ? 1 : 0)
    }
}

struct ClayStep: Shape {
    let axis: SplitAxis
    let tile: CGRect
    var rise: CGFloat
    var animatableData: CGFloat {
        get { rise }
        set { rise = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard rise > 0 else { return Path() }
        let a = axis.vertical ? tile.minY : tile.minX
        let b = axis.vertical ? tile.maxY : tile.maxX
        let r = min(rise / 2, (b - a) / 5)
        let base = axis.band
        let top = base + rise
        let p = axis.point
        var path = Path()
        // Overlap the strip by one point to avoid a seam during animation.
        path.move(to: p(a, base - 1))
        path.addLine(to: p(a, base))
        path.addQuadCurve(to: p(a+r, base+r), control: p(a+r, base))
        path.addLine(to: p(a+r, top-r))
        path.addQuadCurve(to: p(a+2*r, top), control: p(a+r, top))
        path.addLine(to: p(b-2*r, top))
        path.addQuadCurve(to: p(b-r, top-r), control: p(b-r, top))
        path.addLine(to: p(b-r, base+r))
        path.addQuadCurve(to: p(b, base), control: p(b-r, base))
        path.addLine(to: p(b, base-1))
        path.closeSubpath()
        return path
    }
}

struct SplitToneBackground: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let axis = SplitAxis(size: c.size, vertical: c.edge != .bottom, left: c.edge == .left)
        let active = c.pressedIndex ?? c.hoveredIndex
        ZStack(alignment: .topLeading) {
            SplitToneSkin.bone
            SplitToneSkin.clay
                .frame(width: axis.vertical ? axis.band : axis.length,
                       height: axis.vertical ? axis.length : axis.band)
                .position(axis.point(axis.length / 2, axis.band / 2))
            ForEach(c.tiles.indices, id: \.self) { i in
                let lift = active == i ? axis.rise(pressed: c.pressedIndex == i) : 0
                ClayStep(axis: axis, tile: c.tiles[i], rise: lift)
                    .fill(SplitToneSkin.clay)
                    .animation(reduceMotion ? nil : .easeInOut(duration: lift > 0 ? SplitToneSkin.riseTime : SplitToneSkin.fallTime), value: lift)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
