import DockMagicKit
import SwiftUI

struct FlutedTartSkin: DockSkin {
    let id = "fluted-tart"
    let name = "Fluted Tart"
    var shell: SkinShell { SkinShell(material:false, cornerRadius:8, shadow:true) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear,
                   text:Color(red:0.21,green:0.086,blue:0.036),
                   secondaryText:Color(red:0.30,green:0.15,blue:0.07),
                   separator:Color(red:0.36,green:0.22,blue:0.14).opacity(0.66))
    }
    func background(_ c: SkinContext) -> some View {
        Tablecloth(c:c)
    }
}

struct Setting {
    let slot: CGRect
    let plate: CGRect
    let tart: Tart
    static func shallow(_ slot: CGRect) -> Bool {
        slot.height <= 54 || slot.height <= slot.width * 0.86
    }

    init(slot: CGRect, bar: CGSize, side: Bool, index: Int, slots: [CGRect] = []) {
        self.slot = slot
        // Side ring slots scale with the Dock. At 71 × 53 they are still
        // shallow even though they exceed the compact Dock's point size.
        let short = side && Self.shallow(slot)
        if side {
            // Keep extra room below for the 2 pt lift.
            var top = short ? -0.5 : 1.5
            var bottom = short ? -2.0 : 0.4
            // Two shallow tiles can share a gap. Reserve the lift and
            // 0.75 pt of linen, giving the upper tart first use of the rest.
            if short, slots.indices.contains(index-1), Self.shallow(slots[index-1]) {
                let gap = slot.minY - slots[index-1].maxY
                top = max(top, min(0, 4.75-gap))
            }
            if short, slots.indices.contains(index+1), Self.shallow(slots[index+1]) {
                let gap = slots[index+1].minY - slot.maxY
                bottom = max(bottom, 2.75-gap)
            }
            plate = CGRect(x:2.05,y:slot.minY+top,width:max(1,bar.width-4.1),height:max(1,slot.height-top-bottom))
        } else {
            plate = CGRect(x:slot.minX-2.1,y:2.75,width:slot.width+4.2,height:max(1,bar.height-(slot.width < 70 ? 3.95 : 4.75)))
        }
        tart = Tart(size:plate.size,side:side,seed:index%11,isShort:short)
    }
    // Keep the reflection in the exposed curd above and below the widget.
    var clearance: Double {
        if tart.compact { return min(tart.side ? 4.4 : 6, slot.height * 0.092) }
        return tart.side ? min(18,slot.height*0.235) : min(16,slot.height*0.25)
    }
}

private struct Tablecloth: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack(alignment:.topLeading) {
            Cloth(size:c.size,slots:c.tiles,side:c.edge != .bottom,controls:[c.addButton,c.settingsButton,c.pinButton].compactMap { $0 })
            ForEach(c.tiles.indices,id:\.self) { i in
                let layout = Setting(slot:c.tiles[i],bar:c.size,side:c.edge != .bottom,index:i,slots:c.tiles)
                let rect = layout.plate
                Pastry(layout:layout, hovered:c.hoveredIndex == i,
                       pressed:c.pressedIndex == i, preview:c.isPreview,
                       live:c.dockVisible && !reduced && !c.isPreview)
                    .frame(width:rect.width,height:rect.height)
                    .position(x:rect.midX,y:rect.midY)
            }
        }
        .id(c.dockVisible && !reduced)
        .frame(width:c.size.width,height:c.size.height)
        .allowsHitTesting(false)
    }
}

private struct Pastry: View {
    let layout: Setting
    let hovered, pressed, preview, live: Bool
    var body: some View {
        let baked = Bakery.shared.pastry(layout.tart)
        let up = hovered && !pressed
        let lift = up && (preview || live) ? 2.0 : 0.0
        let response: Animation? = live ? .easeInOut(duration:pressed ? 0.1 : 0.3) : nil
        ZStack {
            baked.gold.resizable()
            baked.toast.resizable().opacity(pressed ? 1 : hovered ? 0.86 : 0)
        }
        .compositingGroup()
        .shadow(color:Color(red:0.22,green:0.09,blue:0.014).opacity(pressed ? 0.55 : 0.76),
                radius:up ? 1.65 : 0.64, x:0, y:up ? 2.9 : 0.78)
        .offset(y:-lift)
        .animation(response,value:pressed)
        .animation(response,value:hovered)
        .overlay {
            if hovered && (preview || live) {
                Glaze(layout:layout,preview:preview,pressed:pressed)
                    .transition(.identity)
            }
        }
    }
}

struct Reflection {
    let size: CGSize
    let band: Double
    let slope: Double
    let overhang: Double

    init(_ size: CGSize) {
        self.size = size
        band = min(90, size.width * 0.60)
        slope = min(0.5, size.width * 0.32 / max(1, size.height))
        overhang = (band + slope * size.height) * 0.5 + 1
    }

    func position(_ fraction: Double) -> Double {
        (size.width + 2*overhang)*fraction - overhang
    }

    // A single gradient across the whole surface. Project the half-width
    // onto its normal so the horizontal footprint stays constant with tilt.
    var halfAxis: CGPoint {
        let dx = 0.5 * band / (1 + slope*slope)
        return CGPoint(x:dx, y:slope*dx)
    }
}

struct CurdMargins {
    let pool: CGRect
    let top, bottom: Double

    init(_ layout: Setting, fraction: Double) {
        let tart = layout.tart
        let rect = layout.plate
        let lift = 2*smooth(fraction*1.2/0.3)
        top = layout.slot.minY - rect.minY + layout.clearance
        bottom = layout.slot.maxY - rect.minY - layout.clearance
        pool = CGRect(origin:.zero,size:rect.size)
            .insetBy(dx:max(6,tart.wall+1),dy:tart.cap+(tart.isShort ? 0.45 : 0.85))
            .offsetBy(dx:0,dy:-lift)
    }
}

private struct Glaze: View {
    let layout: Setting
    let preview, pressed: Bool
    @State private var fraction = 0.0
    @State private var interrupted = false
    var body: some View {
        ZStack {
            if !interrupted && !pressed {
                Beam(layout:layout, fraction:preview ? 0.5 : fraction)
            }
        }
        .onAppear {
            interrupted = pressed
            if !preview && !pressed {
                withAnimation(.linear(duration:1.2)) { fraction = 1 }
            }
        }
        .onChange(of:pressed) { _, down in
            if down { interrupted = true }
        }
    }
}

private struct Beam: View, Animatable {
    let layout: Setting
    var fraction: Double
    var animatableData: Double {
        get { fraction }
        set { fraction = newValue }
    }
    var body: some View {
        Canvas { g,size in
            let ray = Reflection(size)
            let margins = CurdMargins(layout, fraction:fraction)
            let pool = margins.pool
            guard pool.width > 0, pool.height > 0 else { return }
            g.clip(to:Path(roundedRect:pool,cornerRadius:7))
            // Feather toward the fixed content boundary while the shell lifts.
            g.clipToLayer { mask in
                let fade = Gradient(colors:[.clear,.white])
                let surface = Path(pool)
                for upper in [true,false] {
                    let limit = upper ? margins.top : margins.bottom
                    let depth = upper ? limit-pool.minY : pool.maxY-limit
                    guard depth > 0 else { continue }
                    let inset = min(2.25,depth*0.4) * (upper ? -1.0 : 1.0)
                    mask.fill(surface,with:.linearGradient(fade,
                        startPoint:CGPoint(x:0,y:limit), endPoint:CGPoint(x:0,y:limit+inset)))
                }
            }
            let x = ray.position(fraction)
            let a = ray.halfAxis
            let gloss = Gradient(stops:[
                .init(color:.white.opacity(0),location:0),
                .init(color:.white.opacity(0.17),location:0.12),
                .init(color:.white.opacity(0.50),location:0.31),
                .init(color:.white.opacity(0.68),location:0.41),
                .init(color:.white.opacity(0.97),location:0.445),
                .init(color:.white.opacity(0.94),location:0.555),
                .init(color:.white.opacity(0.62),location:0.59),
                .init(color:.white.opacity(0.36),location:0.75),
                .init(color:.white.opacity(0),location:1)
            ])
            g.fill(Path(pool),with:.linearGradient(gloss,
                startPoint:CGPoint(x:x-a.x,y:size.height*0.5-a.y),
                endPoint:CGPoint(x:x+a.x,y:size.height*0.5+a.y)))
        }
    }
}
