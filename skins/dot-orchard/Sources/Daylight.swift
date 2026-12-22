import SwiftUI

struct Pigment: Equatable {
    let r, g, b: Double

    init(_ rgb: Int) {
        r = Double(rgb >> 16) / 255
        g = Double((rgb >> 8) & 255) / 255
        b = Double(rgb & 255) / 255
    }

    private init(_ red: Double, _ green: Double, _ blue: Double) {
        r = red
        g = green
        b = blue
    }

    func mix(_ other: Pigment, _ t: Double) -> Pigment {
        Pigment(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t)
    }

    var color: Color { Color(red: r, green: g, blue: b) }
    static let linen = Pigment(0xfff5d9)
    static let wash = Pigment(0xfffdf1)
    static let baseOpacity = 0.27
    static let washOpacity = 0.665
    static let ink = Pigment(0x102643)
    static let muted = Pigment(0x30425b)
}

struct Daylight: Equatable {
    enum Paint: Int {
        case sky, air, cloud, light, farHill, hill, grass, shade, flower, pollen
    }

    let pigments: [Pigment]
    subscript(_ paint: Paint) -> Pigment { pigments[paint.rawValue] }

    private init(_ hex: [Int]) { pigments = hex.map(Pigment.init) }
    private init(_ colors: [Pigment]) { pigments = colors }

    static let peach = Daylight([0xf58167, 0xffb48a, 0xffead4, 0xffdf75, 0xb1bc93,
                                 0xcdd76a, 0x7eb269, 0x408976, 0xf4543e, 0xffb433])
    static let noon = Daylight([0x2584db, 0x5bc2f7, 0xe3faff, 0xffdf58, 0x5fb8ae,
                                0xafce3b, 0x50af53, 0x107969, 0xf35c38, 0xffc823])
    static let lilac = Daylight([0x8361bc, 0xc5a2ed, 0xffdeed, 0xffbb58, 0x9680b6,
                                 0xffcb55, 0xeda438, 0xab6253, 0xaf4982, 0xffeb75])

    static func at(hour: Double) -> Daylight {
        func fade(_ from: Daylight, _ to: Daylight, _ t: Double) -> Daylight {
            let amount = t * t * (3 - 2 * t)
            return Daylight(zip(from.pigments, to.pigments).map { $0.mix($1, amount) })
        }
        switch hour {
        case 4..<6: return fade(lilac, peach, (hour - 4) / 2)
        case 6..<8.5: return peach
        case 8.5..<11.5: return fade(peach, noon, (hour - 8.5) / 3)
        case 11.5..<14.5: return noon
        case 14.5..<18: return fade(noon, lilac, (hour - 14.5) / 3.5)
        default: return lilac
        }
    }

    static func local(_ date: Date, calendar: Calendar = .autoupdatingCurrent) -> Daylight {
        let time = calendar.dateComponents([.hour, .minute], from: date)
        return at(hour: Double(time.hour ?? 12) + Double(time.minute ?? 0) / 60)
    }
}

// Repeatable brush placement keeps the canvas still when the light changes.
struct Scatter {
    var seed: UInt64 = 2593
    mutating func next() -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return Double(seed >> 32) / 4294967296
    }
}
