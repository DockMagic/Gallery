import SwiftUI

struct Ink {
    let r, g, b: Double

    init(_ hex: Int) {
        r = Double(hex >> 16) / 255
        g = Double((hex >> 8) & 255) / 255
        b = Double(hex & 255) / 255
    }

    private init(_ r: Double, _ g: Double, _ b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    func mix(_ other: Ink, _ t: Double) -> Ink {
        Ink(r + (other.r - r) * t, g + (other.g - g) * t, b + (other.b - b) * t)
    }

    var color: Color { Color(red: r, green: g, blue: b) }
}

struct Daylight {
    let zenith, horizon, water, deep: Ink
    let lamps: Double

    // Local clock. The two ends of the day share the same night sky.
    static let night = Daylight(zenith: Ink(0x101b36), horizon: Ink(0x484769),
                                water: Ink(0x142848), deep: Ink(0x070f23), lamps: 1)
    static let dawn = Daylight(zenith: Ink(0x514c6e), horizon: Ink(0xce8170),
                               water: Ink(0x383754), deep: Ink(0x121d31), lamps: 0.35)
    static let sun = Daylight(zenith: Ink(0x245778), horizon: Ink(0x84b7bc),
                              water: Ink(0x155367), deep: Ink(0x092035), lamps: 0)
    static let dusk = Daylight(zenith: Ink(0x524569), horizon: Ink(0xe98753),
                               water: Ink(0x493951), deep: Ink(0x131936), lamps: 0.85)
    static let keys: [(Double, Daylight)] = [
        (0, night), (5, night), (6.5, dawn), (8, sun), (16.5, sun),
        (17.5, Daylight(zenith: Ink(0x465378), horizon: Ink(0xd99169),
                       water: Ink(0x324962), deep: Ink(0x112037), lamps: 0)),
        (18.5, dusk), (20, night), (24, night)
    ]

    static func at(_ hour: Double) -> Daylight {
        for ((start, a), (end, b)) in zip(keys, keys.dropFirst()) where hour <= end {
            let u = max(0, (hour - start) / (end - start))
            let t = u * u * (3 - 2 * u)
            return Daylight(zenith: a.zenith.mix(b.zenith, t), horizon: a.horizon.mix(b.horizon, t),
                            water: a.water.mix(b.water, t), deep: a.deep.mix(b.deep, t),
                            lamps: a.lamps + (b.lamps - a.lamps) * t)
        }
        return night
    }
}

struct House {
    let x, width: CGFloat
    let index: Int
    let active, lit: Bool
    var narrow = false
    var distant = false
    func apex(_ r: CGRect) -> CGFloat {
        if distant { return r.minY + r.height * [0.23, 0.31, 0.17, 0.27][index % 4] }
        return r.minY + max(1.3, r.height * (narrow ? 0.04 : [0.07,0.035,0.11,0.065,0.135,0.05,0.1][index % 7]))
    }
    func heightOfRoof(_ r: CGRect) -> CGFloat {
        min(r.height * (distant ? 0.17 : 0.225), width * 0.58)
    }
    var mid: CGFloat { x + width * 0.5 }
    static let walls = [Ink(0xb95040), Ink(0xd69a38), Ink(0x299c98), Ink(0xe4c394),
                        Ink(0xb44739), Ink(0x237888), Ink(0xd39034), Ink(0xead2a6),
                        Ink(0x27867f), Ink(0xc78939)]
    var paint: Ink { Self.walls[index % Self.walls.count] }
    var gable: Int { [0,1,2,3,1,0,3,2,1,2,0,3,1][index % 13] }
    var wall: Ink {
        let navy = Ink(0x09192b)
        let strength = [0.53,0.39,0.45,0.32,0.54,0.55,0.43,0.31,0.49,0.5][index % 10]
        return navy.mix(paint, narrow ? 0.65 : strength*1.14)
    }
}

struct Reach {
    let rect: CGRect
    var houses: [House] = []
    var side = false
    var backdrop = false
    var lamps: [CGFloat] = []
    var quay: CGFloat { rect.minY + rect.height * 0.72 }
    var water: CGFloat { rect.maxY - quay }
    var lampWidth: CGFloat { min(side ? 12 : 15, rect.height * 0.228, rect.width * 0.3) }

    // Complete the landscape across the control area without sending a boat,
    // lamps or a hover outline through it. Bottom rows share a single waterline.
    static func scenery(size: CGSize, side: Bool, streets: [Reach]) -> [Reach] {
        var sections = [Reach]()
        var start: CGFloat = 0
        func append(to end: CGFloat) {
            guard end > start else { return }
            let frame = side ? CGRect(x: 0, y: start, width: size.width, height: end - start)
                             : CGRect(x: start, y: 0, width: end - start, height: size.height)
            var view = Reach(rect: frame, side: side, backdrop: true)
            if frame.width >= 10 && frame.height >= 18 && !(side && start == 0 && !streets.isEmpty) {
                let count = max(1, Int((frame.width / max(13, min(26, frame.height * 0.34))).rounded()))
                let width = frame.width / CGFloat(count)
                for i in 0..<count {
                    view.houses.append(House(x: frame.minX + CGFloat(i) * width, width: width,
                                             index: i + 4, active: false, lit: false, distant: true))
                }
            }
            sections.append(view)
        }
        for street in streets {
            append(to: side ? street.rect.minY : street.rect.minX)
            start = side ? street.rect.maxY : street.rect.maxX
        }
        append(to: side ? size.height : size.width)
        return sections
    }

    mutating func add(_ span: CGRect, start: Int, active: Bool) {
        let count = max(1, Int((span.width / max(15, rect.height * 0.42)).rounded()))
        let w = span.width / CGFloat(count)
        for i in 0..<count {
            houses.append(House(x: span.minX + CGFloat(i)*w, width: w, index: start+i,
                                active: active, lit: active && i == count/2))
        }
    }

    // Keep entire streets between the controls. On side Docks the coordinate
    // that advances to the next street is y, while gravity still points down.
    static func plan(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect], focus: Int?) -> [Reach] {
        let bounds = CGRect(origin: .zero, size: size)
        func low(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
        func high(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
        let end = high(bounds)
        let safe = controls.sorted { low($0) < low($1) }
        var runs: [CGRect] = []
        var cursor: CGFloat = 0
        for r in safe + [CGRect(x: end+2, y: end+2, width: 0, height: 0)] {
            let length = min(end, low(r)-2) - cursor
            if length >= 20 {
                runs.append(side ? CGRect(x: 0, y: cursor, width: size.width, height: length)
                                 : CGRect(x: cursor, y: 0, width: length, height: size.height))
            }
            cursor = max(cursor, high(r)+2)
        }
        var result: [Reach] = []
        for run in runs {
            let slots = tiles.enumerated().filter { run.intersects($0.element) }
                .sorted { low($0.element) < low($1.element) }
            if slots.isEmpty {
                if tiles.isEmpty && run.height >= 26 && run.width >= 18 {
                    var reach = Reach(rect: run, side: side)
                    reach.add(run, start: 0, active: false)
                    if reach.lampWidth >= 7 { reach.lamps = [run.minX + reach.lampWidth/2 + 1] }
                    result.append(reach)
                }
                continue
            }
            var reach = Reach(rect: run)
            var start = low(run)
            for (n, slot) in slots.enumerated() {
                let next = n+1 < slots.count ? slots[n+1].element : nil
                let stop = next.map { (high(slot.element)+low($0))*0.5 } ?? high(run)
                let active = slot.offset == focus
                if side {
                    let row = CGRect(x: 0, y: start, width: size.width, height: stop-start)
                    if row.height >= 22 {
                        var street = Reach(rect: row, side: true)
                        street.add(row.insetBy(dx: 1, dy: 0), start: n*3, active: active)
                        if n % (2 * max(1, slots.count/6)) == 0 && street.lampWidth >= 7 {
                            let inset = street.lampWidth/2 + 0.5
                            street.lamps.append(n % 4 == 0 ? inset : size.width-inset)
                        }
                        result.append(street)
                    }
                } else {
                    let gap = (next.map(low) ?? high(run)) - high(slot.element)
                    // In alternating gaps a single bay faces the open strip between tiles.
                    let bay = n % 2 == 1 && next != nil && gap >= 5.0 && stop-start > 32 && size.height >= 32
                        ? min(15, size.height * 0.29) : 0
                    let span = CGRect(x: start, y: 0, width: stop-start-bay/2, height: size.height)
                    if span.width >= 12 {
                        reach.add(span, start: reach.houses.count, active: active)
                    }
                    if bay > 0 {
                        reach.houses.append(House(x: span.maxX, width: bay, index: reach.houses.count,
                                                  active: false, lit: false, narrow: true))
                    }
                    if reach.lampWidth >= 7 {
                        let inset = reach.lampWidth / 2 + 1
                        if n == 0 && low(slot.element) - start >= 5 {
                            reach.lamps.append(start + inset)
                        }
                        if next != nil && gap >= 5 && n % (2 * max(1, slots.count/6)) == 0 {
                            reach.lamps.append(high(slot.element) + gap/2)
                        }
                        if next == nil && reach.lamps.isEmpty && gap >= 5 {
                            reach.lamps.append(high(run) - inset)
                        }
                    }
                }
                start = side ? stop : (reach.houses.last.map { $0.x + $0.width } ?? stop)
            }
            if !side && !reach.houses.isEmpty { result.append(reach) }
        }
        return result
    }

    func wobble(_ time: Double, _ band: Int, _ house: House) -> Double {
        let p = Double(band) * 1.79 + house.mid * 0.046
        let speed = house.lit ? 2.35 : 1.16
        return (sin(time*speed + p) + 0.45*sin(0.79*time - p*1.8))
             * min(3, house.width * 0.105) * (0.25 + Double(band)*0.15)
    }

    func passage(_ time: Double, row: Int, rows: Int) -> (x: CGFloat, scale: CGFloat, opacity: Double)? {
        guard !backdrop else { return nil }
        let scale = min(1.35, water/12, (rect.width-6)/34)
        guard scale >= 0.61 && rows > 0 else { return nil }
        let distance = rect.width - 4 - 26*scale
        let duration = max(7, min(48, distance/17))
        let period = duration+57
        let cycle = floor(time/period)
        let age = time - cycle*period
        guard Int(cycle) % rows == row && age < duration else { return nil }
        let x = rect.minX + 2 + 13*scale + distance*age/duration
        return (x, scale, min(1, age/1.4, (duration-age)/1.4))
    }
}
