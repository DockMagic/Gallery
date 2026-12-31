import DockMagicKit
import SwiftUI

struct CrewCapsulesSkin: DockSkin {
    let id = "crew-capsules"
    let name = "Crew Capsules"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(ink: 0x202b30), secondaryText: Color(ink: 0x464445),
                   separator: Color(ink: 0x826c55))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 0, shadow: true) }
    func background(_ c: SkinContext) -> some View { CrewWall(c: c) }
}

extension Color {
    init(ink: Int) {
        self.init(red: Double(ink >> 16 & 255) / 255,
                  green: Double(ink >> 8 & 255) / 255, blue: Double(ink & 255) / 255)
    }
}

// The lamp is in a recess in the fixed lower lip. Only the upper moulding lifts.
struct Berth {
    let face: CGRect
    let lamp: CGRect
    let radius: CGFloat
    let lift: CGFloat
    let unit: CGFloat
    let haloDepth: CGFloat

    let bevel: CGFloat
    let canvasMargin: CGFloat
    var frontRadius: CGFloat { radius - 2.5 * bevel }

    func raisedFace(_ rise: CGFloat) -> CGRect {
        let expansion = min(face.width * 0.01, 0.8) * rise
        return face.insetBy(dx: -expansion, dy: 0).offsetBy(dx: 0, dy: -lift * rise)
    }

    // Only this innermost surface carries text. The bevel is thicker below.
    func plainFace(_ rise: CGFloat) -> CGRect {
        raisedFace(rise).insetBy(dx: 1.9 * bevel, dy: 2.05 * bevel)
            .offsetBy(dx: 0, dy: -0.65 * bevel)
    }

    init(tile t: CGRect, bar: CGSize, side: Bool, next: CGRect?) {
        let u = min(1.55, (side ? bar.width : bar.height) / 77)
        unit = u
        bevel = min(1, u)
        canvasMargin = 14 * max(1, u)
        let square = !side && t.width < 1.25 * t.height
        let dx: CGFloat = side ? 1 : -1.15 * bevel
        let top = t.minY + (side ? 1.6 : (square ? 0 : 0.9)) * bevel
        let bottom = t.maxY + 1.4 * bevel
        face = CGRect(x: t.minX + dx, y: top, width: t.width - 2 * dx, height: bottom - top)
        radius = min(side ? 16.25 : 16, min(face.height, face.width) * 0.32)
        lift = min(3.5, max(0, top - 1))

        // The entire lens, its socket and the light spill stay in the last
        // seven points of the tile and the gutter below it, at every size.
        let short = side && t.height < 61 * u
        let target = side ? 0.49 * t.width : min(44 * u, 22 * u + 0.095 * t.width)
        let width = min(t.width * 0.56, max(24, target))
        let gap = side ? (next?.minY ?? t.maxY + 5) - t.maxY : bar.height - t.maxY
        let drop = min(short ? 3.9 : 2.65, max(0, gap - 1.5))
        let lensBottom = square ? min(bar.height - 1.15, t.maxY + 4 * u) : t.maxY + drop
        let desired = square ? 5.4 : (short ? 5.5 : (side ? 6.8 : 7.6))
        let room = lensBottom - t.maxY + 7
        let height = min(max(4.2, desired * u), room - 1.8)
        haloDepth = min(2.8 * u, room - height, side ? 2.6 : bar.height - lensBottom)
        lamp = CGRect(x: t.midX - width / 2, y: lensBottom - height, width: width, height: height)
    }
}

private struct CrewWall: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var body: some View {
        let side = c.edge != .bottom
        let moving = c.dockVisible && !reduced && !c.isPreview
        let bays = c.tiles.enumerated().map { i, t in
            Berth(tile: t, bar: c.size, side: side, next: c.tiles.indices.contains(i+1) ? c.tiles[i+1] : nil)
        }
        ZStack(alignment: .topLeading) {
            Hull(c: c, bays: bays, side: side)
            ForEach(bays.indices, id: \.self) { i in
                let bay = bays[i]
                let pressed = c.pressedIndex == i
                let active = (c.dockVisible || c.isPreview) && (pressed || c.hoveredIndex == i)
                let amount: CGFloat = active ? (c.isPreview ? 0.5 : 1) : 0
                let height: CGFloat = pressed && active ? 0.25 : (c.isPreview ? amount * 1.6 : amount)
                let margin = bay.canvasMargin
                Moulding(bay: bay, rise: height)
                    .frame(width: bay.face.width + 2 * margin, height: bay.face.height + 2 * margin)
                    .position(x: bay.face.midX, y: bay.face.midY)
                    .animation(moving ? .easeInOut(duration: 0.30) : nil, value: active)
                    .animation(moving ? .easeOut(duration: pressed ? 0.10 : 0.20) : nil, value: pressed)
                Port(bay: bay, fill: amount, pressure: pressed ? 1 : 0)
                    .frame(width: bay.lamp.width + 32 * bay.unit, height: bay.lamp.height + 22 * bay.unit)
                    .overlay {
                        if moving && i == bays.count - 1 && !active {
                            DMAnimation(c, fps: 8) { time in
                                Capsule()
                                    .fill(LinearGradient(colors: [Color(ink: 0xff8100), Color(ink: 0xffdd69),
                                                                  Color(ink: 0xff7800)],
                                                         startPoint: .top, endPoint: .bottom))
                                    .frame(width: bay.lamp.width, height: bay.lamp.height)
                                    .opacity(Port.beacon(at: time))
                            }
                            // Leave the half-second drain unobstructed on pointer exit.
                            .transition(.asymmetric(
                                insertion: .opacity.animation(.easeIn(duration: 0.3).delay(0.5)),
                                removal: .identity
                            ))
                        }
                    }
                    .position(x: bay.lamp.midX, y: bay.lamp.midY)
                    .zIndex(1)
                    .animation(moving ? .easeInOut(duration: active ? 0.4 : 0.5) : nil, value: amount)
                    .animation(moving ? .easeOut(duration: pressed ? 0.10 : 0.20) : nil, value: pressed)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
        .clipShape(RoundedRectangle(cornerRadius: min(c.size.width,c.size.height) * 0.415))
        .id(moving)
    }
}
