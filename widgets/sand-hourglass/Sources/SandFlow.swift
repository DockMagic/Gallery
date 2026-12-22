import Foundation

// The chamber runs from the waist (0) to its flat end (84).
// A cubic profile gives a narrow rounded throat and a flared shoulder.
enum Chamber {
    static func profile(_ t: Double) -> CGPoint {
        let u = 1-t
        return CGPoint(x: 3.0 + 47 * (3*u*t*t + t*t*t), y: 33*u*u*t + 84*u*t*t + 66*t*t*t)
    }

    static func radius(_ y: Double) -> Double {
        if y >= 66 { return 50 - 6 * pow((y-66)/18, 2) }
        var lo = 0.0, hi = 1.0
        for _ in 0..<18 {
            let mid = (lo+hi)*0.5
            if profile(mid).y < y { lo = mid } else { hi = mid }
        }
        return profile((lo+hi)/2).x
    }

    // Rank equal-area cells by the surface level at which they are covered.
    // Both ends get exactly the same amount of sand even as the slopes change.
    struct Levels {
        let top: [Double]
        let base: [Double]
        init() {
            var a: [Double] = [], b: [Double] = []
            for row in 0..<336 {
                let depth = (Double(row)+0.5)/4
                let width = Int((radius(depth)*4).rounded())
                for col in 0..<width {
                    let x = (Double(col)+0.5)/4
                    a.append(depth - Chamber.dip(x))
                    b.append(84 - depth + Chamber.slope(x))
                }
            }
            let count = Int(Double(a.count)*0.79)
            top = Array(a.sorted().prefix(count))
            base = Array(b.sorted().prefix(count))
        }
        func height(_ fraction: Double, upper: Bool) -> Double {
            let table = upper ? top : base
            let pos = max(0, min(1, fraction)) * Double(table.count-1)
            let i = Int(pos)
            let d = pos - Double(i)
            return table[i] * (1-d) + table[min(i+1, table.count-1)] * d
        }
    }
    static let levels = Levels()
    static func slope(_ x: Double) -> Double { 0.48 * (sqrt(x*x+5)-sqrt(5.0)) }
    static func dip(_ x: Double) -> Double { 6 * (1-exp(-x*x/190)) }
}

struct Flow {
    let fraction: Double
    let sand: Sand
    let deadline: Date?
    var drop: Double { 84 - Chamber.levels.height(1-fraction, upper: false) }

    // A grain already in flight finishes its fall. A few bounce outwards and settle.
    func grains(at date: Date) -> [CGPoint] {
        guard let deadline else { return [] }
        let t = date.timeIntervalSince(deadline)
        guard t < 1 else { return [] }
        let distance = drop
        let flight = sqrt(distance / 300)
        let latest = Int(floor(min(t,0)*64))
        var grains: [CGPoint] = []
        for i in (latest-54)...latest {
            let age = t - Double(i)/64
            guard age >= 0 else { continue }
            let q = Double((i &* 37) & 63)/63
            let direction = i % 2 == 0 ? 1.0 : -1.0
            if age < flight {
                grains.append(CGPoint(x: (q-0.5)*(1.1+age*3), y: 300*age*age))
            } else if i % 3 == 0 || (t >= 0 && i >= -4) {
                let bounce = (age-flight)/(0.27+q*0.36)
                if bounce > 1 { continue }
                let x = direction * (3+q*10)*bounce
                let y = distance + Chamber.slope(x) - (2+q*4)*sin(.pi*bounce)
                if y < 84 { grains.append(CGPoint(x:x, y:y)) }
            }
        }
        return grains
    }
}
