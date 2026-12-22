import DockMagicKit
import SwiftUI

struct ParchmentQuestSkin: DockSkin {
    let id = "parchment-quest"
    let name = "Parchment Quest"
    var shell: SkinShell { SkinShell(cornerRadius: 7) }
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: ink(0xc58323, 0.2),
                   text: ink(0x352012), secondaryText: ink(0x492a13), separator: ink(0x89582e))
    }

    func background(_ c: SkinContext) -> some View {
        QuestMap(c: c, layout: Board(c))
    }
}

func ink(_ rgb: Int, _ opacity: Double = 1) -> Color {
    Color(.sRGB, red: Double(rgb >> 16) / 255, green: Double((rgb >> 8) & 255) / 255,
          blue: Double(rgb & 255) / 255, opacity: opacity)
}

struct Board {
    let side: Bool
    let right: Bool
    let size: CGSize
    let length, depth: CGFloat
    let tiles, buttons: [CGRect]
    let separator: CGRect?
    let active: Int?

    init(_ c: SkinContext) {
        self.init(size: c.size, side: c.edge != .bottom, right: c.edge == .right,
                  tiles: c.tiles, buttons: [c.addButton,c.settingsButton,c.pinButton].compactMap { $0 },
                  separator: c.separator, hover: c.pressedIndex ?? c.hoveredIndex)
    }

    init(size: CGSize, side: Bool, right: Bool, tiles: [CGRect], buttons: [CGRect],
         separator: CGRect?, hover: Int?) {
        self.size = size
        self.side = side
        self.right = right
        self.tiles = tiles
        self.buttons = buttons
        self.separator = separator
        self.active = hover.flatMap { tiles.indices.contains($0) ? $0 : nil }
        length = side ? size.height : size.width
        depth = side ? size.width : size.height
    }

    // Route coordinates follow the reading direction. Draw all the pieces in screen coordinates.
    func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
    func point(_ u: CGFloat, _ inset: CGFloat) -> CGPoint {
        side ? CGPoint(x: right ? depth - inset : inset, y: u) : CGPoint(x: u, y: depth - inset)
    }
    var obstacles: [CGRect] { buttons + [separator].compactMap { $0 } }
    var limits: ClosedRange<CGFloat> {
        let middle = tiles.first.map { start($0) } ?? 0
        let lo = obstacles.map(end).filter { $0 <= middle }.max() ?? 0
        let hi = obstacles.map(start).filter { $0 > middle }.min() ?? length
        // The two corners beside the pin hold the die and a landmark.
        let firstStop = side && lo > 0 ? middle : lo
        return firstStop...max(firstStop,hi)
    }
    var pawnSize: CGFloat { min(19, max(12,depth * 0.33), (limits.upperBound - limits.lowerBound - 2) * 0.8) }
    func safePosition(_ u: CGFloat) -> CGFloat {
        let pad = max(0,pawnSize * (side ? 0.60 : 0.46) + 1.25)
        return max(limits.lowerBound + pad, min(limits.upperBound - pad, u))
    }
    var destination: CGFloat {
        guard let i = active else { return safePosition((tiles.first.map(start) ?? length*0.2) - 1) }
        let edge = end(tiles[i])
        let gap = (i+1 < tiles.count ? start(tiles[i+1]) : limits.upperBound) - edge
        return safePosition(edge + max(0,min(gap/2,5)))
    }
    func seat(_ u: CGFloat, lift: CGFloat, height: CGFloat) -> CGPoint {
        let margin = side ? max(height*0.46 + 0.85,trail(u)+height*0.36) : trail(u)
        return point(u,margin+lift)
    }
    func trail(_ u: CGFloat) -> CGFloat {
        let wave = sin(u / 15) * 0.48 + sin(u / 8) * 0.26
        return 2.55 + wave * 0.86
    }

    // Fit a die between the divider and controls, or alongside the pin on vertical bars.
    var die: CGRect? {
        let all = obstacles + tiles
        let upper = tiles.map(start).min() ?? length
        let lower = tiles.map(end).max() ?? 0
        var best = CGRect.zero
        var score = CGFloat.zero
        for zone in [CGFloat(0)...max(0,upper), lower...max(lower,length)] {
            if zone.upperBound - zone.lowerBound < 10 { continue }
            let maxD = min(depth * 0.56, 32)
            var us = [zone.lowerBound, zone.upperBound]
            var vs: [CGFloat] = [0,depth]
            for r in obstacles {
                us += [start(r),end(r)]
                vs += side ? [r.minX,r.maxX] : [r.minY,r.maxY]
            }
            for a in us where zone.contains(a) {
                for b in us where b - a >= 10 && zone.contains(b) {
                    for p in vs {
                        for q in vs where q - p >= 10 {
                            let d = min(maxD, b-a-0.2, q-p-0.2)
                            let u = (a+b)/2, v = (p+q)/2
                            let r = CGRect(x:(side ? v : u)-d/2, y:(side ? u : v)-d/2,width:d,height:d)
                            if all.contains(where: { $0.intersects(r) }) { continue }
                            let rank = d - abs(v-depth/2)*0.04
                            if rank > score { best = r; score = rank }
                        }
                    }
                }
            }
        }
        return best.width >= 10 ? best : nil
    }
}

struct Walk {
    let from, to: CGFloat
    let began: Double
    let count: Int
    var duration: Double { Double(count) * 0.31 }
    init(_ from: CGFloat, _ to: CGFloat, now: Double) {
        self.from = from
        self.to = to
        began = now
        count = min(12,Int(ceil(abs(to-from) / 55)))
    }
    func sample(_ now: Double) -> (position: CGFloat, lift: CGFloat) {
        if count == 0 || now >= began + duration { return (to,0) }
        let beats = max(0,(now-began)/0.31)
        let phase = beats - floor(beats)
        let step = min(1,phase/0.90)
        let fraction = (floor(beats) + step) / Double(count)
        return (from + (to-from)*fraction, 4*step*(1-step))
    }
}

struct QuestMap: View {
    let c: SkinContext
    let layout: Board
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var walk: Walk?
    var body: some View {
        let target = layout.destination
        let die = layout.die
        let range = layout.limits
        let pad = layout.safePosition(range.lowerBound) - range.lowerBound
        let pawn = layout.pawnSize
        ZStack {
            Canvas { g, _ in
                paper(&g,layout)
                for (i,r) in c.tiles.enumerated() {
                    plate(&g,r,active: i == layout.active, pressed: i == c.pressedIndex)
                }
                if let r = c.pinButton { button(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
                if let r = c.addButton { button(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
                if let r = c.settingsButton { button(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
                drawTrail(&g,layout)
                drawAtlas(&g,layout,die)
            }
            DMAnimation(c, fps: 12) { t in
                let now = Date.timeIntervalSinceReferenceDate
                let step = !reduced && walk?.to == target ? walk?.sample(now) : nil
                let u = max(range.lowerBound+pad,min(range.upperBound-pad,step?.position ?? target))
                let lift = (step?.lift ?? 0) * pawn * 0.26
                let base = layout.seat(u,lift:lift,height:pawn)
                Pieces(die:die,angle:reduced ? 0 : turn(t),base:base,
                       height:pawn,side:layout.side,tiles:layout.tiles).equatable()
            }
        }
        .onChange(of: target) { old, new in
            let now = Date.timeIntervalSinceReferenceDate
            let source = walk?.sample(now).position ?? old
            walk = reduced ? nil : Walk(source,new,now:now)
        }
    }
}
