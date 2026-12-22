import SwiftUI

struct Instruments {
    let day: Double
    let time: Double

    func bulb(_ g: inout GraphicsContext, _ r: CGRect, index: Int) {
        let light = Lighting.lamp(index, day: day)
        let power = Lighting.intensity(index, time: time)
        let center = CGPoint(x: r.midX, y: r.midY)
        let radius = r.width * 1.48
        let halo = Gradient(colors: [light.color.opacity(0.74 * power), .clear])
        let area = r.insetBy(dx: -r.width, dy: -r.width)
        g.fill(Path(ellipseIn: area), with: .radialGradient(halo, center: center,
                                                          startRadius: 0, endRadius: radius))
        let lens = r.insetBy(dx: r.width * 0.105, dy: r.width * 0.105)
        let shine = Gradient(colors: [light.mix(Ink(0xfff7db), 0.84).color, light.color,
                                      light.mix(Ink(0x250f00), 0.5).color])
        var bulb = g
        bulb.opacity = power
        bulb.fill(Path(ellipseIn: lens), with: .radialGradient(shine,
                  center: CGPoint(x: center.x, y: center.y - lens.height * 0.12),
                  startRadius: 0, endRadius: lens.width * 0.62))
    }

    func horizon(_ g: inout GraphicsContext, _ r: CGRect, round: Bool) {
        guard r.height >= 1.5, r.width >= 12 else { return }
        let rim = Path(roundedRect: r, cornerRadius: r.height / 2)
        g.wash(rim, r, [.black, Ink(0x818284).color])
        let inset: CGFloat = round ? 2.5 : 0.08
        let w = r.width - 2 * inset
        let h = r.height - 2 * inset
        let box = CGRect(x: -w/2, y: -h/2, width: w, height: h)
        let glass = Path(roundedRect: box, cornerRadius: h / 2)
        var face = g
        face.translateBy(x: r.midX, y: r.midY)
        face.clip(to: glass)
        var sky = face
        sky.rotate(by: .radians(atan(h / w * (round ? 0.52 : 0.92) * Lighting.bank(time))))
        let blue = Ink(0x509bc6).color
        let earth = Ink(0xce7341).color
        let upper = CGRect(x: -w, y: -h/2, width: w*2, height: h/2)
        let lower = CGRect(x: -w, y: 0, width: w*2, height: h/2)
        sky.wash(Path(upper), upper, [Ink(0x1e405b).color, blue])
        sky.wash(Path(lower), lower, [earth, Ink(0x582818).color])
        sky.line(-w, 0, w, 0, Ink(0xfff0d5).color, round ? 1.1 : min(0.85, h * 0.2))
        let gold = Ink(0xffbf53).color
        if round {
            for sign: CGFloat in [-1, 1] {
                sky.line(-w*0.12, h*0.17*sign, w*0.12, h*0.17*sign, .white, 0.8)
                face.line(w*0.1*sign, 0, w*0.39*sign, 0, .black, 3.2)
                face.line(w*0.1*sign, 0, w*0.39*sign, 0, gold, 1.6)
            }
            face.fill(Path(ellipseIn: CGRect(x: -1.25, y: -1.25, width: 2.5, height: 2.5)), with: .color(gold))
            g.stroke(Path(ellipseIn: r.insetBy(dx: 1.5, dy: 1.5)), with: .color(.black), lineWidth: 1.8)
        } else {
            let count = Int(w / 16)
            for i in -count...count where abs(i) >= 2 {
                let x = CGFloat(i) * 8
                face.line(x, -h/2, x, -h/2 + h * (i % 4 == 0 ? 0.56 : 0.3), .white.opacity(0.76), 0.9)
            }
            for sign: CGFloat in [-1, 1] {
                face.line(2*sign, 0, 11*sign, 0, .black, 3)
                face.line(2*sign, 0, 11*sign, 0, gold, 1.5)
            }
        }
    }
}
