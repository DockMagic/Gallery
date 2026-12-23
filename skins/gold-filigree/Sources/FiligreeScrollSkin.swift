import DockMagicKit
import SwiftUI

struct FiligreeScrollSkin: DockSkin {
    let id = "filigree-scroll"
    let name = "Filigree Scroll"
    var shell: SkinShell { .bare }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: .clear,
                   text: metal(0x351908), secondaryText: metal(0x633619), separator: metal(0x985012))
    }
    func background(_ c: SkinContext) -> some View { FiligreeBar(c: c) }
}

func metal(_ rgb: Int) -> Color {
    Color(red: Double((rgb >> 16) & 255) / 255,
          green: Double((rgb >> 8) & 255) / 255, blue: Double(rgb & 255) / 255)
}

func unit(_ v: CGFloat) -> CGFloat { min(1, max(0, v)) }
func smooth(_ v: CGFloat) -> CGFloat { let x = unit(v); return x*x*(3-2*x) }

struct Setting: Equatable {
    let compact: Bool
    let face: CGRect
    let radius: CGFloat
    let side: Bool

    var gauge: CGFloat { compact ? (side ? 2.55 : 2.24) : 3.25 }
    var surface: CGRect {
        face.insetBy(dx:gauge/2+0.42,dy:gauge/2+0.42)
    }

    init(slot: CGRect, width: CGFloat, side: Bool) {
        compact = side ? slot.width < 56 : slot.width < slot.height * 1.17
        self.side = side
        let wide = unit((slot.width / max(1, slot.height) - 1.04) / 0.52)
        let band = side ? min(8.2, width * 0.105) : min(13, slot.minY - 3.15 + wide * 10.5)
        // Only use the extra clearance of larger squares. The 45 pt face
        // already has just enough room for an 8 pt margin around the gauge.
        let inset = min(1.9, max(0, (slot.width-45)*0.105))
        let end = side ? min(10, max(-2.8, (slot.width - 59)/2)) : (compact ? -3.65+inset : -1.65)
        let depth = compact && !side ? 2.42+inset : min(max(2.65,band), width * 0.18)
        face = CGRect(x:slot.minX+end, y:depth, width:max(4,slot.width-2*end), height:width-depth*2)
        let small = min(face.height,face.width)
        radius = compact ? small * (side ? 0.45 : 0.5) : min(17, small*0.32)
    }
}

struct FiligreeBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    var side: Bool { c.edge != .bottom }
    var breadth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    func local(_ r: CGRect) -> CGRect {
        side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r
    }

    var body: some View {
        let settings = c.tiles.map { Setting(slot:local($0), width:breadth, side:side) }
        let buttons = [c.addButton, c.settingsButton, c.pinButton].map { $0.map(local) }
        let control = c.pressedControl ?? c.hoveredControl
        let selected = control == .add ? 0 : (control == .settings ? 1 : (control == .pin ? 2 : -1))
        let moving = c.dockVisible && !reduced && !c.isPreview
        ZStack(alignment:.topLeading) {
            Canvas { g, _ in
                if side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
                foundation(&g, length:length, width:breadth, plates:settings, buttons:buttons,
                           divider:c.separator.map(local), selected:selected, pressed:c.pressedControl != nil)
            }
            ForEach(settings.indices.dropFirst(), id: \.self) { i in
                let pair = (i-1)...i
                let down = c.dockVisible && pair.contains(c.pressedIndex ?? -1)
                let over = c.dockVisible && (pair.contains(c.hoveredIndex ?? -1) || down)
                let amount: CGFloat = over ? (c.isPreview ? 0.64 : 1) : 0
                let a = settings[i-1].face.maxX
                let b = settings[i].face.minX
                GoldJoint(left:settings[i-1], right:settings[i], seed:i*17, phase:amount, press:down ? 1 : 0)
                    .equatable()
                    .region(a,b,side:side,extent:length,width:breadth)
                    .animation(moving ? .easeInOut(duration:0.19) : nil, value:down)
                    .animation(moving ? .linear(duration:over ? 0.9 : 1.1) : nil, value:amount)
            }
            ForEach(settings.indices, id: \.self) { i in
                let over = c.dockVisible && (c.hoveredIndex == i || c.pressedIndex == i)
                let down = c.dockVisible && c.pressedIndex == i
                let progress: CGFloat = over ? (c.isPreview ? 0.64 : 1) : 0
                let r = settings[i].face
                Wirework(plate:settings[i], index:i, phase:progress, press:down ? 1 : 0)
                    .equatable()
                    .region(r.minX,r.maxX,side:side,extent:length,width:breadth)
                    .animation(moving ? .easeInOut(duration:0.19) : nil, value:down)
                    .animation(moving ? .linear(duration:over ? 0.9 : 1.1) : nil, value:progress)
            }
        }
        .transaction { if !moving { $0.disablesAnimations = true; $0.animation = nil } }
    }
}

// Keep the animated surfaces small even on very long Docks. Both the
// rim and each soldered joint have room past their ends for the wire tips.
private extension View {
    func region(_ a:CGFloat, _ b:CGFloat, side:Bool, extent:CGFloat, width:CGFloat) -> some View {
        let start = max(0,a-14)
        let span = max(1,min(extent,b+14)-start)
        return frame(width:side ? width : span,height:side ? span : width)
            .offset(x:side ? 0 : start,y:side ? start : 0)
    }
}

struct Wirework: View, Animatable, Equatable {
    let plate: Setting
    let index: Int
    var phase: CGFloat
    var press: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(phase,press) }
        set { phase = newValue.first; press = newValue.second }
    }

    var body: some View {
        Canvas { g, _ in
            if plate.side { g.concatenate(CGAffineTransform(a:0,b:1,c:1,d:0,tx:0,ty:0)) }
            g.translateBy(x:-max(0,plate.face.minX-14),y:0)
            drawFrame(&g, plate:plate, index:index, phase:phase, press:press)
        }
    }
}
