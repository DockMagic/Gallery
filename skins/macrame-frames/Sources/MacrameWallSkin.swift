import DockMagicKit
import SwiftUI

struct MacrameWallSkin: DockSkin {
    let id = "macrame-wall"
    let name = "Macrame Wall"

    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: dye(0x341C11), secondaryText: dye(0x5D3825), separator: dye(0x562612))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }

    func background(_ c: SkinContext) -> some View {
        let rail = Rail(c)
        return Canvas { g, _ in
            rail.orient(&g)
            Weave.wall(&g, rail)
            let h = c.hoveredControl, p = c.pressedControl
            if let pin = c.pinButton { Weave.loop(&g, rail.local(pin), h == .pin, p == .pin) }
            if let add = c.addButton { Weave.loop(&g, rail.local(add), h == .add, p == .add) }
            if let gear = c.settingsButton { Weave.loop(&g, rail.local(gear), h == .settings, p == .settings) }
        }
        .overlay(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ForEach(c.tiles.indices, id: \.self) { i in
                    let tile = rail.local(c.tiles[i])
                    let frame = FramePlan(rail, tile, i)
                    let span = tile.width + 2 * frame.margin
                    let origin = tile.minX - frame.margin
                    Hanging(plan: frame, hovered: c.hoveredIndex == i, pressed: c.pressedIndex == i,
                            visible: c.dockVisible, preview: c.isPreview)
                        .frame(width: rail.side ? rail.depth : span, height: rail.side ? span : rail.depth)
                        .offset(x: rail.side ? 0 : origin, y: rail.side ? origin : 0)
                }
            }
        }
    }
}

// Work along the rod in x, with y running out to the free edge.
struct Rail {
    let side, right: Bool
    let depth, length: CGFloat
    var scale: CGFloat { min(1.65, depth / 48) }
}

extension Rail {
    init(_ c: SkinContext) {
        side = c.edge != .bottom
        right = c.edge == .right
        depth = side ? c.size.width : c.size.height
        length = side ? c.size.height : c.size.width
    }
    func local(_ r: CGRect) -> CGRect {
        if !side { return r }
        return CGRect(x: r.minY, y: right ? depth - r.maxX : r.minX, width: r.height, height: r.width)
    }
    func orient(_ g: inout GraphicsContext) {
        if side {
            if right { g.translateBy(x: depth, y: 0) }
            g.concatenate(CGAffineTransform(a: 0, b: 1, c: right ? -1 : 1, d: 0, tx: 0, ty: 0))
        }
    }
}

struct FramePlan {
    let rail: Rail
    let tile: CGRect
    let index: Int
    let margin: CGFloat
    var s: CGFloat { rail.scale }
    var width: CGFloat { tile.width }
    var top: CGFloat { (rail.side ? 5.85 : 5.88)*s }
    var foot: CGFloat { rail.depth - (rail.side ? 5.85 : 5.96)*s }
    var end: CGFloat { rail.side ? min(max(0, (width-40)*0.155), 4.35*s) : -0.95 }
    var count: Int { max(2, Int((width/((rail.side ? 26 : 24)*s)).rounded())) }
    init(_ rail: Rail, _ tile: CGRect, _ index: Int) {
        self.rail = rail
        self.tile = tile
        self.index = index
        margin = 8*rail.scale
    }
    func center(_ i: Int, lower: Bool, pull: CGFloat) -> CGPoint {
        let corner = i == 0 || i == count-1
        let hand: CGFloat = i == 0 ? 1 : -1
        let travel: CGFloat = corner ? hand * (rail.side ? -2.45 : 2.9) : (i.isMultiple(of: 2) ? 3.5 : -3.5)
        let dx = min(s, width/32) * travel * pull
        let dy = s * (0.25*pull + 0.16*variation(11*i+index))
        return CGPoint(x:place(i,lower)+dx, y:lower ? foot+dy : top-dy)
    }
    func place(_ i: Int, _ lower: Bool) -> CGFloat {
        let inset = min(width*0.21, max(7.2*s,end + 6.1*s))
        let base = inset + (width-2*inset)*CGFloat(i)/CGFloat(count-1)
        if i == 0 || i == count-1 { return base }
        return base + s*1.95*variation(index*23 + i + (lower ? 53 : 0))
    }
}

func variation(_ seed: Int) -> CGFloat { sin(CGFloat(seed)*78.233+0.34) }

struct Tension {
    static let cinchTime: CGFloat = 1.42
    static let tasselStart: CGFloat = 0.91
    static let duration = tasselStart + 2.9
    static let preview = pulling(tasselStart + 0.20)

    var progress: CGFloat = 0
    var swing: CGFloat = 0
    static func ease(_ t: CGFloat) -> CGFloat {
        let x = min(1, max(0,t))
        return x*x*(3-2*x)
    }
    func tight(_ position: CGFloat) -> CGFloat {
        Self.ease((progress - 0.72*position)/0.28)
    }
    func pull(at i: Int, count: Int, lower: Bool) -> CGFloat {
        let step = lower ? 2*count-i : i
        return tight(CGFloat(step)/CGFloat(2*count+1))
    }
    func angle(_ pull: CGFloat, pressed: Bool) -> CGFloat {
        pressed ? 0.59 : 0.28 - swing*0.93 - 0.25*pull
    }
    static func pulling(_ seconds: CGFloat) -> Self {
        let t = max(0, seconds - tasselStart)
        return Self(progress: min(1,seconds/cinchTime),
                    swing: sin(7.2*t)*exp(-1.42*t)*(1-ease((t-2.4)/0.5)))
    }
}

struct Hanging: View {
    let plan: FramePlan
    let hovered, pressed, visible, preview: Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var motion = Tension()
    private var animate: Bool { visible && !preview && !reduced }

    var body: some View {
        let still = hovered ? Tension(progress: 1) : Tension()
        let sample = preview && hovered ? Tension.preview : still
        let pose = animate ? motion : sample
        Canvas { g, _ in
            plan.rail.orient(&g)
            g.translateBy(x: plan.margin, y: 0)
            Weave.frame(&g, plan, pose, pressed)
        }
        .task(id: [animate, hovered]) {
            guard animate else { motion = still; return }
            let clock = ContinuousClock()
            let start = clock.now
            let initial = motion
            if initial.progress == still.progress && initial.swing == 0 { return }
            // A finite run per pointer transition. SwiftUI cancels this task on exit or hide.
            while !Task.isCancelled {
                let delta = start.duration(to: clock.now).components
                let t = CGFloat(delta.seconds) + CGFloat(delta.attoseconds)*1e-18
                if hovered {
                    var next = Tension.pulling(t + initial.progress*Tension.cinchTime)
                    let resume = Tension.ease(t/0.17)
                    next.swing = initial.swing*(1-resume) + next.swing*resume
                    motion = next
                    if t + initial.progress*Tension.cinchTime >= Tension.duration { break }
                } else {
                    let release = 1 - Tension.ease(t/0.72)
                    motion = Tension(progress: initial.progress*release, swing: initial.swing*release)
                    if t >= 0.72 { break }
                }
                do { try await Task.sleep(for: .milliseconds(66)) } catch { return }
            }
        }
    }
}
