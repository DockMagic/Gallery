import SwiftUI

struct Pigment {
    let r, g, b: Double

    init(_ hex: Int) {
        self.init(Double(hex >> 16), Double((hex >> 8) & 255), Double(hex & 255))
    }

    init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    func toward(_ end: Self, _ t: Double) -> Self {
        Self(r + t * (end.r - r), g + t * (end.g - g), b + t * (end.b - b))
    }

    var color: Color { Color(red: r / 255, green: g / 255, blue: b / 255) }
}

struct Daylight {
    let top, horizon, disc, mist: Pigment
    let phase: Double
    let night: Bool
    var elevation: Double { sin(phase * .pi) }

    init(date: Date) {
        let local = Calendar.autoupdatingCurrent.dateComponents([.hour, .minute], from: date)
        self.init(hour: Double(local.hour ?? 0) + Double(local.minute ?? 0) / 60)
    }

    // The two arcs meet the horizon at six, using the Mac's wall clock.
    init(hour: Double) {
        night = hour < 6 || hour >= 18
        phase = (hour + (hour < 6 ? 6 : (night ? -18 : -6))) / 12
        let keys: [(Double, Int, Int, Int, Int)] = [
            (0,   0x0f163e, 0x5958ad, 0xc4eaff, 0x8883e4),
            (4,   0x171e54, 0x7165bf, 0xbdeaff, 0x988aff),
            (6,   0x443676, 0xff9993, 0xffdeab, 0xffafa6),
            (9,   0x22498b, 0xa6b1ff, 0xffcd67, 0x96dbff),
            (13,  0x133b80, 0x82bdf6, 0xffd459, 0x80daff),
            (16,  0x293c82, 0xd49cd8, 0xffd790, 0xe3abef),
            (18,  0x4d2a71, 0xff806d, 0xffcf90, 0xff9787),
            (20,  0x211853, 0x9957aa, 0xcfcafa, 0xcd85ed),
            (24,  0x0f163e, 0x5958ad, 0xc4eaff, 0x8883e4)
        ]
        let i = keys.lastIndex(where: { $0.0 <= hour }) ?? 0
        let a = keys[i], b = keys[min(i+1, keys.count-1)]
        let fraction = (hour - a.0) / max(1, b.0 - a.0)
        func shade(_ x: Int, _ y: Int) -> Pigment {
            Pigment(x).toward(Pigment(y), fraction)
        }
        top = shade(a.1,b.1)
        horizon = shade(a.2,b.2)
        disc = shade(a.3,b.3)
        mist = shade(a.4,b.4)
    }
}
