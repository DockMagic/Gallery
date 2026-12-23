import SwiftUI
import DockMagicKit

struct RingRopesSkin: DockSkin {
    let id = "ring-ropes"
    let name = "Ring Ropes"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: ink(0x21232a), secondaryText: ink(0x3c4047), separator: ink(0x685949))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 10) }

    func background(_ c: SkinContext) -> some View {
        ZStack(alignment: .topLeading) {
            Canvas { g, size in
                DuckCloth.draw(&g, c)
            }
            ForEach(c.tiles.indices, id: \.self) { i in
                let ring = RingLayout(tile: c.tiles[i], size: c.size, side: c.edge != .bottom)
                LiveRing(c: c, index: i, ring: ring)
                    .frame(width: ring.bounds.width, height: ring.bounds.height)
                    .offset(x: ring.bounds.minX, y: ring.bounds.minY)
            }
        }
        .frame(width: c.size.width, height: c.size.height)
    }
}

func ink(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8) & 255)/255, blue: Double(rgb & 255)/255)
}

struct RingLayout {
    let bounds: CGRect
    let rim: CGRect
    let posts: CGRect
    let side: Bool
    let scale: CGFloat
    let thickness: CGFloat
    let endWidth: CGFloat
    let compact: Bool
    // Clockwise from the top. Leave the outside of the stroke inside the bar.
    let travel: [CGFloat]
    let recoil: [CGFloat]

    func bindingLength(_ length: CGFloat, _ amount: CGFloat, linen: Bool) -> CGFloat {
        if linen {
            // Keep the center of the short spans pale even under tension.
            return min(length * 0.13, 6.8 * scale + 1.5 * amount)
        }
        return min(length * 0.22, (compact ? 9 : 12) * scale + 4 * amount)
    }

    func bow(_ edge: Int, _ amount: CGFloat) -> CGFloat {
        // Scale both reverse swings together so they keep their relative size.
        amount >= 0 ? travel[edge] * amount : recoil[edge] * amount / 0.625
    }

    init(tile r: CGRect, size: CGSize, side: Bool) {
        self.side = side
        let short = min(r.width, r.height)
        let k = min(1.30, max(0.82, short / 64))
        scale = k
        compact = side ? r.height < 57 || r.height < r.width * 0.85 : r.width < r.height * 1.38
        let insetX: CGFloat
        let insetY: CGFloat
        if side {
            thickness = min(5.05, 5.65 * k)
            endWidth = compact ? 3.25 : min(5.1, 5.05 * k)
            insetX = 5.4
            insetY = compact ? 1.15 : min(4.7, 4.25 * k)
        } else if compact {
            thickness = 3.85
            endWidth = 3.65
            insetX = 1.1
            insetY = 1.55
        } else {
            thickness = min(5.25, 5.35 * k)
            endWidth = 3.0
            insetX = -0.65
            insetY = min(5.0, r.height * 0.075)
        }
        let rail = r.insetBy(dx: insetX, dy: insetY)
        bounds = r.insetBy(dx: -9, dy: -9).intersection(CGRect(origin: .zero, size: size))
        rim = rail.offsetBy(dx: -bounds.minX, dy: -bounds.minY)
        let px = side ? max(insetX, 8.5*k - 3) : (compact ? 2.6 : 3.55*k)
        let py = compact ? 1.7 : insetY
        posts = r.insetBy(dx:px,dy:py).offsetBy(dx:-bounds.minX,dy:-bounds.minY)

        let xRoom = min(rim.minX, bounds.width - rim.maxX) - (side ? thickness : endWidth) * 0.49 - 0.25
        let yRoom = min(rim.minY, bounds.height - rim.maxY) - (side ? endWidth : thickness) * 0.49 - 0.25
        let dx = min(xRoom, side ? 5.25 : (compact ? 5.65 : 5.0))
        let dy = min(yRoom, compact ? 5.15 : (side ? 6.8 : 8.0))
        travel = [dy, dx, dy, dx].map { max(0, $0) }

        // The gauge almost fills its face, whereas the long runs over the
        // labels have room for the full return stroke.
        let backX: CGFloat = side ? min(1.7, max(0.55, (r.width-54)/8)) : (compact ? 1.25 : 0.15)
        let backY: CGFloat = compact ? (side ? 0.50 : 1.15) : min(5, max(1.3, (r.height-36)*0.18))
        recoil = [backY, backX, backY, backX]
    }
}

struct RopePull {
    let start: Double
    let from: Double
    let pressed: Bool
    let release: Bool

    var duration: Double { pressed ? 0.18 : (release ? 1.2 : 1.50) }
    var target: Double { pressed ? (from > 0.48 ? 0 : 0.94) : 0 }

    func position(_ age: Double) -> Double {
        if age >= duration { return target }
        let loadTime = pressed ? 0.18 : 0.30
        if !release && age < loadTime {
            let blend = (1 - cos(.pi * max(0, age) / loadTime)) / 2
            return from + ((pressed ? target : 1) - from) * blend
        }
        // Six frames per half-cycle at 30 fps. Each turning point has zero
        // velocity, including the transition from loading to free vibration.
        let peaks = [1.0, -0.625, 0.375, -0.25, 0.125, -0.055, 0.0]
        let phase = min(6, max(0, (age - (release ? 0 : loadTime)) * 5))
        let i = min(5, Int(phase))
        let blend = (1 - cos(.pi * (phase - Double(i)))) / 2
        let wave = peaks[i] + (peaks[i+1] - peaks[i]) * blend
        return (release ? from : 1) * wave
    }
}

private struct LiveRing: View {
    let c: SkinContext
    let index: Int
    let ring: RingLayout
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var pull: RopePull?
    @State private var rest = 0.0
    @State private var held = false
    private var active: Int {
        if !c.dockVisible || reduce || c.isPreview { return -1 }
        if c.pressedIndex == index { return 2 }
        return c.hoveredIndex == index ? 1 : 0
    }

    var body: some View {
        Group {
            if active < 0 {
                artwork(c.pressedIndex == index ? 0.5 : (c.hoveredIndex == index ? 1 : 0))
            } else if let pull {
                DMAnimation(c, fps: 30) { _ in
                    artwork(pull.position(Date.timeIntervalSinceReferenceDate - pull.start))
                }
            } else {
                artwork(rest)
            }
        }
        .task(id: active) {
            let now = Date.timeIntervalSinceReferenceDate
            let current = pull.map { $0.position(now - $0.start) } ?? rest
            let wasPressed = held
            held = active == 2
            if active < 0 || (active == 0 && !wasPressed) {
                if active < 0 { pull = nil; rest = 0 }
                else if let pull { await finish(pull) }
                return
            }
            let event = RopePull(start: now, from: current, pressed: active == 2,
                                 release: wasPressed && active != 2 && current > 0.3)
            pull = event
            rest = 0
            await finish(event)
        }
    }

    private func finish(_ event: RopePull) async {
        let remaining = event.duration - (Date.timeIntervalSinceReferenceDate - event.start)
        do { try await Task.sleep(for: .seconds(max(0, remaining))) }
        catch { return }
        guard !Task.isCancelled else { return }
        rest = event.target
        pull = nil
    }

    private func artwork(_ amount: Double) -> some View {
        Canvas { g, _ in
            RingArt.draw(&g, ring, amount)
        }
    }
}
