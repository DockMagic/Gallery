import SwiftUI

struct Port: View, Animatable {
    let bay: Berth
    var fill: CGFloat
    var pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(fill, pressure) }
        set { fill = newValue.first; pressure = newValue.second }
    }

    // A single soft two-and-a-half second pulse, then a quiet interval.
    static func beacon(at time: Double) -> Double {
        let phase = time.truncatingRemainder(dividingBy: 7)
        guard phase >= 0, phase < 2.5 else { return 0 }
        return 0.38 * (1 - cos(2 * .pi * phase / 2.5))
    }

    static func litRegion(_ r: CGRect, fraction: CGFloat) -> CGRect {
        CGRect(x: r.minX, y: r.minY, width: r.width * max(0,min(1,fraction)), height: r.height)
    }

    var body: some View {
        Canvas { g, size in
            let u = bay.unit
            let lens = CGRect(origin: .zero, size: size).insetBy(dx: 16*u, dy: 11*u)
            let lit = Self.litRegion(lens, fraction: fill)
            let rim = min(u * 1.7, lens.height * 0.17)
            let halo = lit.insetBy(dx: -12*u, dy: -bay.haloDepth)
            let intensity = min(1, fill*4)
            let socket = lens.insetBy(dx: -3.3*u, dy: -rim)
            g.cast(socket, socket.height, [0xb99c80,0xe7cfaf,0xfff4db])
            g.cast(lens.insetBy(dx: -1.25*u,dy: -0.85*u), lens.height, [0x94673d,0xbe955f,0xffedcd])
            g.cast(lens, lens.height,[0xad7441,0xf1c68a,0xe7b16d,0xcf8e4c,0xffdb97])
            var reflection = g
            reflection.clip(to: Path(roundedRect: lens, cornerRadius: lens.height / 2))
            let sheen = CGRect(x: lens.minX, y: lens.minY, width: lens.width*0.6, height: lens.height*0.78)
            reflection.pool(sheen,0xfff9df,opacity: 0.96)
            guard fill > 0 else { return }
            g.pool(halo,0xff6700,opacity: Double(intensity) * 0.91)
            // The lit section throws a soft reflection along the moulded ledge.
            for end in [lit.minX, lit.maxX] {
                let spill = CGRect(x: end - 11*u, y: halo.minY, width: 22*u, height: halo.height)
                g.pool(spill,0xff8100,opacity: Double(intensity) * 0.56)
            }
            g.clip(to: Path(roundedRect: lens, cornerRadius: lens.height / 2))
            g.cast(lit, min(lit.width * 0.5, lens.height * 0.31),
                   [0xe83700,0xff6600,0xffaa15,0xff6500,0xf43c00])
            g.pool(lit,0xffdc49,opacity: 0.52 + 0.43 * Double(pressure))
            g.pool(lit.insetBy(dx: -u, dy: lit.height * 0.15),
                   0xfff9bd, opacity: Double(pressure) * 0.88)
            let tip = CGRect(x: lit.maxX - 5*u, y: lit.minY, width: 5*u, height: lit.height)
            g.pool(tip,0xfff9a0,opacity: min(1,(1-Double(fill))*5))
        }
    }
}
