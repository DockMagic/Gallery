import Foundation

enum Strain: String, CaseIterable, Codable {
    case spots = "Spots", stripes = "Stripes", maze = "Maze", coral = "Coral"
    var pair: Rates {
        switch self {
        case .spots: Rates(f: 367, k: 649)
        case .stripes: Rates(f: 350, k: 600)
        case .maze: Rates(f: 290, k: 570)
        case .coral: Rates(f: 545, k: 620)
        }
    }
}

// Integers in ten-thousandths keep labels, chart coordinates and saved rates in sync.
struct Rates: Codable, Equatable {
    var f: Int
    var k: Int
    var preset: Strain? { Strain.allCases.first { $0.pair == self } }
    var title: String { preset?.rawValue ?? "Custom" }
    var valid: Bool { (100...800).contains(f) && (450...750).contains(k) }
    var position: CGPoint { CGPoint(x: Double(f-100)/700, y: Double(750-k)/300) }
    static func chart(_ x: Double, _ y: Double) -> Rates? {
        guard x.isFinite, y.isFinite else { return nil }
        return Rates(f: 100 + Int((700 * min(1,max(0,x))).rounded()),
                     k: 750 - Int((300 * min(1,max(0,y))).rounded()))
    }
    static func label(_ n: Int) -> String { String(format: "%.4f", Double(n)/10000) }
}

enum Stain: String, Codable, CaseIterable {
    case carmine = "Carmine", amber = "Amber", jade = "Jade", azure = "Azure", iris = "Iris", rose = "Rose"
}

struct Culture: Equatable {
    static let n = 112
    static let count = n*n
    var a = [Float](repeating: 1, count: count)
    var b = [Float](repeating: 0, count: count)
    var rates = Strain.coral.pair
    var stain = Stain.carmine
    var empty: Bool { !b.contains { $0 > 0.0001 } }
    static func inside(_ x: Double, _ y: Double) -> Bool {
        (x-0.5)*(x-0.5) + (y-0.5)*(y-0.5) <= 0.25.nextUp
    }

    @discardableResult
    mutating func dab(_ p: CGPoint, erase: Bool = false) -> Bool {
        guard Self.inside(p.x,p.y) else { return false }
        let spots = rates == Strain.spots.pair
        let middle = Double(Self.n-1)/2
        var cx = Double(Self.n)*p.x-0.5, cy = Double(Self.n)*p.y-0.5
        if spots {
            // Keep the same two-ended seed at every subpixel position. The
            // wall would cut off a growing tip, so nestle the dab inside it.
            let distance = hypot(cx-middle,cy-middle)
            let limit = Double(Self.n)/2 - 7
            let scale = limit / max(limit,distance)
            cx = (middle+(cx-middle)*scale).rounded()
            cy = (middle+(cy-middle)*scale).rounded()
        }
        var changed = false
        for y in max(0,Int(cy)-9)...min(Self.n-1,Int(cy)+9) {
            for x in max(0,Int(cx)-9)...min(Self.n-1,Int(cx)+9) {
                let i = y*Self.n+x, dx = Double(x)-cx, dy = Double(y)-cy
                guard Self.domain[i] else { continue }
                // A slightly asymmetric droplet breaks radial symmetry.
                let r2 = dx*dx + dy*dy
                if erase && r2 <= 64 && (a[i] != 1 || b[i] != 0) {
                    a[i] = 1
                    b[i] = 0
                    changed = true
                } else if !erase && (spots ? 0.25*dx*dx + dy*dy + 0.13*dx*dy < 9
                                            : r2 + dx*dy*0.33 < 19 + Double(i%5)) {
                    b[i] = spots ? 0.74 : 0.74 + Float(i%7)*0.025
                    a[i] = 0.22
                    changed = true
                }
            }
        }
        return changed
    }

    private static let domain: [Bool] = (0..<count).map { i in
        inside((Double(i%n)+0.5)/Double(n), (Double(i/n)+0.5)/Double(n))
    }
    struct Cell {
        let i, l, r, u, d: Int
    }
    // Reflect a missing neighbour back onto the cell for a zero-flux wall.
    private static let cells: [Cell] = (0..<count).compactMap { i in
        guard domain[i] else { return nil }
        func neighbour(_ j: Int) -> Int { domain.indices.contains(j) && domain[j] ? j : i }
        return Cell(i:i, l:i%n == 0 ? i : neighbour(i-1), r:i%n == n-1 ? i : neighbour(i+1),
                    u:neighbour(i-n), d:neighbour(i+n))
    }

    // Two scales of smooth value noise, generated once. The finer layer is
    // rotated relative to the first. No tiling, and reopening uses the same agar.
    private static let coralLoss: [Float] = {
        var seed: UInt32 = 15
        let values: [Double] = (0..<4096).map { _ in
            seed = seed &* 1664525 &+ 1013904223
            return Double(seed)/2147483648 - 1
        }
        func smooth(_ t: Double) -> Double { t*t*(3-2*t) }
        func noise(_ x: Double, _ y: Double) -> Double {
            let i = Int(x) + 64*Int(y)
            let u = smooth(x-floor(x)), v = smooth(y-floor(y))
            let top = values[i] + u*(values[i+1]-values[i])
            let bottom = values[i+64] + u*(values[i+65]-values[i+64])
            return top + v*(bottom-top)
        }
        return (0..<count).map { i in
            let x = Double(i % n)/8, y = Double(i / n)/8
            let fine = noise(35 + 1.4*(x+0.5*y), 22 + 1.4*(y-0.5*x))
            return Float(0.0019 + 0.004*(noise(x,y)+0.35*fine))
        }
    }()
    private static let uniformLoss = [Float](repeating:0, count:count)

    // Simultaneous Euler step with unit spacing and time. Never read the output buffers.
    mutating func advance(_ steps: Int) {
        let f = Float(rates.f)/10000, loss = f + Float(rates.k)/10000
        let preset = rates.preset
        let localLoss = preset == .coral ? Self.coralLoss : Self.uniformLoss
        // Only Stripes has directional B diffusion. A stays isotropic, so
        // disturbances along each vertical band smooth out faster than across it.
        let da: Float = preset == .coral ? 0.112 : 0.16
        let across: Float = preset == .stripes ? 0.038 : da/2
        let along: Float = preset == .stripes ? 0.15 : da/2
        var nextA = [Float](repeating: 1, count: Self.count)
        var nextB = [Float](repeating: 0, count: Self.count)
        for _ in 0..<max(0, min(10000,steps)) {
            for c in Self.cells {
                let i = c.i, x = a[i], y = b[i], reaction = x*y*y
                let lapA = a[c.l]+a[c.r]+a[c.u]+a[c.d]-4*x
                let spread = across*(b[c.l]+b[c.r]-2*y) + along*(b[c.u]+b[c.d]-2*y)
                nextA[i] = min(1,max(0,x + da*lapA - reaction + f*(1-x)))
                nextB[i] = min(1,max(0,y + spread + reaction - (loss+localLoss[i])*y))
            }
            swap(&a,&nextA)
            swap(&b,&nextB)
        }
    }

    static func example(_ kind: Strain, steps: Int) -> Culture {
        var dish = Culture()
        dish.rates = kind.pair
        let seeds: [(Double,Double)]
        switch kind {
        case .spots:
            seeds = [(0.28,0.36),(0.58,0.27),(0.49,0.58),(0.72,0.62),(0.23,0.65),(0.56,0.84)]
        case .coral:
            seeds = [(0.5,0.5)]
        case .stripes, .maze:
            seeds = [(0.32,0.59),(0.64,0.63),(0.53,0.32)]
        }
        for (x,y) in seeds {
            dish.dab(CGPoint(x:x,y:y))
        }
        dish.advance(steps)
        return dish
    }
}

struct Record: Codable {
    var version: Int?
    var a,b: Data
    var rates: Rates
    var stain: Stain?

    init(_ dish: Culture) {
        version = 1
        rates = dish.rates
        stain = dish.stain
        a = Self.pack(dish.a)
        b = Self.pack(dish.b)
    }
    private static func pack(_ values: [Float]) -> Data {
        var result = Data(capacity:values.count*4)
        for value in values {
            let bits = value.bitPattern
            for shift in [0,8,16,24] {
                result.append(UInt8(truncatingIfNeeded:bits >> shift))
            }
        }
        return result
    }
    private static func unpack(_ bytes: Data) -> [Float] {
        let raw = [UInt8](bytes)
        return stride(from:0,to:raw.count,by:4).map { i in
            var bits = UInt32(raw[i])
            bits |= UInt32(raw[i+1]) << 8
            bits |= UInt32(raw[i+2]) << 16
            bits |= UInt32(raw[i+3]) << 24
            return Float(bitPattern:bits)
        }
    }
    func read() throws -> Culture {
        guard (version ?? 0) >= 0, (version ?? 0) <= 1, rates.valid,
              a.count == Culture.count*4, b.count == a.count else { throw CocoaError(.coderReadCorrupt) }
        var dish = Culture()
        dish.rates = rates
        dish.stain = stain ?? .carmine
        dish.a = Self.unpack(a)
        dish.b = Self.unpack(b)
        guard dish.a.allSatisfy({ (0...1).contains($0) }), dish.b.allSatisfy({ (0...1).contains($0) }) else {
            throw CocoaError(.coderReadCorrupt)
        }
        return dish
    }
}

struct Archive {
    private(set) var ready = false
    mutating func open(_ bytes: Data?) throws -> Culture {
        ready = false
        let dish = try bytes.map { try PropertyListDecoder().decode(Record.self, from: $0).read() } ?? Culture()
        ready = true
        return dish
    }
    func save(_ dish: Culture) throws -> Data {
        guard ready else { throw CocoaError(.fileWriteNoPermission) }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(Record(dish))
    }
}
