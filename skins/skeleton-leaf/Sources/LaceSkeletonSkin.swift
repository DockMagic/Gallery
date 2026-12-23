import DockMagicKit
import SwiftUI

struct LaceSkeletonSkin: DockSkin {
    let id = "lace-skeleton"
    let name = "Lace Skeleton"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 12) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Pigment.ink, secondaryText: Color(red:0.35, green:0.181, blue:0.08),
                   separator: Pigment.umber.opacity(0.72))
    }

    func background(_ c: SkinContext) -> some View { LaceBar(c: c) }
}

struct LaceBar: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    @StateObject private var cache = LaceCache()
    var vertical: Bool { c.edge != .bottom }

    func space(for rect: CGRect) -> LeafSpace {
        let start = vertical ? rect.minY : rect.minX
        let stop = vertical ? rect.maxY : rect.maxX
        let length = vertical ? c.size.height : c.size.width
        let width = vertical ? c.size.width : c.size.height
        let side = vertical ? rect.minX : rect.minY
        let far = vertical ? rect.maxX : rect.maxY
        var room = min(start-2, length-stop-2)
        for r in c.occupied + [c.separator].compactMap({ $0 }) {
            let low = vertical ? r.minY : r.minX
            let high = vertical ? r.maxY : r.maxX
            let gap = max(start-high,low-stop)
            guard gap >= 0 else { continue }
            room = min(room, gap * 0.5)
        }
        return LeafSpace(rect: rect, vertical: vertical,
                         extensionAtTip: max(0, min(room-1.28, 7.5)),
                         extensionAtSide: max(0, min(side, width-far)-1.98))
    }

    var body: some View {
        let (tissue,leaves) = cache.geometry(c.size,vertical:vertical,spaces:c.tiles.map(space(for:)))
        ZStack {
            Canvas { g, size in
                Membrane(tissue:tissue,vertical:vertical,size:size).draw(&g)
                for leaf in leaves { leaf.paint(&g) }
            }
            if c.isPreview || c.dockVisible {
                GoldLayer(c: c, leaves: leaves, pressed: false, reduce: reduce)
                GoldLayer(c: c, leaves: leaves, pressed: true, reduce: reduce)
            }
            Canvas { g,_ in
                var blades = Path()
                for leaf in leaves { blades.addPath(leaf.outside) }
                var web = g
                web.clip(to:blades)
                web.stroke(tissue.net,with:.color(Pigment.umber.opacity(0.90)),lineWidth:vertical ? 0.58 : 0.53)
                for leaf in leaves { leaf.veins(&g) }
                if let r = c.addButton { seat(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { seat(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
                if let r = c.pinButton { seat(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
            }
        }
    }

    func seat(_ g: inout GraphicsContext, _ r: CGRect, _ hover: Bool, _ down: Bool) {
        let radius = min(r.width, r.height) * 0.48
        let box = CGRect(x:r.midX-radius, y:r.midY-radius, width:radius*2, height:radius*2)
        // A short sprig follows one side of the seat. It branches out
        // from the rim into the same tissue that surrounds the leaves.
        let oval = Path(ellipseIn:box)
        let pin = c.pinButton == r
        let direction: CGFloat = vertical && !pin && r.midX > c.size.width / 2 ? 1 : -1
        let tilt: CGFloat = c.settingsButton == r ? -1 : 1
        let room = (direction < 0 ? r.midX : c.size.width-r.midX) - radius - 4
        let reach = max(0,min(room, pin ? 12 : radius*1.05))
        func root(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x:r.midX+direction*x,y:r.midY+tilt*y)
        }
        var stalk = Path()
        let start = root(radius*0.82,radius*0.54)
        let elbow = root(radius+reach*0.27,radius*0.07)
        let fork = root(radius+reach*0.62,-radius*0.13)
        stalk.move(to:start)
        stalk.addQuadCurve(to:elbow,control:root(radius+reach*0.11,radius*0.17))
        stalk.addQuadCurve(to:fork,control:root(radius+reach*0.45,-radius*0.04))
        stalk.addQuadCurve(to:root(radius+reach,-radius*0.62),control:root(radius+reach*0.88,-radius*0.31))
        var spray = Path()
        spray.move(to:elbow)
        spray.addQuadCurve(to:root(radius+reach*0.47,-radius*0.78),
                           control:root(radius+reach*0.32,-radius*0.35))
        spray.move(to:fork)
        spray.addQuadCurve(to:root(radius+reach*0.97,radius*0.18),
                           control:root(radius+reach*0.87,-radius*0.13))
        if reach > 3 {
            g.line(stalk,Pigment.light,1.55,dy:-0.55)
            g.line(stalk,Pigment.umber,1.05)
            g.line(spray,Pigment.bark,0.74)
        }
        g.line(oval,Pigment.umber.opacity(0.24),1.86,dy:0.82)
        g.wash(oval,[Pigment.straw,Pigment.ivory,Pigment.light])
        let rim = down ? Pigment.umber : (hover ? Color(red:0.94,green:0.62,blue:0.03) : Pigment.bark)
        g.line(oval,rim,hover || down ? 1.68 : 0.88)
    }
}

final class LaceCache: ObservableObject {
    private var previous: [LeafSpace] = []
    private var entry: (CGSize,Bool,Tissue,[Leaf])?

    func geometry(_ size: CGSize, vertical: Bool, spaces: [LeafSpace]) -> (Tissue,[Leaf]) {
        let tissue: Tissue
        if let entry, entry.0 == size, entry.1 == vertical {
            if spaces == previous { return (entry.2,entry.3) }
            tissue = entry.2
        } else {
            tissue = Tissue(size:size,vertical:vertical)
        }
        let leaves = spaces.enumerated().map { Leaf($0.element,seed:$0.offset,tissue:tissue) }
        previous = spaces
        entry = (size,vertical,tissue,leaves)
        return (tissue,leaves)
    }
}

struct GoldLayer: View {
    let c: SkinContext
    let leaves: [Leaf]
    let pressed: Bool
    let reduce: Bool
    @State private var began = Date.timeIntervalSinceReferenceDate
    @State private var active: Int?
    @State private var generation = 0

    var body: some View {
        let wave = Seep(pressed: pressed)
        let target = pressed ? c.pressedIndex : c.hoveredIndex
        if c.isPreview || reduce {
            if let i = target, leaves.indices.contains(i) {
                Canvas { g,_ in
                    wave.draw(leaves[i], at: wave.travel * (pressed ? 1 : 0.68), into: &g)
                }
            }
        } else {
            ZStack {
                Color.clear
                if let i = active, leaves.indices.contains(i) {
                    DMAnimation(c, fps: 30) { _ in
                        let seconds = Date.timeIntervalSinceReferenceDate - began
                        Canvas { g,_ in
                            wave.draw(leaves[i], at: seconds, into: &g)
                        }
                    }
                    .id(generation)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    .task(id: generation) {
                        try? await Task.sleep(for: .seconds(wave.duration))
                        if !Task.isCancelled { active = nil }
                    }
                }
            }
            .onChange(of: target, initial: true) { _, index in
                // Keep the press travelling even when the mouse is released.
                if let index {
                    began = Date.timeIntervalSinceReferenceDate
                    generation += 1
                    active = index
                } else if !pressed {
                    withAnimation(.easeOut(duration: 0.18)) { active = nil }
                }
            }
        }
    }
}
