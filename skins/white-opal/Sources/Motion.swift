import SwiftUI

extension Stone {
    func flicker(_ g: GraphicsContext, _ time: CGFloat) {
        let key = CGFloat(seed) * 17.7
        let light = 0.1 + 0.075*sin(time*1.33 + key) + 0.025*cos(time*2.3 + key)
        let v = vein
        shoulders(g).opal(site(v.t, v.sign, metal+1.8), 12, v.fire, light, CGFloat(seed))
    }
}

struct RimEvent: View {
    let stone: Stone
    let bar: Stone
    let gap: Path
    let pressed: Bool
    @State private var phase: CGFloat = 0
    @State private var push: CGFloat = 0
    @State private var down = Date.distantPast

    private func changePressure(_ on: Bool) {
        if on {
            down = Date()
            withAnimation(.easeOut(duration: 0.2)) { push = 1 }
        } else {
            let remaining = max(0, 0.2 - Date().timeIntervalSince(down))
            withAnimation(.easeInOut(duration: 0.43).delay(remaining)) { push = 0 }
        }
    }
    var body: some View {
        RimLight(stone: stone, bar: bar, gap: gap, phase: phase, push: push)
            .onAppear {
                withAnimation(.easeInOut(duration: 0.9)) { phase = 1 }
                if pressed { changePressure(true) }
            }
            .onChange(of: pressed) { _, on in changePressure(on) }
    }
}

struct RimLight: View, Animatable {
    let stone: Stone
    let bar: Stone
    let gap: Path
    var phase: CGFloat
    var push: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(phase, push) }
        set { phase = newValue.first; push = newValue.second }
    }
    var body: some View {
        Canvas { g, _ in
            g.clip(to: bar.path())
            stone.blaze(g, phase, push, gap: gap)
        }
    }
}

struct Tilt: View {
    let layout: OpalLayout
    let active: Int?
    @State private var origin: CGFloat = 0
    @State private var target: CGFloat?
    @State private var event = 0

    private func visit(_ index: Int?) {
        guard let index, layout.stones.indices.contains(index) else { return }
        let bar = layout.bar
        let box = layout.stones[index].box
        let end = bar.upright ? box.midY : box.midX
        let entry = max(0, end - bar.breadth*1.5)
        origin = target == end ? entry : target ?? entry
        target = end
        event += 1
    }

    var body: some View {
        ZStack {
            if let target {
                PassingLight(layout: layout, from: origin, to: target).id(event)
            }
        }
        .onAppear { visit(active) }
        .onChange(of: active) { _, value in visit(value) }
    }
}

struct PassingLight: View {
    let layout: OpalLayout
    let from: CGFloat
    let to: CGFloat
    @State private var travel: CGFloat = 0
    var body: some View {
        Sweep(layout: layout, from: from, to: to, travel: travel)
            .onAppear { withAnimation(.easeInOut(duration: 0.6)) { travel = 1 } }
    }
}

struct Sweep: View, Animatable {
    let layout: OpalLayout
    let from: CGFloat
    let to: CGFloat
    var travel: CGFloat
    var animatableData: CGFloat {
        get { travel }
        set { travel = newValue }
    }
    var body: some View {
        Canvas { g, _ in
            guard travel > 0 && travel < 1 else { return }
            let b = layout.bar
            let x = from + (to - from) * travel
            let u = b.breadth
            g.clip(to: b.path(0.9))
            g.clip(to: layout.gap, style: .init(eoFill: true))
            for sign: CGFloat in [-1, 1] {
                let y = u * (0.5 + 0.425 * sign)
                let spot = b.upright ? CGPoint(x: y, y: x) : CGPoint(x: x, y: y)
                let p = Site(p: spot, angle: b.upright ? .pi/2 : 0)
                let (fire, light) = Fire.tilt(2*travel)
                g.opal(p, 14, fire, light*unit(min(travel, 1-travel)*8), sign)
            }
        }
    }
}
