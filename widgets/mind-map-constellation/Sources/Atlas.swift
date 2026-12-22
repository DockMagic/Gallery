import SwiftUI
import DockMagicKit
import Combine

extension CGPoint {
    static func + (p: CGPoint, q: CGPoint) -> CGPoint { CGPoint(x: p.x + q.x, y: p.y + q.y) }
    static func - (p: CGPoint, q: CGPoint) -> CGPoint { CGPoint(x: p.x - q.x, y: p.y - q.y) }
    static func * (p: CGPoint, s: CGFloat) -> CGPoint { CGPoint(x: p.x * s, y: p.y * s) }
    var length: CGFloat { hypot(x,y) }
}

enum Mark: String, Codable, CaseIterable {
    case star, leaf, flower, drop, heart, bolt, moon, flag
    var icon: String {
        switch self {
        case .star: return "sparkle"
        case .leaf: return "leaf.fill"
        case .flower: return "camera.macro"
        case .drop: return "drop.fill"
        case .heart: return "heart.fill"
        case .bolt: return "bolt.fill"
        case .moon: return "moon.fill"
        case .flag: return "flag.fill"
        }
    }
    var color: Color {
        switch self {
        case .star: return gold
        case .leaf: return Color(red: 0.44, green: 0.94, blue: 0.76)
        case .flower: return Color(red: 1, green: 0.56, blue: 0.73)
        case .drop: return Color(red: 0.42, green: 0.82, blue: 1)
        case .heart: return Color(red: 1, green: 0.65, blue: 0.39)
        case .bolt: return Color(red: 1, green: 0.90, blue: 0.35)
        case .moon: return Color(red: 0.76, green: 0.65, blue: 1)
        case .flag: return Color(red: 1, green: 0.44, blue: 0.39)
        }
    }
}

struct Idea: Identifiable, Codable, Equatable {
    var id: Int
    var parent: Int?
    var text: String
    var point: CGPoint
    var mark: Mark?
    var folded = false

    var title: String { text.trimmingCharacters(in: .whitespacesAndNewlines) }
    var label: String { title.isEmpty ? (id == 0 ? "Start with an idea" : "New idea") : title }
    var radius: CGFloat { id == 0 ? 26 : parent == 0 || mark != nil ? 16 : 9 }
    var font: Font {
        if id == 0 { return .system(size: 21, weight: .semibold, design: .serif) }
        return .system(size: radius == 16 ? 15 : 13, weight: radius == 16 ? .semibold : .medium)
    }
    var labelSize: CGSize {
        let base = NSFont.systemFont(ofSize: id == 0 ? 21 : radius == 16 ? 15 : 13, weight: .semibold)
        let f = id == 0 ? (base.fontDescriptor.withDesign(.serif).flatMap { NSFont(descriptor:$0,size:21) } ?? base) : base
        let attributes: [NSAttributedString.Key:Any] = [.font:f]
        let measured = (label as NSString).size(withAttributes: attributes).width
        let width = min(id == 0 ? 208 : 155, ceil(measured * 1.06) + 14)
        let rect = (label as NSString).boundingRect(with: CGSize(width:width-13,height:1000),
                         options:[.usesLineFragmentOrigin,.usesFontLeading], attributes:attributes)
        return CGSize(width:width,height:ceil(rect.height)+6)
    }
    var bounds: CGRect {
        let size = labelSize
        let half = max(size.width / 2, radius + (folded ? 22 : 5))
        return CGRect(x: point.x-half, y: point.y-radius-6, width: half*2, height: radius*2+size.height+14)
    }
}

struct SkyMap: Identifiable, Codable, Equatable {
    var id = UUID()
    var stars = [Idea(id: 0, parent: nil, text: "", point: .zero)]
    var selection = 0
    var nextID = 1
    var title: String { stars[0].title.isEmpty ? "Untitled map" : stars[0].title }
    func star(_ id: Int) -> Idea { stars.first { $0.id == id } ?? stars[0] }
    var current: Idea { star(selection) }
    func children(_ id: Int) -> [Idea] { stars.filter { $0.parent == id } }

    // Parents always precede their children, even after inserting siblings.
    func branch(_ id: Int) -> Set<Int> {
        var result: Set<Int> = [id]
        for s in stars where result.contains(s.parent ?? -1) { result.insert(s.id) }
        return result
    }
    var visible: [Idea] {
        var hidden = Set<Int>()
        return stars.filter { s in
            let skip = hidden.contains(s.parent ?? -1)
            if skip || s.folded { hidden.insert(s.id) }
            return !skip
        }
    }
    var colors: [Int:Mark] {
        var marks = [Int:Mark]()
        for s in stars { marks[s.id] = s.mark ?? marks[s.parent ?? -1] ?? .star }
        return marks
    }
    var outline: String {
        let groups = Dictionary(grouping: stars, by: { $0.parent ?? -1 })
        var lines = [String]()
        var stack = [(stars[0],0)]
        while let (s,depth) = stack.popLast() {
            lines.append(String(repeating: "  ", count: depth) + (s.title.isEmpty ? "Untitled idea" : s.title))
            for child in (groups[s.id] ?? []).reversed() { stack.append((child, depth+1)) }
        }
        return lines.joined(separator: "\n")
    }

    mutating func update(_ change: (inout Idea) -> Void) {
        guard let i = stars.firstIndex(where: { $0.id == selection }) else { return }
        change(&stars[i])
    }
    mutating func rename(_ value: String) {
        let single = value.components(separatedBy: .newlines).joined(separator: " ").replacingOccurrences(of: "\t", with: " ")
        update { $0.text = String(single.prefix(80)) }
        makeRoom()
    }
    // When a label grows into a neighbour, move only the overlapping stars.
    mutating func makeRoom() {
        let box = current.bounds.insetBy(dx:-3,dy:-3)
        let conflicts = stars.filter { $0.id != selection && $0.bounds.intersects(box) }
        guard !conflicts.isEmpty else { return }
        if selection != 0 {
            let d = clearOffset(for:[current],near:.zero,avoiding:stars.filter { $0.id != selection })
            update { $0.point = $0.point + d }
        } else {
            for other in conflicts {
                let d = clearOffset(for:[other],near:.zero,avoiding:stars.filter { $0.id != other.id })
                if let i = stars.firstIndex(where: { $0.id == other.id }) {
                    stars[i].point = other.point + d
                }
            }
        }
    }
    mutating func fold() {
        guard !children(selection).isEmpty else { return }
        update { $0.folded.toggle() }
        makeRoom()
    }
    mutating func remove() {
        guard let parent = current.parent else { return }
        let removed = branch(selection)
        stars.removeAll { removed.contains($0.id) }
        selection = parent
        if children(parent).isEmpty { update { $0.folded = false } }
    }
    mutating func move(_ by: CGPoint) {
        let moving = branch(selection)
        for i in stars.indices where moving.contains(stars[i].id) {
            stars[i].point = stars[i].point + by
        }
    }

    // Search around a drop or an insertion until the whole branch fits.
    func clearOffset(for moving: [Idea], near delta: CGPoint, avoiding fixed: [Idea]) -> CGPoint {
        let obstacles = fixed.map { $0.bounds.insetBy(dx: -10, dy: -8) }
        let boxes = moving.map(\.bounds)
        func fits(_ d: CGPoint) -> Bool {
            !boxes.contains { box in
                let dest = box.offsetBy(dx: d.x, dy: d.y)
                return obstacles.contains { $0.intersects(dest) }
            }
        }
        if fits(delta) { return delta }
        for ring in 1...80 {
            for i in 0..<16 {
                let a = Double(i) * .pi / 8
                let d = delta + CGPoint(x: cos(a), y: sin(a)) * CGFloat(ring * 14)
                if fits(d) { return d }
            }
        }
        return delta
    }
    func safeMove(_ delta: CGPoint) -> CGPoint {
        let moving = branch(selection)
        return clearOffset(for: stars.filter { moving.contains($0.id) }, near: delta,
                           avoiding: stars.filter { !moving.contains($0.id) })
    }
    mutating func add(child: Bool) {
        guard !current.title.isEmpty else { return }
        let parent = child ? selection : (current.parent ?? 0)
        selection = parent
        update { $0.folded = false }
        let p = current.point
        let v = p - stars[0].point
        let count = children(parent).count
        let first: CGFloat = parent == 0 ? -0.65 + CGFloat(count) * 2.40 : atan2(v.y, v.x)
        let angles: [CGFloat] = [0.0, 0.79, -0.79, 1.57, -1.57, 2.36, -2.36, .pi]
        var item = Idea(id: nextID, parent: parent, text: "", point: p)
        var best = CGFloat.infinity
        var chosen = p
        let obstacles = stars.map { $0.bounds.insetBy(dx: -13, dy: -11) }
        for offset in angles {
            let angle = first + offset
            let r: CGFloat = parent == 0 ? 175 : 126
            let candidate = p + CGPoint(x: r*cos(angle), y: r*0.82*sin(angle))
            item.point = candidate
            let rect = item.bounds
            if obstacles.contains(where: { $0.intersects(rect) }) { continue }
            let xCost = max(0, abs(candidate.x)-250)
            let yCost = max(0, abs(candidate.y)-145)
            let score: CGFloat = abs(offset)*18 + xCost + yCost*2
            if score < best { best = score; chosen = candidate }
        }
        item.point = best.isFinite ? chosen : p + clearOffset(for: [Idea(id: nextID, parent: parent, text: "", point:p)], near: .zero, avoiding: stars)
        stars.append(item)
        selection = nextID
        nextID += 1
    }

    static var example: SkyMap {
        var m = SkyMap()
        m.rename("Garden")
        func put(_ text: String, _ parent: Int, _ x: CGFloat, _ y: CGFloat, _ mark: Mark? = nil) {
            m.stars.append(Idea(id:m.nextID, parent:parent, text:text, point:CGPoint(x:x,y:y), mark:mark))
            m.nextID += 1
        }
        put("Herbs",0,-133,-85,.leaf)
        put("Flowers",0,122,-78,.flower)
        put("Water",0,-125,79,.drop)
        put("Wildlife",0,139,68,.heart)
        put("Basil",1,-244,-139)
        put("Thyme",1,-263,-35)
        put("Mint",1,-60,-161)
        put("Poppies",2,62,-156)
        put("Cosmos",2,241,-130)
        put("Drip line",3,-255,55)
        put("Rain tank",3,-203,143)
        put("Birdbath",4,252,12)
        put("Bee hotel",4,237,120)
        put("Pond",4,72,145)
        return m
    }
}

struct Atlas: Codable, Equatable {
    var maps = [SkyMap()]
    var index = 0
    var map: SkyMap {
        get { maps[index] }
        set { maps[index] = newValue }
    }
    mutating func create() {
        if let blank = maps.firstIndex(where: { $0.stars.count == 1 && $0.stars[0].title.isEmpty }) {
            index = blank
        } else {
            maps.append(SkyMap())
            index = maps.count-1
        }
    }
    mutating func deleteMap() {
        maps.remove(at:index)
        if maps.isEmpty { maps.append(SkyMap()) }
        index = min(index,maps.count-1)
    }
    static func decode(_ data: Data) throws -> Atlas {
        let result = try JSONDecoder().decode(Atlas.self, from:data)
        guard result.maps.indices.contains(result.index) else { throw CocoaError(.fileReadCorruptFile) }
        for m in result.maps {
            var ids = Set<Int>()
            guard m.stars.first?.id == 0 else { throw CocoaError(.fileReadCorruptFile) }
            for s in m.stars {
                guard (s.id == 0 ? s.parent == nil : ids.contains(s.parent ?? -1)),
                      s.id >= 0, s.id < m.nextID, ids.insert(s.id).inserted else { throw CocoaError(.fileReadCorruptFile) }
            }
            guard m.visible.contains(where: { $0.id == m.selection }) else { throw CocoaError(.fileReadCorruptFile) }
        }
        return result
    }
}

@MainActor
final class AtlasStore: ObservableObject {
    static let shared = AtlasStore()
    @Published var atlas = Atlas()
    @Published var ready = false
    @Published var loadError = false
    @Published var saveError = false
    private var loading = false
    private var saving = false
    private var pending = false
    private let key = "idea-constellation.json"

    func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            if let data = try await DM.dataGet(key) { atlas = try Atlas.decode(data) }
            loadError = false
            ready = true
        } catch { loadError = true }
    }

    func save() {
        guard ready else { return }
        pending = true
        guard !saving else { return }
        saving = true
        Task {
            while pending {
                pending = false
                do {
                    let data = try JSONEncoder().encode(atlas)
                    try await DM.dataSet(key, data)
                    saveError = false
                } catch { saveError = true }
            }
            saving = false
        }
    }
}
