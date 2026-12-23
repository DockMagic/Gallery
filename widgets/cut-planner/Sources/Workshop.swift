import Foundation

// 8,000 ticks per unit represents thousandths and common inch fractions exactly.
enum Measure {
    static let scale = 8000
    static func digits(_ s: String) -> Int? {
        guard !s.isEmpty, s.utf8.allSatisfy({ (48...57).contains($0) }) else { return nil }
        return Int(s)
    }
    static func read(_ raw: String, zero: Bool = false, comma: Bool = Locale.current.decimalSeparator == ",") -> Int? {
        let s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard s.utf8.count <= 32 else { return nil }
        let ticks: Int
        if s.contains("/") {
            let terms = s.split(separator: " ").map(String.init)
            guard (1...2).contains(terms.count), let fraction = terms.last,
                  let whole = digits(terms.count == 2 ? terms[0] : "0"), whole <= 1_000_000 else { return nil }
            let pair = fraction.components(separatedBy: "/")
            guard pair.count == 2, let a = digits(pair[0]), let b = digits(pair[1]),
                  b > 0, b <= 64, scale % b == 0, a <= 64_000_000 else { return nil }
            ticks = whole * scale + a * scale / b
        } else {
            // Also accept an unambiguous decimal point on a comma-decimal Mac.
            let pair = s.components(separatedBy: ".")
            let usePoint = comma && !s.contains(",") && pair.count == 2
                && (pair[0].isEmpty || pair[0] == "0" || pair[1].count != 3)
            let decimalComma = comma && !usePoint
            let split = s.components(separatedBy: decimalComma ? "," : ".")
            guard split.count <= 2 else { return nil }
            let groups = split[0].components(separatedBy: decimalComma ? "." : ",")
            if groups.count > 1 {
                guard (1...3).contains(groups[0].count), groups[0].first != "0",
                      groups.dropFirst().allSatisfy({ $0.count == 3 }) else { return nil }
            }
            let integer = groups.joined()
            guard let whole = digits(integer.isEmpty ? "0" : integer), whole <= 1_000_000 else { return nil }
            let tail = split.count == 2 ? split[1] : ""
            guard !integer.isEmpty || !tail.isEmpty, tail.count <= 3,
                  let milli = digits(tail + String(repeating: "0", count: 3 - tail.count)) else { return nil }
            ticks = whole * scale + milli * 8
        }
        return ((zero ? 0 : 1)...1_000_000 * scale).contains(ticks) ? ticks : nil
    }
    static func show(_ ticks: Int, comma: Bool = Locale.current.decimalSeparator == ",") -> String {
        var part = String(1_000_000 + ticks % scale * 125).dropFirst()
        while part.last == "0" { part = part.dropLast() }
        return String(ticks / scale) + (part.isEmpty ? "" : (comma ? "," : ".") + part)
    }
}

struct Part: Codable, Identifiable, Equatable {
    var id = UUID()
    var name = ""
    var length = ""
    var width = ""
    var quantity = "1"
    var grain = false
    var checked: Set<Int>? = nil
    var markedSize: [Int]? = nil
    var copies: Int? { Measure.digits(quantity.trimmingCharacters(in:.whitespacesAndNewlines)) }
    func label(_ index: Int) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Part \(index + 1)" : trimmed
    }
    func isCut(_ copy: Int, comma: Bool) -> Bool {
        guard checked?.contains(copy) == true else { return false }
        return markedSize == [Measure.read(length, comma: comma) ?? 0, Measure.read(width, comma: comma) ?? 0, grain ? 1 : 0]
    }
    mutating func toggle(_ copy: Int, comma: Bool) {
        let size = [Measure.read(length, comma: comma) ?? 0, Measure.read(width, comma: comma) ?? 0, grain ? 1 : 0]
        var cuts = size == markedSize ? checked ?? [] : []
        if cuts.remove(copy) == nil { cuts.insert(copy) }
        markedSize = size
        checked = cuts
    }
}
struct Job: Codable, Equatable {
    var length = ""
    var width = ""
    var blade = "0"
    var parts: [Part] = []
    var modified: Date?
    var decimalComma: Bool? = Locale.current.decimalSeparator == ","
    var version: Int? = 1
    var comma: Bool { decimalComma ?? (Locale.current.decimalSeparator == ",") }
    static let maxParts = 150, maxPieces = 1000
    static func restore(_ text: String) throws -> Job {
        let job = try JSONDecoder().decode(Job.self, from: Data(text.utf8))
        guard (job.version ?? 0) <= 1, Set(job.parts.map(\.id)).count == job.parts.count else {
            throw CocoaError(.fileReadCorruptFile)
        }
        return job
    }
    func encoded() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count < 500_000 else { throw CocoaError(.fileWriteOutOfSpace) }
        return String(decoding: data, as: UTF8.self)
    }
    func measure(_ s: String, zero: Bool = false) -> Int? { Measure.read(s, zero: zero, comma: comma) }
    func show(_ t: Int) -> String { Measure.show(t, comma: comma) }

    var csv: String {
        func quote(_ s: String) -> String {
            let clean = s.trimmingCharacters(in: .whitespacesAndNewlines)
            let safe = clean.first.map { "=+-@".contains($0) } == true ? "'" + s : s
            return "\"" + safe.replacingOccurrences(of: "\"", with: "\"\"") + "\""
        }
        var lines = ["Part,Length,Width,Quantity,Grain locked,Cut,Sheet length,Sheet width,Blade width,Status"]
        let plan = LayoutPlan(self)
        for (i,p) in parts.enumerated() {
            let count = p.checked?.filter { $0 >= 0 && $0 < (p.copies ?? 0) && p.isCut($0, comma: comma) }.count ?? 0
            let values = [p.label(i),p.length,p.width,p.quantity,p.grain ? "Yes" : "No",String(count),length,width,blade,plan.issues[i] ?? "Planned"]
            lines.append(values.map(quote).joined(separator: ","))
        }
        return lines.joined(separator: "\r\n") + "\r\n"
    }
}

struct BoardRect: Equatable {
    let x, y, w, h: Int
    var area: Double { Double(w) * Double(h) }
    // Each split cuts across an entire remaining rectangle. A final trim
    // narrower than the blade leaves no usable strip.
    func split(_ a: Int, _ b: Int, _ kerf: Int, vertical: Bool) -> [BoardRect] {
        var rest: [BoardRect] = []
        if w - a > kerf {
            rest.append(BoardRect(x:x+a+kerf,y:y,w:w-a-kerf,h:vertical ? h : b))
        }
        if h - b > kerf {
            rest.append(BoardRect(x:x,y:y+b+kerf,w:vertical ? a : w,h:h-b-kerf))
        }
        return rest
    }
}
struct Piece: Identifiable {
    let row, copy: Int
    let rect: BoardRect
    let turned: Bool
    var id: Int { row * Job.maxPieces + copy }
}
struct Sheet {
    // New for each packing pass and page, stable across checklist edits.
    let drawingID = UUID()
    var pieces = [Piece]()
    var free: [BoardRect]
}
struct LayoutPlan {
    var sheets = [Sheet]()
    var issues = [Int:String]()
    var stock: BoardRect?
    var stockIssue: String?
    var kerf = 0
    var count = 0
    var waste: Double? {
        guard let stock, !sheets.isEmpty else { return nil }
        let used = sheets.reduce(0.0) { $0 + $1.pieces.reduce(0.0) { $0 + $1.rect.area } }
        return max(0,100 * (1 - used / (stock.area * Double(sheets.count))))
    }
    var percent: String {
        guard let waste else { return "—" }
        let tenths = Int((waste * 10).rounded())
        return (tenths % 10 == 0 ? String(tenths / 10) : String(format:"%.1f",Double(tenths)/10)) + "%"
    }
    init(_ job: Job) {
        guard let w = job.measure(job.length), let h = job.measure(job.width),
              let k = job.measure(job.blade, zero:true), k < max(w,h) else {
            stockIssue = job.length.isEmpty || job.width.isEmpty ? "Enter sheet length and width" : "Check sheet size and blade width"
            for i in job.parts.indices { issues[i] = "Check stock" }
            return
        }
        let board = BoardRect(x:0,y:0,w:w,h:h)
        stock = board
        kerf = k
        var order = [Piece]()
        for (i,p) in job.parts.enumerated() {
            guard let a = job.measure(p.length), let b = job.measure(p.width) else {
                issues[i] = "Check size"
                continue
            }
            guard let qty = p.copies, qty > 0 else {
                issues[i] = "Check quantity"
                continue
            }
            guard a <= w && b <= h || (!p.grain && b <= w && a <= h) else {
                issues[i] = p.grain && b <= w && a <= h ? "Grain blocks fit" : "Too large"
                continue
            }
            guard qty <= Job.maxPieces - order.count else {
                issues[i] = "1,000 piece limit"
                continue
            }
            let size = BoardRect(x:0,y:0,w:a,h:b)
            for j in 0..<qty { order.append(Piece(row:i,copy:j,rect:size,turned:false)) }
        }
        order.sort { $0.rect.area > $1.rect.area }
        count = order.count
        guard count > 0 else { return }
        let lowerBound = order.reduce(0.0) { $0 + $1.rect.area } / board.area
        for strategy in 0..<4 {
            let candidate = Self.pack(order, board, k, job, strategy)
            if sheets.isEmpty || candidate.count < sheets.count { sheets = candidate }
            if Double(sheets.count - 1) < lowerBound { break }
        }
    }

    private static func pack(_ order:[Piece], _ board:BoardRect, _ k:Int, _ job:Job, _ strategy:Int) -> [Sheet] {
        var result = [Sheet]()
        for part in order {
            var best: (sheet:Int, index:Int, a:Int, b:Int, rotated:Bool, vertical:Bool)?
            var bestScore = (Double.infinity, Int.max, Double.infinity)
            let rotate = !job.parts[part.row].grain && part.rect.w != part.rect.h
            for s in 0...result.count {
                if s == result.count && best != nil { break }
                let spaces = s == result.count ? [board] : result[s].free
                for (i,f) in spaces.enumerated() {
                    for turn in 0...(rotate ? 1 : 0) {
                        let a = turn == 0 ? part.rect.w : part.rect.h
                        let b = turn == 0 ? part.rect.h : part.rect.w
                        let dx = f.w - a, dy = f.h - b
                        guard min(dx,dy) >= 0 else { continue }
                        let right = Double(max(0, dx-k)) * Double(f.h)
                        let bottom = Double(max(0,dy-k)) * Double(f.w)
                        let vertical: Bool
                        switch strategy {
                        case 1: vertical = dx < dy
                        case 2: vertical = true
                        case 3: vertical = false
                        default: vertical = right >= bottom
                        }
                        let score = (strategy == 1 ? Double(s) : f.area,
                                     min(dx,dy), -(vertical ? right : bottom))
                        if score < bestScore {
                            bestScore = score
                            best = (s,i,a,b,turn == 1,vertical)
                        }
                    }
                }
            }
            guard let pick = best else { continue }
            let s = pick.sheet
            if s == result.count { result.append(Sheet(free:[board])) }
            let f = result[s].free.remove(at:pick.index)
            let placed = BoardRect(x:f.x,y:f.y,w:pick.a,h:pick.b)
            result[s].pieces.append(Piece(row:part.row, copy:part.copy, rect:placed, turned:pick.rotated))
            result[s].free += f.split(pick.a,pick.b,k,vertical:pick.vertical)
        }
        return result
    }
}
