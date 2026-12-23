import DockMagicKit
import SwiftUI

struct CaramelCrackSkin: DockSkin {
    let id = "caramel-crack"
    let name = "Caramel Crack"
    var shell: SkinShell { SkinShell(material:false,cornerRadius:0) }
    var colors: SkinColors {
        SkinColors(hover:.clear,pressed:.clear,selected:.clear,
                   text:cc(0x411a0b), secondaryText:cc(0x662e13), separator:cc(0x8e4818))
    }
    func background(_ c: SkinContext) -> some View {
        let side = c.edge != .bottom
        let tiles = c.tiles.enumerated().map { Mould.tile($0.element,side:side,index:$0.offset) }
        let buttons = [c.addButton,c.settingsButton,c.pinButton]
        let active = c.pressedControl ?? c.hoveredControl
        ZStack {
            Dish(size:c.size,side:side,tiles:tiles).equatable()
            Seats(buttons:buttons,active:active == .add ? 0 : active == .settings ? 1 : active == .pin ? 2 : nil,
                  pressed:c.pressedControl != nil).equatable()
            Torching(c:c,tiles:tiles)
        }
    }
}

struct Dish: View, Equatable {
    let size: CGSize
    let side: Bool
    let tiles: [Mould]

    var body: some View {
        Canvas { g,_ in
            let r = CGRect(origin:.zero,size:size).insetBy(dx:1.6,dy:1.6)
            let lip = min(6,(side ? size.width:size.height)*0.078)
            let bar = Mould(face:r.insetBy(dx:lip,dy:lip),radius:min(16,min(r.width,r.height)*0.21),
                            lipX:lip,lipY:lip,pitch:side ? 17.5:17,seed:317)
            bar.porcelain(g)
            g.clip(to:bar.wall)
            var filling = bar
            if !side, let first = tiles.first {
                // The custard trough begins under the first sugar panel.
                let start = max(0,first.face.minX+first.radius-bar.face.minX)
                filling.face.origin.x += start
                filling.face.size.width -= start
            }
            filling.custard(g,base:true)
            for tile in tiles {
                tile.porcelain(g)
                tile.custard(g,base:false)
            }
        }
    }
}

struct Seats: View, Equatable {
    let buttons: [CGRect?]
    let active: Int?
    let pressed: Bool

    var body: some View {
        Canvas { g,_ in
            for (i,frame) in buttons.enumerated() {
                guard let b = frame else { continue }
                let inset = min(2.4,min(b.width,b.height)*0.14)
                let f = b.insetBy(dx:inset,dy:inset)
                let dish = Mould(face:f,radius:min(f.width,f.height)*0.48,lipX:3.6,lipY:3.6,
                                 pitch:7,seed:85+i,control:true)
                dish.porcelain(g)
                dish.custard(g,base:false)
                if i == active {
                    let stops = ramp([(0,0xfff7da),(0.53,0xffebad),(0.8,0xffb02e),(1,pressed ? 0x882402:0xe25a03)])
                    g.fill(dish.round(),with:.radialGradient(stops,center:CGPoint(x:f.midX,y:f.midY),
                                                           startRadius:0,endRadius:dish.radius*(pressed ? 0.88:1.04)))
                }
            }
        }
    }
}

struct Firing {
    var started: TimeInterval
    var left: TimeInterval?
    var pressed: TimeInterval?
    static let recovery = 1.9
    static let lapFPS = 30.0

    func remainingLap(_ tile: Mould, at now: Double) -> Double {
        guard left == nil else { return 0 }
        return max(0, Heat.duration(tile) - heat(now).elapsed)
    }

    func heat(_ now: Double) -> Heat {
        let cooling = left.map { unit((now-$0)/Self.recovery) } ?? 0
        let press = pressed.map { unit(1-(now-$0)/0.62) } ?? 0
        return Heat(elapsed:max(0,(left ?? now)-started),
                    cool:cooling*cooling*(3-2*cooling),impact:press)
    }
}

struct Torching: View {
    let c: SkinContext
    let tiles: [Mould]
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var batches: [Int:Firing] = [:]
    @State private var heating: Int?
    @State private var moving = false

    private var target: Int? { c.pressedIndex ?? c.hoveredIndex }
    private var changes: [Int] {
        [target ?? -1,c.pressedIndex ?? -1,c.dockVisible ? 1:0,reduce ? 1:0,tiles.count]
    }

    var body: some View {
        ZStack {
            if c.dockVisible || c.isPreview {
                if c.isPreview || reduce {
                    Canvas { g,_ in
                        if let i = target, tiles.indices.contains(i) {
                            let t = tiles[i]
                            let time = c.isPreview ? 0.702*Heat.duration(t) : 12
                            t.torch(g,Heat(elapsed:time,cool:0,impact:c.pressedIndex == i ? 1:0))
                        }
                    }
                } else {
                    // Only the plate with a travelling flame needs the fast clock.
                    if let i = heating, let firing = batches[i], tiles.indices.contains(i) {
                        DMAnimation(c,fps:Firing.lapFPS) { _ in
                            overlay([i:firing],at:Date.timeIntervalSinceReferenceDate)
                        }
                    }
                    let rest = batches.filter { $0.key != heating }
                    if !rest.isEmpty {
                        if moving {
                            DMAnimation(c,fps:12) { _ in
                                overlay(rest,at:Date.timeIntervalSinceReferenceDate)
                            }
                        } else {
                            overlay(rest,at:Date.timeIntervalSinceReferenceDate)
                        }
                    }
                }
            }
        }
        .task(id:changes) {
            guard !c.isPreview, !reduce, c.dockVisible else {
                heating = nil
                batches = [:]
                moving = false
                return
            }
            let now = Date.timeIntervalSinceReferenceDate
            var next = batches.filter { tiles.indices.contains($0.key) && $0.value.heat(now).cool < 1 }
            for (i,b) in next where i != target && b.left == nil {
                next[i]?.left = now
            }
            var lap = 0.0
            var duration = next.values.compactMap { firing in
                firing.left.map { max(0, Firing.recovery - (now-$0)) }
            }.max() ?? 0
            if let i = target, tiles.indices.contains(i) {
                var b = next[i] ?? Firing(started:now)
                if b.left != nil {
                    let h = b.heat(now)
                    b.started = now-min(h.elapsed,Heat.duration(tiles[i]))*(1-h.cool)
                    b.left = nil
                }
                if c.pressedIndex == i { b.pressed = now }
                lap = b.remainingLap(tiles[i],at:now)
                let settling = Heat.duration(tiles[i])+0.85-(now-b.started)
                let releasing = b.pressed.map { 0.62-(now-$0) } ?? 0
                duration = max(duration,settling,releasing)
                next[i] = b
            }
            batches = next
            heating = lap > 0 ? target : nil
            moving = duration > 0
            guard moving else { return }
            do {
                if lap > 0 {
                    try await Task.sleep(for:.seconds(lap))
                    try Task.checkCancellation()
                    heating = nil
                }
                try await Task.sleep(for:.seconds(max(0,duration-lap)))
                try Task.checkCancellation()
            } catch { return }
            batches = next.filter { $0.value.left == nil }
            moving = false
        }
    }

    private func overlay(_ plates: [Int:Firing],at now: Double) -> some View {
        Canvas { g,_ in
            for (i,b) in plates where tiles.indices.contains(i) {
                var h = b.heat(now)
                if c.pressedIndex == i { h.impact = 1 }
                tiles[i].torch(g,h)
            }
        }
    }
}
