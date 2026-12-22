import DockMagicKit
import SwiftUI

struct RangoliLampsSkin: DockSkin {
    let id = "rangoli-lamps"
    let name = "Rangoli Lamps"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 9) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear,
                   selected: Spice.gold.opacity(0.12), text: Spice.cream,
                   secondaryText: Spice.parchment, separator: Spice.parchment.opacity(0.72))
    }
    func background(_ c: SkinContext) -> some View { Festival(c: c) }
}

enum Spice {
    static func rgb(_ v: Int) -> Color {
        Color(red: Double(v >> 16)/255, green: Double(v >> 8 & 255)/255, blue: Double(v & 255)/255)
    }
    static let cream = rgb(0xFFF4D7), parchment = rgb(0xFFE4C1)
    static let pink = rgb(0xFF2888), rose = rgb(0xFF70AD)
    static let aqua = rgb(0x24E1CD)
    static let gold = rgb(0xFFB224), orange = rgb(0xFF641C)
    static let white = rgb(0xFFF9ED)
}

struct Diya {
    let base: CGPoint
    let width: CGFloat
    let bowl: CGFloat
    let height: CGFloat
    var wick: CGPoint { CGPoint(x: base.x, y: base.y - bowl + 0.7) }
    var flameWidth: CGFloat { min(width * 0.43, height * 0.58) }
    var bodyFrame: CGRect { CGRect(x: base.x-width/2,y: base.y-bowl,width: width,height: bowl) }
    var flameFrame: CGRect {
        CGRect(x: wick.x-flameWidth/2, y: wick.y-height, width: flameWidth, height: height)
    }
    func flicker(_ time: Double) -> (lift: CGFloat, lean: CGFloat) {
        let phase = Double(base.x * 0.13 + base.y * 0.17)
        let wave = sin(time * 3.7 + phase) + 0.45 * sin(time * 7.4 - phase)
        return (0.93 + 0.045 * wave, 0.13 * sin(time * 2.8 + phase) + 0.05 * wave)
    }
}

struct Blossom {
    let center: CGPoint
    let diameter: CGFloat
    let cool: Bool
    let wings: CGFloat
    var frame: CGRect { CGRect(x:center.x-diameter/2,y:center.y-diameter/2,width:diameter,height:diameter) }
}

// Lay out complete objects in the open strips. A lamp's wide bowl can sit
// under two tiles while its narrower flame rises in the space between them.
struct FloorPlan {
    let size: CGSize
    let bottom: Bool
    let tiles: [CGRect]
    let controls: [CGRect]
    let divider: CGRect?
    var lamps: [Diya] = []
    var flowers: [Blossom] = []
    var blocked: [CGRect] { tiles + controls + [divider].compactMap { $0 } }

    init(_ c: SkinContext) {
        self.init(size:c.size, bottom:c.edge == .bottom, tiles:c.tiles,
                  controls:[c.addButton,c.settingsButton,c.pinButton].compactMap { $0 }, divider:c.separator)
    }

    init(size: CGSize, bottom: Bool, tiles: [CGRect], controls: [CGRect], divider: CGRect?) {
        self.size = size
        self.bottom = bottom
        self.tiles = tiles
        self.controls = controls
        self.divider = divider
        let w = size.width, h = size.height
        guard w > 0, h > 0 else { return }
        let frames = blocked
        let inner = CGRect(origin:.zero,size:size).insetBy(dx:0.3,dy:0.3)
        func free(_ r: CGRect) -> Bool {
            inner.contains(r) && !frames.contains(where: { $0.intersects(r) })
        }
        func flower(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat, _ cool: Bool, wings: CGFloat = 0) {
            let f = Blossom(center:CGPoint(x:x,y:y),diameter:d,cool:cool,wings:wings)
            if d >= 8 && free(f.frame) { flowers.append(f) }
        }
        func lamp(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ bowl: CGFloat, _ height: CGFloat) {
            let l = Diya(base:CGPoint(x:x,y:y),width:width,bowl:bowl,height:height)
            if width >= 10 && bowl >= 3.3 && height >= 7 && free(l.bodyFrame) && free(l.flameFrame) {
                lamps.append(l)
            }
        }

        if bottom {
            // Project all occupied frames onto the long axis, merging stacked buttons.
            var x: CGFloat = 0
            for frame in frames.sorted(by: { $0.minX < $1.minX }) + [CGRect(x:w,y:0,width:0,height:h)] {
                let span = frame.minX - x
                defer { x = max(x,frame.maxX) }
                guard span >= 8.8 else { continue }
                let mid = x + span/2
                if span >= 15 {
                    let count = max(1,Int(span/32))
                    for k in 0..<count {
                        let cx = x + (CGFloat(k)+0.5)*span/CGFloat(count)
                        let d = min(span/CGFloat(count)-2, h*0.36, 30)
                        flower(cx,h*0.29,d, k%2 == 1)
                        lamp(cx,h*0.89,d,0.36*d,min(h*0.29,0.86*d))
                    }
                } else {
                    let d = span - 0.9

                    let foot = min(5.5, (h-(tiles.map(\.maxY).max() ?? h*0.9))-0.6)
                    let bw = x == 0 || frame.minX == w ? d : min(19,span*1.95)
                    let base = h-(x == 0 || frame.minX == w ? 4.5 : 0.45)
                    let height = min(span*1.42,h*0.31)
                    lamp(mid,base,bw,foot,height)
                    let room = base - foot - height
                    let cy = room * 0.54
                    let wings = min(14,room-cy-d*0.58-1)
                    flower(mid,cy,d,flowers.count%2 == 1,wings:wings)
                }
            }
        } else {
            // Pin and tools leave two pockets each. Keep both pairs upright.
            let top = tiles.map(\.minY).min() ?? h/2
            let end = tiles.map(\.maxY).max() ?? h/2
            let head = controls.filter { $0.midY < top }
            let tail = controls.filter { $0.midY > end }
            let topH = min(top-4, w*0.45)
            for right in [false,true] {
                let a = right ? (head.map(\.maxX).max() ?? w/2) : 0
                let b = right ? w : (head.map(\.minX).min() ?? w/2)
                let width = min(b-a-3,topH*1.06)
                lamp((a+b)/2,topH-1,width,0.35*width, min(topH-2-0.35*width,width*0.68))
                let left = right ? (tail.map(\.maxX).max() ?? w/2) : 0
                let stop = right ? w : (tail.map(\.minX).min() ?? w/2)
                let cx = (left+stop)/2
                let y = max(end,divider?.maxY ?? 0)
                let room = h-y
                let d = min(stop-left-1.2,room*0.43,24)
                flower(cx,y+room*0.24,d,right)
                lamp(cx,h-5,d,0.36*d,min(0.8*d,room*0.37))
                // On narrow bars the clear strip is above the controls.
                if d < 8, let buttonY = tail.map(\.minY).min() {
                    let space = buttonY - y
                    flower(w*(right ? 0.72 : 0.28),y+space/2,min(space-0.6,14),right)
                }
            }
        }
    }

    func beside(_ f: Blossom, _ tile: CGRect?) -> Bool {
        guard let tile, bottom, f.wings > 0 else { return false }
        let x = f.center.x
        return min(abs(tile.minX-x),abs(tile.maxX-x)) <= f.diameter*0.5 + 1
    }

    func nearest(to target: CGRect?) -> Int? {
        guard let target else { return nil }
        func distance(_ l: Diya) -> CGFloat {
            hypot(l.wick.x-target.midX,l.wick.y-target.midY)
        }
        return lamps.indices.min { distance(lamps[$0]) < distance(lamps[$1]) }
    }
}

struct Festival: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) private var reduced


    private var control: CGRect? {
        switch c.pressedControl ?? c.hoveredControl {
        case .add: c.addButton
        case .settings: c.settingsButton
        case .pin: c.pinButton
        default: nil
        }
    }
    var body: some View {
        let plan = FloorPlan(c)
        let focus = (c.pressedIndex ?? c.hoveredIndex).flatMap { i in
            c.tiles.indices.contains(i) ? c.tiles[i] : nil
        }
        let nearest = plan.nearest(to:focus ?? control)
        ZStack(alignment:.topLeading) {
            Canvas { g,_ in
                g.stone(plan)
                if let nearest {
                    let lamp = plan.lamps[nearest]
                    g.pool(lamp.wick,lamp.width*1.75,Spice.gold.opacity(0.74))
                }
                for r in plan.tiles {
                    g.plate(r,active:r == focus,pressed:c.pressedIndex != nil)
                    g.border(r,plan:plan,progress:nil,focus:focus)
                }
                for r in plan.controls { g.plate(r,active:r == control,pressed:c.pressedControl != nil) }
                for f in plan.flowers {
                    g.bloom(f)
                    if !plan.beside(f,focus) { g.leaves(f,progress:nil) }
                }
                for lamp in plan.lamps {
                    g.bowl(lamp)
                }
            }
            if let focus {
                Opening(plan:plan, focus:focus, still:c.isPreview || reduced || !c.dockVisible)
                    .id(c.hoveredIndex)
            }
            DMAnimation(c, fps: 9) { t in
                Canvas { g,_ in
                    for (i,lamp) in plan.lamps.enumerated() {
                        g.flame(lamp,time:t,bright:i == nearest)
                    }
                }
            }
        }
    }
}

// A fresh local clock for each tile keeps quick pointer changes from
// queuing animations or inheriting the previous flower's progress.
struct Opening: View {
    let plan: FloorPlan
    let focus: CGRect
    let still: Bool
    @State private var progress: CGFloat = 0

    var body: some View {
        Wreath(plan:plan, focus:focus, animatableData:still ? 1 : progress)
            .onAppear {
                if still { progress = 1 } else {
                    withAnimation(.linear(duration:Garland.duration)) { progress = 1 }
                }
            }
    }
}

struct Wreath: View, Animatable {
    let plan: FloorPlan
    let focus: CGRect
    var animatableData: CGFloat
    var body: some View {
        Canvas { g,_ in
            g.border(focus,plan:plan,progress:animatableData,focus:focus)
            for f in plan.flowers where plan.beside(f,focus) {
                g.leaves(f,progress:animatableData)
            }
        }
    }
}
