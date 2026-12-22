import SwiftUI

struct Tint {
    let r, g, b: Double

    func mix(_ other: Tint, _ amount: Double) -> Tint {
        Tint(r: r + (other.r - r) * amount,
             g: g + (other.g - g) * amount,
             b: b + (other.b - b) * amount)
    }

    func color(_ alpha: Double = 1) -> Color {
        Color(red: r, green: g, blue: b, opacity: alpha)
    }

    static let white = Tint(r: 1, g: 1, b: 1)
    static let spectrum = [
        Tint(r: 0.23, g: 0.98, b: 0.74),
        Tint(r: 0.15, g: 0.80, b: 1.00),
        Tint(r: 0.48, g: 0.47, b: 1.00),
        Tint(r: 0.86, g: 0.40, b: 1.00),
        Tint(r: 1.00, g: 0.38, b: 0.61),
        Tint(r: 1.00, g: 0.68, b: 0.34)
    ]

    static func at(_ position: Double) -> Tint {
        let p = min(1, max(0, position)) * Double(spectrum.count - 1)
        let i = min(Int(p), spectrum.count - 2)
        return spectrum[i].mix(spectrum[i + 1], p - Double(i))
    }
}

enum Music {
    static func smooth(_ x: Double) -> Double {
        let u = min(1, max(0, x))
        return u * u * (3 - 2 * u)
    }

    // Six voicings. Neighbouring notes overlap as one group releases into the next.
    static let chords = [[0,3,7], [2,5,8], [0,4,6], [1,5,7], [0,2,6], [1,4,8]]

    static func level(_ note: Int, _ time: Double) -> Double {
        let beat = time / 5.8 + 0.48 - 0.09 * sin(Double(note) * 1.5)
        let bar = Int(floor(beat))
        let phase = beat - floor(beat)
        let voice = note % 9
        func weight(_ step: Int) -> Double {
            let group = chords[(step % chords.count + chords.count) % chords.count]
            if group.contains(voice) { return 1 }
            if group.contains((voice + 1) % 9) { return 0.42 }
            return 0
        }
        let release = weight(bar - 1) * (1 - smooth(phase / 0.82))
        let rise = weight(bar) * smooth(phase / 0.68)
        return min(1, rise + release)
    }

    // Each rank strikes once, shortest first, and holds a softer glow.
    static func strike(rank: Int, count: Int, age: Double) -> Double {
        let delay = min(0.16, 1.36 / Double(max(1, count - 1))) * Double(rank)
        let t = age - delay
        return smooth(t / 0.23) * (1 - 0.37 * smooth((t - 0.38) / 1.08))
    }

    struct Light {
        let height, brightness, accent: Double
    }

    static func light(_ pipe: Pipe, count: Int, time: Double, age: Double, power: Double) -> Light {
        let note = level(pipe.note, time)
        let accent = power * strike(rank: pipe.rank, count: count, age: age)
        return Light(height: min(1, 0.06 + 0.94 * note + 1.38 * accent),
                     brightness: min(1, 0.09 + 0.69 * note + 0.08 * power + accent),
                     accent: accent)
    }
}

struct Pipe {
    let frame: CGRect
    let tint: Tint
    let note: Int
    let rank: Int
    var lip: CGRect {
        CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: frame.width * 0.32)
    }
    var body: Path {
        let x = frame.width * 0.5
        return Path(roundedRect: frame, cornerSize: CGSize(width: x, height: x * 0.32))
    }
}

struct Bank {
    let slot: CGRect
    let pipes: [Pipe]
    let index: Int?
    let foot: Double

    init(_ slot: CGRect, index: Int?, side: Bool, size: CGSize, start: Int) {
        self.slot = slot
        self.index = index
        let scale = min(slot.height, side ? size.width : size.height)
        let margin = min(slot.width * 0.055, scale * 0.04)
        let available = slot.width - 2 * margin
        let count = side ? 4 : max(index == nil ? 2 : 3, Int((available / (scale * 0.29)).rounded()))
        let pitch = (slot.width - 2 * margin) / Double(count)
        let width = min(pitch * 0.81, scale * 0.36)
        let bottom = slot.maxY - min(3.5, slot.height * 0.078)
        foot = bottom
        let span = bottom - slot.minY - min(1.6, scale * 0.04)
        let seed = Double(index ?? 0)
        let heights = (0..<count).map { i -> Double in
            let x = Double(i) / Double(max(1, count - 1))
            if index == nil { return [0.91, 0.68, 0.83, 0.98][i % 4] }
            if side && index == 0 { return [0.97, 0.68, 0.51, 0.83][i] }
            let wave = side ? x * (2.9 + 0.21 * seed) + seed * 1.93 : Double(start + i) * 0.79
            return 0.72 + 0.215 * cos(wave) + 0.06 * sin(Double(start + i) * 2.28)
        }
        let order = heights.indices.sorted { heights[$0] < heights[$1] }
        var ranks = Array(repeating: 0, count: count)
        for (rank, position) in order.enumerated() { ranks[position] = rank }
        pipes = heights.indices.map { i in
            let x = slot.minX + margin + pitch * (Double(i) + 0.5)
            let h = span * heights[i]
            let frame = CGRect(x: x - width / 2, y: bottom - h, width: width, height: h)
            let position = side ? 0.75 * slot.midY / size.height + 0.25 * x / size.width : x / size.width
            let tint = Tint.at(position + 0.046 * sin(Double(start + i) * 0.64))
            return Pipe(frame: frame, tint: tint, note: start + i, rank: ranks[i])
        }
    }
}
