import Foundation

struct Wheel: Codable, Hashable {
    static let sizes = [8,12,16,24,32]
    let x: Int
    let y: Int
    let teeth: Int
    let front: Bool
    var radius: Int { teeth / 4 }
    init(_ x: Int, _ y: Int, _ teeth: Int, _ front: Bool = false) {
        self.x = x
        self.y = y
        self.teeth = teeth
        self.front = front
    }
    var valid: Bool {
        guard Self.sizes.contains(teeth), (0...46).contains(x), (0...20).contains(y) else { return false }
        return x >= radius - 2 && x <= 48 - radius && y >= radius - 2 && y <= 22 - radius
    }
    func squaredDistance(_ b: Wheel) -> Int {
        let dx = x - b.x, dy = y - b.y
        return dx * dx + dy * dy
    }
    func touches(_ b: Wheel) -> Bool {
        let d = radius + b.radius
        return front == b.front && squaredDistance(b) == d*d
    }
    func shares(_ b: Wheel) -> Bool { front != b.front && x == b.x && y == b.y }
    func fits(_ others: [Wheel]) -> Bool {
        valid && others.allSatisfy { b in
            guard b.valid else { return false }
            let d = radius + b.radius
            return front != b.front || squaredDistance(b) >= d*d
        }
    }
}

struct Challenge {
    let motor: Wheel
    let output: Wheel
    let target: Double?
    let solution: [Wheel]
    let supply: [Int]
    var fixed: [Wheel] { [motor, output] }
    // Each digit is a pitch radius in peg intervals. '=' changes decks on the same shaft.
    init(_ radii: String, _ path: String, _ start: Int, _ speed: Double?, _ extras: [Int] = []) {
        let sizes = radii.compactMap { $0.wholeNumberValue }
        var wheel = Wheel(6,start,(sizes.first ?? 4)*4)
        motor = wheel
        var route = [wheel]
        for (r, step) in zip(sizes.dropFirst(),path) {
            let d = wheel.radius + r
            let x = wheel.x + (step == ">" ? d : 0)
            let y = wheel.y + (step == "u" ? -d : step == "d" ? d : 0)
            wheel = Wheel(x,y,r*4,step == "=" ? !wheel.front : wheel.front)
            route.append(wheel)
        }
        output = wheel
        target = speed
        let parts = Array(route.dropFirst().dropLast())
        solution = speed == nil ? [] : parts
        supply = parts.map(\.teeth) + extras
    }
    static let levels = [
        Challenge("42638",">>>>",10,0.5),
        Challenge("8384",">>>",10,-2,[16]),
        Challenge("63634",">>>>",10,1.5,[8]),
        Challenge("322643",">>>>>",10,-1,[12]),
        Challenge("64338",">>>>",10,0.75,[8,16]),
        Challenge("4243224",">>>>>>",10,1,[24]),
        Challenge("33686",">d>>",5,0.5,[16]),
        Challenge("364633",">>u>>",15,-1,[8]),
        Challenge("66383",">d>>",5,2,[12,16]),
        Challenge("3462638",">d>>u>",6,0.375,[12]),
        Challenge("343448",">>=>>",10,0.5),
        Challenge("624844",">>=>>",10,3,[12]),
        Challenge("332368",">=>>>",10,0.25,[24]),
        Challenge("3446233",">>=>>>",10,-1.5,[16]),
        Challenge("3823644",">d>=>>",6,-1.5,[12]),
        Challenge("6243266",">>=u>>",14,-0.75,[8,16]),
        Challenge("42384324",">>=>=>>",10,-2,[16]),
        Challenge("42482244",">>=>>=>",10,-4,[12]),
        Challenge("844342344",">u=>d=>>",14,2.25,[24]),
        Challenge("4438342324",">>=d>>=u>",6,-4,[12,24]),
        Challenge("42638",">>>>",10,nil)
    ]
    static let free = levels.count - 1
    func left(_ teeth: Int, _ parts: [Wheel]) -> Int {
        if target == nil { return Int.max }
        return supply.filter { $0 == teeth }.count - parts.filter { $0.teeth == teeth }.count
    }
    func accepts(_ parts: [Wheel]) -> Bool {
        // Each deck has at most one shaft per four-by-four square's inscribed disk.
        guard parts.count <= 2*47*21 else { return false }
        var used = [Wheel]()
        for w in parts {
            guard left(w.teeth,used) > 0 && w.fits(fixed + used) else { return false }
            used.append(w)
        }
        return true
    }
    func solved(_ parts: [Wheel]) -> Bool {
        guard let target else { return false }
        let drive = Drive(fixed + parts)
        return drive.jam.isEmpty && abs(drive.speed(output) - target) < 1e-8
    }
}

struct Drive {
    private var rates = [Wheel:Double]()
    private var phases = [Wheel:Double]()
    private var rockSign = [Wheel:Double]()
    private(set) var jam = Set<Wheel>()
    private(set) var peak = 1.0
    init(_ wheels: [Wheel]) {
        let valid = wheels.filter(\.valid)
        // Traverse even disconnected assemblies, which can jam before reaching the motor.
        for root in valid where rates[root] == nil {
            var group = [root], index = 0, conflict = false
            rates[root] = 1
            phases[root] = 0
            while index < group.count {
                let a = group[index]
                index += 1
                let speed = rates[a] ?? 0
                for b in valid where a.touches(b) || a.shares(b) {
                    let ratio = Double(a.teeth) / Double(b.teeth)
                    let next = a.shares(b) ? speed : -speed * ratio
                    if let seen = rates[b] {
                        if abs(seen - next) > 1e-9 * max(abs(seen),abs(next)) { conflict = true }
                    } else {
                        rates[b] = next
                        let line = atan2(Double(b.y-a.y),Double(b.x-a.x))
                        let angle = phases[a] ?? 0
                        phases[b] = a.shares(b) ? angle :
                            (line + .pi / Double(b.teeth) + (line-angle)*ratio).truncatingRemainder(dividingBy: 2 * .pi)
                        group.append(b)
                    }
                }
            }
            if conflict { jam.formUnion(group) }
            for wheel in group {
                if conflict { rockSign[wheel] = (rates[wheel] ?? 0) < 0 ? -1 : 1 }
                if conflict || root != wheels.first { rates[wheel] = 0 }
                peak = max(peak,abs(rates[wheel] ?? 0))
            }
        }
    }
    func speed(_ w: Wheel) -> Double { rates[w] ?? 0 }
    func angle(_ w: Wheel, _ time: Double) -> Double {
        let omega = min(0.54, 1.65 / peak)
        return (phases[w] ?? 0) + time * omega * speed(w)
    }
    // A locked shaft has zero transmission speed. The rocking is visual only.
    func hasMotion(_ motor: Wheel) -> Bool { !jam.isEmpty || speed(motor) != 0 }
    func pose(_ w: Wheel, at center: CGPoint, time: Double) -> (center: CGPoint, angle: Double) {
        let rotation = angle(w,time)
        guard let sign = rockSign[w] else { return (center,rotation) }
        let wave = sin(time * 5 * .pi)
        let offset = CGPoint(x:center.x + 1.55*wave, y:center.y + 0.65*wave)
        return (offset,rotation + sign * wave * (.pi / 40))
    }
    static func multiple(_ value: Double) -> String {
        let v = abs(value)
        guard v.isFinite, v > 0 else { return "Stopped" }
        if v < 0.005 { return "<0.01×" }
        if v >= 10000 { return String(format:"%.2g×",v) }
        let num = (v * 100).rounded() / 100
        return String(format:num == num.rounded() ? "%.0f×" : (num * 10).rounded() == num * 10 ? "%.1f×" : "%.2f×",num)
    }
    static func description(_ speed: Double) -> String {
        speed == 0 ? "Stopped" : (speed > 0 ? "Clockwise" : "Counterclockwise") + " · " + multiple(speed)
    }
}

struct Workshop: Codable, Equatable {
    var level = 0
    var boards: [Int:[Wheel]] = [:]
    var completed: Set<Int> = []
    var previous: [Int:[Wheel]] = [:]
    var version = 2
    var kit: Challenge { Challenge.levels[level] }
    var parts: [Wheel] { boards[level] ?? [] }
    var title: String { level == Challenge.free ? "Free build" : "Level \(level+1)" }
    var wheels: [Wheel] { kit.fixed + parts }
    @discardableResult mutating func change(_ next: [Wheel]) -> Bool {
        guard parts != next, kit.accepts(next) else { return false }
        previous[level] = parts
        boards[level] = next
        if kit.solved(next) { completed.insert(level) }
        return true
    }
    mutating func undo() {
        if let last = previous.removeValue(forKey:level) { boards[level] = last }
    }
    mutating func go(_ index: Int) {
        if Challenge.levels.indices.contains(index) { level = index }
    }
    func encoded() throws -> String {
        String(decoding:try JSONEncoder().encode(self),as:UTF8.self)
    }
    enum Failure: Error { case invalid }
    private struct Archive: Decodable {
        let level: Int?
        let boards: [Int:[Wheel]]?
        let parts: [Wheel]?
        let completed: Set<Int>?
        let previous: [Int:[Wheel]]?
        let version: Int?
    }
    static func read(_ raw: String?) throws -> Self {
        guard let raw else { return Self() }
        let a = try JSONDecoder().decode(Archive.self,from:Data(raw.utf8))
        let level = a.level ?? 0
        guard (1...2).contains(a.version ?? 1), Challenge.levels.indices.contains(level),
              a.boards != nil || a.parts != nil else { throw Failure.invalid }
        var s = Self(level:level,boards:a.boards ?? [level:a.parts ?? []],
                     completed:a.completed ?? [],previous:a.previous ?? [:])
        for collection in [s.boards,s.previous] {
            for (i,parts) in collection {
                guard Challenge.levels.indices.contains(i), Challenge.levels[i].accepts(parts) else { throw Failure.invalid }
            }
        }
        s.completed = s.completed.filter { (0..<Challenge.free).contains($0) }
        for (i,parts) in s.boards where Challenge.levels[i].solved(parts) { s.completed.insert(i) }
        return s
    }
}
