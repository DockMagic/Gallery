import Foundation

struct Opening: Codable, Identifiable, Equatable {
    var id = UUID()
    var isDoor: Bool
    var width = ""
    var height = ""
    var label: String { isDoor ? "Door" : "Window" }
}

struct Tin: Codable, Identifiable, Equatable {
    var id = UUID()
    var size: String
}

struct Room: Identifiable, Codable, Equatable {
    var id = UUID()
    var name = ""
    var length = ""
    var width = ""
    var height = ""
    var ceiling = false
    var openings: [Opening] = []
    var coats = "2"
    var coverage = "10"
    var spare = "5"
    var tins = ["1","2.5","5"].map { Tin(size: $0) }
    var colour = ""
    var code = ""
    var shade = "#A2AEAC"
    var savedWalls: String?
    var hexDraft: String?
    var customWalls: String?
    var ceilingArea: String?
    var modified: Date?

    var title: String {
        let trimmed = name.clean
        return trimmed.isEmpty ? "New room" : trimmed
    }

    var paint: UInt32 {
        PaintMath.rgb(shade) ?? 0xA2AEAC
    }

    var enteredOpenings: [Opening] {
        openings.filter { !$0.width.clean.isEmpty || !$0.height.clean.isEmpty }
    }
    var enteredTins: [Tin] { tins.filter { !$0.size.clean.isEmpty } }

    var rectangleWalls: String {
        [length, width, length, width].joined(separator: " ").clean
    }

    mutating func toggleWallMode() {
        customWalls = customWalls == nil ? (savedWalls ?? rectangleWalls) : nil
    }

    mutating func editWallList(_ text: String) {
        guard customWalls != nil else { return }
        customWalls = text
        savedWalls = text
    }
}

extension String {
    var clean: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}

struct Pack: Equatable {
    let ml: Int
    let count: Int
    var size: String { PaintMath.format(ml, scale: 1000) + " L" }
    var title: String { "\(count) × " + size }
}

struct Quote: Equatable {
    let areaMM: Int
    let neededML: Int
    let mix: [Pack]
    var bought: Int { mix.reduce(0) { $0 + $1.count * $1.ml } }
    var count: Int { mix.reduce(0) { $0 + $1.count } }
    // Show a representative of each size first, then additional tins.
    var visibleTins: [Int] {
        var visible = mix.prefix(3).map(\.ml)
        for group in mix where visible.count < 3 {
            visible += Array(repeating: group.ml, count:min(3-visible.count,max(0,group.count-1)))
        }
        return visible.sorted(by: >)
    }
    var countLabel: String { count == 1 ? "1 tin" : "\(count) tins" }
    var litres: String { PaintMath.volume(neededML) }
    var area: String {
        let rounded = (areaMM + 5000) / 10000
        return (rounded == 0 ? "<0.01" : PaintMath.format(rounded, scale: 100)) + " m²"
    }
}

struct InputIssue: Error, Equatable {
    let message: String
    let needsMeasurements: Bool
    init(_ message: String, needsMeasurements: Bool = false) {
        self.message = message
        self.needsMeasurements = needsMeasurements
    }
}

struct PaintNeeds: Equatable {
    let areaMM: Int
    let neededML: Int
    let sizes: [Int]

    func quote() -> Quote {
        Quote(areaMM: areaMM, neededML: neededML, mix: PaintMath.mix(neededML, sizes))
    }
}

enum PaintMath {
    static func rgb(_ input: String) -> UInt32? {
        let s = input.clean
        guard s.count == 7, s.first == "#", s.dropFirst().allSatisfy({ $0.isHexDigit }) else { return nil }
        return UInt32(s.dropFirst(), radix: 16)
    }
    static func format(_ n: Int, scale: Int) -> String {
        var fraction = String(scale + n % scale).dropFirst()
        while fraction.last == "0" { fraction = fraction.dropLast() }
        return String(n / scale) + (fraction.isEmpty ? "" : "." + fraction)
    }
    static func volume(_ ml: Int) -> String {
        if ml > 0 && ml < 10 { return "<0.01 L" }
        return format((ml + 5) / 10, scale: 100) + " L"
    }

    // Fixed-point input. Either decimal key works, and grouping is never inferred.
    static func number(_ raw: String) -> Int? {
        let value = raw.clean.replacingOccurrences(of: ",", with: ".")
        let parts = value.split(separator: ".", omittingEmptySubsequences: false)
        guard value.utf8.count <= 24, (1...2).contains(parts.count),
              parts.allSatisfy({ $0.utf8.allSatisfy { (48...57).contains($0) } }),
              parts.last?.isEmpty == false,
              let whole = Int(parts[0].isEmpty ? "0" : String(parts[0])), whole <= 100000 else { return nil }
        var decimals = parts.count == 2 ? String(parts[1]) : ""
        while decimals.last == "0" { decimals.removeLast() }
        guard decimals.count <= 3, let part = Int((decimals + "000").prefix(3)) else { return nil }
        return whole * 1000 + part
    }

    static func read(_ raw: String, _ bounds: ClosedRange<Int>, _ message: String) throws -> Int {
        guard let n = number(raw), bounds.contains(n) else { throw InputIssue(message) }
        return n
    }
    static func quote(_ r: Room) throws -> Quote {
        try requirements(r).quote()
    }

    static func requirements(_ r: Room) throws -> PaintNeeds {
        let wallHint = "Enter each wall length from 0.01 to 100 m."
        var perimeter: Int?
        var top = 0
        if let walls = r.customWalls {
            let pieces = walls.split { $0.isWhitespace || $0 == ";" }
            if !walls.clean.isEmpty {
                guard (3...50).contains(pieces.count) else {
                    throw InputIssue("Enter 3 to 50 wall lengths with spaces between them.")
                }
                perimeter = try pieces.reduce(0) { try $0 + read(String($1), 10...100000, wallHint) }
            }
            if r.ceiling && (perimeter != nil || !(r.ceilingArea ?? "").clean.isEmpty) {
                top = try read(r.ceilingArea ?? "", 1...10000000, "Enter a ceiling area above zero and up to 10,000 m².") * 1000
            }
        } else {
            let a = r.length.clean.isEmpty ? nil : try read(r.length, 10...100000, "Enter a length from 0.01 to 100 m.")
            let b = r.width.clean.isEmpty ? nil : try read(r.width, 10...100000, "Enter a width from 0.01 to 100 m.")
            if let a, let b {
                perimeter = 2 * (a+b)
                if r.ceiling { top = a*b }
            }
        }
        let h = r.height.clean.isEmpty ? nil : try read(r.height, 10...30000, "Enter a height from 0.01 to 30 m.")
        var deductions = 0
        for o in r.enteredOpenings {
            let w = try read(o.width, 1...100000, "Enter a \(o.label.lowercased()) width above zero and up to 100 m.")
            let oh = try read(o.height, 1...(h ?? 30000), "Enter a positive \(o.label.lowercased()) height within the wall height.")
            deductions += w*oh
        }
        let layers = try read(r.coats, 1000...10000, "Choose 1 to 10 coats.")
        guard layers % 1000 == 0 else { throw InputIssue("Use a whole number of coats.") }
        let rate = try read(r.coverage, 100...100000, "Enter coverage from 0.1 to 100 m²/L.")
        let spare = try read(r.spare, 0...100000, "Enter a spare from 0 to 100%.")
        let tins = r.enteredTins
        guard !tins.isEmpty else { throw InputIssue("Add a tin size to find a mix.") }
        guard tins.count <= 24 else { throw InputIssue("Use up to 24 tin sizes.") }
        let sizes = try tins.map { try read($0.size, 10...100000, "Enter tin sizes from 0.01 to 100 L, up to 3 decimals.") }
        guard Set(sizes).count == sizes.count else { throw InputIssue("Remove the duplicate tin size.") }
        guard let perimeter, let h else {
            let prompt = r.customWalls == nil ? "Enter the room’s length, width and height." : "Enter the wall lengths and height."
            throw InputIssue(prompt, needsMeasurements: true)
        }
        let wall = perimeter*h - deductions
        guard wall >= 0 else { throw InputIssue("Doors and windows exceed the wall area.") }
        let area = wall + top
        guard area > 0 else { throw InputIssue("There’s no surface left to paint. Check the openings.") }
        // mm² × coats × (1 + spare / 100) ÷ (m²/L × 1000) gives ml.
        let numerator = area * (layers / 1000) * (100000 + spare)
        let divisor = rate * 100000
        let ml = (numerator + divisor - 1) / divisor
        guard ml <= 1000000 else { throw InputIssue("Over 1,000 L. Check the units or split the room into sections.") }
        return PaintNeeds(areaMM: area, neededML: ml, sizes: sizes)
    }

    // All possible purchases are multiples of the gcd. A purchase of just the
    // smallest tin gives a finite upper bound even when no exact mix exists.
    static func mix(_ ml: Int, _ sizes: [Int]) -> [Pack] {
        guard (1...1000000).contains(ml), let small = sizes.min(), small > 0,
              sizes.allSatisfy({ $0 <= 100000 }) else { return [] }
        let unit = sizes.reduce(small) { first, second in
            var a = first, b = second
            while b > 0 { (a,b) = (b,a%b) }
            return a
        }
        let coins = sizes.sorted(by: >).map { $0 / unit }
        let goal = (ml+unit-1)/unit
        let end = (ml+small-1)/small * (small/unit)
        var fewest = Array(repeating: end+1, count: end+1)
        fewest[0] = 0
        for n in 1...end {
            for c in coins where c <= n {
                fewest[n] = min(fewest[n], fewest[n-c]+1)
            }
            if n >= goal && fewest[n] <= end {
                var left = n
                var result: [Pack] = []
                for c in coins {
                    var count = 0
                    while left >= c && fewest[left] == fewest[left-c]+1 {
                        count += 1
                        left -= c
                    }
                    if count > 0 { result.append(Pack(ml: c*unit, count: count)) }
                }
                return result
            }
        }
        return []
    }
}
