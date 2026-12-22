import SwiftUI

struct Sky {
    let size: CGSize
    let side: Bool

    static func tile(_ rect: CGRect, small: Bool) -> Path {
        let radius = min(9.5, min(rect.width, rect.height) * (small ? 0.34 : 0.21))
        return Path(roundedRect: rect, cornerRadius: radius, style: .continuous)
    }

    // Paint in units of one hundredth of the short dimension on both axes.
    var scale: CGFloat { max(1, side ? size.width : size.height) / 100 }
    var width: CGFloat { size.width / scale }
    var height: CGFloat { size.height / scale }
    var bounds: Path { Path(CGRect(x: 0, y: 0, width: width, height: height)) }

    struct Bank {
        let x, y, sx, sy: CGFloat
        func local(_ context: GraphicsContext) -> GraphicsContext {
            var g = context
            g.translateBy(x: x, y: y)
            g.scaleBy(x: sx, y: sy)
            return g
        }
    }

    var banks: [Bank] {
        if side {
            let count = max(1, Int((height / 135).rounded()))
            let step = height / CGFloat(count)
            return (0..<count).map { i in
                let flip = i % 2 == 1
                let sx: CGFloat = [0.91, 1.14, 0.82, 1.03][i % 4]
                let offset: CGFloat = [23, 7, 31, 16, 38][i % 5]
                let y = CGFloat(i) * step + (i == 0 ? 3 : -8)
                return Bank(x: flip ? 100 - offset + 166 * sx : offset - 166 * sx,
                            y: y, sx: flip ? -sx : sx, sy: step / 100)
            }
        }
        let count = max(1, Int((width / 280).rounded()))
        // Alternate wide and narrow storm cells, keeping the first and last in frame.
        let weights: [CGFloat] = [1.12, 0.82, 1.24, 0.95, 0.87]
        let spans = (0..<count).map { weights[$0 % weights.count] }
        let unit = width / spans.reduce(0, +)
        var start: CGFloat = 0
        return (0..<count).map { i in
            let flip = i % 3 == 1
            let step = unit * spans[i]
            defer { start += step }
            let y: CGFloat = [0, 15, -2, 10, 4, 18, -1][i % 7]
            return Bank(x: start + (flip ? step : 0), y: y, sx: (flip ? -1 : 1) * step / 280, sy: 1 - y / 87)
        }
    }

    // Each depth moves on its own long cycle. Anchor the main swell at the
    // rain line so the cloud tops rise while the curtains stay attached.
    struct Billow {
        let bank: Bank
        let far: CGAffineTransform
        let middle: CGAffineTransform
        let front: CGAffineTransform
        let curl: CGAffineTransform
        let low: CGAffineTransform

        init(_ rest: Bank, index: Int, time: Double) {
            let phase = Double(index) * 1.73
            func wave(_ period: Double, _ shift: Double = 0) -> CGFloat {
                sin(time * (2 * .pi / period) + phase + shift)
            }
            let drift = 10 * wave(73)
            let lift = 3.8 * wave(57, 0.4) - max(0, 3.5 - rest.y)
            bank = Bank(x: rest.x + drift * min(1, abs(rest.sx)),
                        y: rest.y - lift * rest.sy, sx: rest.sx, sy: rest.sy * (1 + lift / 72))
            let wind: CGFloat = rest.sx < 0 ? -1 : 1
            far = CGAffineTransform(a: 0.92, b: 0, c: 0, d: 0.85,
                                    tx: -126 + wind * 7 * wave(109), ty: 14 + 2 * wave(91, 1))
            middle = CGAffineTransform(a: 0.79, b: 0, c: 0, d: 0.86,
                                       tx: 22 + wind * 7 * wave(63, 1.1), ty: 13 + 3 * wave(51))
            front = CGAffineTransform(a: -0.86, b: 0, c: 0, d: 0.78,
                                      tx: 333 + wind * 11 * wave(49), ty: 23 + 3.8 * wave(43, 1.5))
            curl = CGAffineTransform(a: 0.58, b: 0, c: 0, d: 0.86,
                                     tx: 71 + wind * 8 * wave(39, 2), ty: 34 + 3 * wave(37))
            low = CGAffineTransform(a: 1.8, b: 0, c: 0, d: 0.58,
                                    tx: -85 + wind * 16 * wave(47), ty: 86 + 2 * wave(41, 0.7))
        }
    }

    func landscape(_ context: inout GraphicsContext, layers: [Bank]) {
        var g = context
        g.scaleBy(x: scale, y: scale)
        g.fill(bounds, with: .color(ink(0x322b52)))
        if side {
            g.fill(bounds, with: ramp([0x463863, 0x272544, 0x504169], 0, height))
        } else {
            g.fill(bounds, with: ramp([0x514575, 0xb45e78, 0xffad80, 0x80608a, 0x292849, 0x171934], 0, 100))
        }
        for b in layers {
            var local = b.local(g)
            if side {
                local.fill(Path(CGRect(x: 0, y: 0, width: 320, height: 100)),
                           with: .linearGradient(Gradient(colors: [ink(0xa56289,0), ink(0xe68277,0.85),
                                                                   ink(0x775787,0.35), ink(0x453565,0)]),
                                                 startPoint: .zero, endPoint: CGPoint(x: 0,y: 100)))
            }
            rain(&local)
        }
    }

    func animate(_ context: inout GraphicsContext, layers: [Bank], time: Double, active: CGRect?) {
        var g = context
        g.scaleBy(x: scale, y: scale)
        let motion = layers.enumerated().map { Billow($0.element, index: $0.offset, time: time) }
        for (rest, cell) in zip(layers, motion) {
            var far = rest.local(g)
            far.concatenate(cell.far)
            cloud(&far, distant: true, cell: cell)
        }
        for cell in motion {
            var local = cell.bank.local(g)
            cloud(&local, distant: false, cell: cell)
        }
        if !side {
            for (rest, cell) in zip(layers, motion) {
                var low = rest.local(g)
                low.concatenate(cell.low)
                low.fill(Self.crown, with: ramp([0x49416a,0x17162f], 4, 27))
            }
        }
        weather(&g, layers: layers, motion: motion, time: time)
        if let active {
            backlight(&context, inside: Self.tile(active, small: false), motion: motion)
        }
    }

    func ramp(_ colors: [Int], _ top: CGFloat, _ bottom: CGFloat) -> GraphicsContext.Shading {
        .linearGradient(Gradient(colors: colors.map { ink($0) }), startPoint: CGPoint(x: 0, y: top),
                        endPoint: CGPoint(x: 0, y: bottom))
    }

    // Broad turrets break into much smaller curls along the sunlit shoulders.
    static let crown: Path = {
        var p = Path()
        p.move(to: CGPoint(x: -30, y: 61))
        func curve(_ a: CGFloat, _ b: CGFloat, _ c: CGFloat, _ d: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            p.addCurve(to: CGPoint(x: x,y: y), control1: CGPoint(x: a,y: b), control2: CGPoint(x: c,y: d))
        }
        curve(-27,49, -11,43, 5,50)
        curve(7,43, 16,37, 25,39)
        curve(27,32, 43,29, 52,37)
        curve(58,34, 64,36, 67,40)
        curve(73,34, 81,34, 86,35)
        curve(84,27, 96,21, 102,24)
        curve(108,15, 122,16, 128,21)
        curve(128,14, 135,10, 141,11)
        curve(153,-1, 175,1, 184,14)
        curve(193,11, 203,16, 205,22)
        curve(222,20, 228,33, 227,39)
        curve(234,34, 245,38, 247,43)
        curve(250,42, 256,43, 258,48)
        curve(277,40, 295,49, 294,55)
        curve(304,54, 313,59, 313,64)
        curve(297,70, 269,67, 255,64)
        curve(243,70, 223,70, 212,67)
        curve(205,73, 181,76, 165,70)
        curve(155,76, 147,74, 141,73)
        curve(128,80, 105,78, 95,71)
        curve(85,74, 67,74, 57,67)
        curve(44,70, 30,68, 26,65)
        curve(14,68, -20,69, -30,61)
        p.closeSubpath()
        return p
    }()

    func cloud(_ g: inout GraphicsContext, distant: Bool, cell: Billow) {
        let form = Self.crown
        g.fill(form, with: distant ? ramp([0xffbf92,0xe0898d,0x825f8b], 4, 51)
                                    : ramp([0xffd098,0xff9d7f,0x925779], 4, 56))
        g.clip(to: form)
        g.translateBy(x: -1.1, y: distant ? 1.4 : 2.4)
        if distant {
            g.fill(form, with: ramp([0xb37290,0x775786,0x4e4269], 3, 44))
            return
        }
        g.fill(form, with: ramp([0xcf8394,0x87638a,0x524775,0x2f3056], 3, 60))
        g.clip(to: form)
        var middle = g
        middle.concatenate(cell.middle)
        middle.fill(form, with: ramp([0xad82a0,0x715e8f,0x343359], 5, 55))
        var front = g
        front.concatenate(cell.front)
        front.fill(form, with: ramp([0x82709c,0x474575,0x242442], 4, 52))
        var curl = g
        curl.concatenate(cell.curl)
        curl.fill(form, with: ramp([0x595584,0x282847], 4, 32))
        var base = g
        base.translateBy(x: -39, y: 39)
        base.scaleBy(x: 0.95, y: 0.55)
        base.fill(form, with: ramp([0x544c79,0x1b1c39], 4, 42))
    }

    // Light a pocket between two banks, leaving the scalloped foreground in shadow.
    func backlight(_ context: inout GraphicsContext, inside tile: Path, motion: [Billow]) {
        let rect = tile.boundingRect
        var g = context
        g.clip(to: tile)
        g.scaleBy(x: scale, y: scale)
        for cell in motion {
            let bank = cell.bank
            let x = (rect.midX / scale - bank.x) / bank.sx
            let y = (rect.midY / scale - bank.y) / bank.sy
            let rx = min(105, rect.width / (2 * scale * abs(bank.sx)))
            let ry = min(54, rect.height / (2 * scale * bank.sy))
            guard x + rx > -30, x - rx < 313, y + ry > 0, y - ry < 78 else { continue }
            var cloud = bank.local(g)
            cloud.clip(to: Self.crown)
            let shadow = cell.front.concatenating(CGAffineTransform(translationX: -1.1, y: 2.4))
            cloud.clip(to: Self.crown.applying(shadow), options: .inverse)
            cloud.translateBy(x: x, y: min(53, max(23, y)))
            cloud.scaleBy(x: rx, y: ry)
            let fire = Gradient(colors: [ink(0xffc368,0.94), ink(0xff8d47,0.68), ink(0xff8551,0)])
            cloud.fill(Path(CGRect(x: -1, y: -1, width: 2, height: 2)),
                       with: .radialGradient(fire, center: .zero, startRadius: 0, endRadius: 1))
        }
    }

    func rain(_ g: inout GraphicsContext) {
        var curtains = g
        curtains.concatenate(CGAffineTransform(a: 1,b: 0,c: -0.19,d: 1,tx: 13,ty: 0))
        for x in [48.0, 108.0, 207.0] {
            let span: CGFloat = x == 108 ? 76 : 39
            var haze = curtains
            haze.translateBy(x: x + span * 0.5, y: 68)
            haze.scaleBy(x: span * 0.58, y: 37)
            let mist = Gradient(colors: [ink(0xbcaee8,0.34), ink(0xaf9ade,0.18), ink(0xa899df,0)])
            haze.fill(Path(CGRect(x: -1, y: -0.24, width: 2, height: 1.24)),
                      with: .radialGradient(mist, center: .zero, startRadius: 0, endRadius: 1))
            var lines = Path()
            for j in 0..<Int(span / 2) {
                let u = x + CGFloat(j) * 2.0 + sin(Double(j) * 14)
                lines.move(to: CGPoint(x: u, y: 60))
                lines.addLine(to: CGPoint(x: u, y: 91 + 14 * sin(u * 2.4)))
            }
            curtains.stroke(lines, with: .linearGradient(Gradient(colors: [ink(0xd0caff,0.24),ink(0xbdbeff,0)]),
                            startPoint: CGPoint(x: x,y: 69), endPoint: CGPoint(x: x,y: 102)), lineWidth: 0.9)
        }
    }

    // A slow, single swell in one cell. No repeated strokes or hard on/off changes.
    static func lightning(at time: Double, count: Int) -> (index: Int, strength: Double)? {
        let cycle = time.truncatingRemainder(dividingBy: 360)
        for (event, start) in [49.0, 142.0, 219.0, 326.0].enumerated() {
            let t = (cycle - start) / 5
            if (0...1).contains(t), count > 0 {
                let position = [0.35, 0.81, 0.12, 0.62][event]
                return (Int(Double(count) * position), pow(sin(.pi * t), 2))
            }
        }
        return nil
    }

    static func drop(time: Double, seed: Int) -> (point: CGPoint, strength: Double) {
        let phase = (time / (2.9 + Double(seed % 5) * 0.31) + Double(seed) * 0.618)
            .truncatingRemainder(dividingBy: 1)
        let y = 72 + 29 * phase
        let x = 115 + Double((seed * 19) % 60) - 0.19 * (y - 68)
        return (CGPoint(x: x, y: y), pow(sin(.pi * phase), 2))
    }

    func weather(_ g: inout GraphicsContext, layers: [Bank], motion: [Billow], time: Double) {
        let glow = Self.lightning(at: time, count: layers.count)
        for (i, bank) in layers.enumerated() {
            var local = bank.local(g)
            for j in 0..<10 {
                let drop = Self.drop(time: time, seed: 13 * i + j)
                var p = Path()
                p.move(to: drop.point)
                p.addLine(to: CGPoint(x: drop.point.x - 1.4, y: drop.point.y + 7.4))
                local.stroke(p, with: .color(ink(0xccc7ff, 0.29 * drop.strength)), lineWidth: 1.05)
            }
            if let glow, i == glow.index {
                local = motion[i].bank.local(g)
                local.clip(to: Self.crown)
                let center = CGPoint(x: 175, y: 42)
                let halo = Gradient(colors: [ink(0xffdfca, 0.48 * glow.strength),
                                             ink(0xdbc3ff, 0.24 * glow.strength), ink(0xae99ff, 0)])
                local.translateBy(x: 0, y: 21)
                local.scaleBy(x: 1, y: 0.5)
                local.fill(Path(CGRect(x: 105,y: -28,width: 140,height: 140)),
                           with: .radialGradient(halo, center: center, startRadius: 0, endRadius: 70))
            }
        }
    }
}
