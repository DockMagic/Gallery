import DockMagicKit
import SwiftUI
import Combine

// A delayed frame or an entire night asleep can only advance a single batch.
struct GrowthClock {
    private var last: Double?
    private var open = false
    mutating func resume() {
        open = true
        last = nil
    }
    mutating func pause() { open = false }
    mutating func steps(at seconds: Double) -> Int {
        guard open, seconds.isFinite else { return 0 }
        if let last, seconds >= last && seconds-last < 0.088 { return 0 }
        last = seconds
        return 16
    }
}

enum Stage: String {
    case loading = "Opening", error = "Read error", empty = "Empty", active = "Growing", still = "At rest"
}

struct Drop: Identifiable {
    let id = UUID()
    let point: CGPoint
    let start: Double
    var landed = false

    func offset(_ age: Double, diameter: Double, small: Bool) -> CGSize {
        let distance = (small ? diameter*0.25 : 36) * max(0,1-pow(min(1,max(0,age/0.3)),2))
        // Approach from the centre side near a wall, so even edge clicks get a full flight.
        if point.y < 0.24 || abs(point.x-0.5) > 0.36 {
            let angle: Double = atan2(0.5-point.y,0.5-point.x)
            return CGSize(width:cos(angle)*distance,height:sin(angle)*distance)
        }
        return CGSize(width:0,height:-distance)
    }
}

// Only the two specimen views observe the changing pixels and drop positions.
final class Exposure: ObservableObject {
    @Published var field: CGImage?
    @Published var now = 0.0
}

final class Bench: ObservableObject {
    static let shared = Bench()
    private static let example = Bench(example:.coral)
    private static let previews = Dictionary(uniqueKeysWithValues:Strain.allCases.map { ($0,Bench(example:$0)) })
    static func show(_ preview: Bool, _ state: PreviewState?, _ name: String?) -> Bench {
        if !preview { return shared }
        if state == .loading { return opening }
        if state == .empty { return clean }
        if state == .failed { return failed }
        if let name, let s = Strain(rawValue:name) { return previews[s] ?? example }
        return example
    }
    private static let opening = Bench()
    private static let clean = Bench(stage:.empty)
    private static let failed = Bench(stage:.error)
    @Published private(set) var stage: Stage = .loading
    let exposure = Exposure()
    @Published private(set) var stain = Stain.carmine
    @Published private(set) var rates = Strain.coral.pair
    @Published private(set) var drops = [Drop]()
    @Published private(set) var unsaved = false
    @Published private(set) var history = [Culture]()
    var usable: Bool { stage != .loading && stage != .error }
    private var dish = Culture()
    private var archive = Archive()
    private var reading = false
    private var writing = false
    private var pending = false
    private var dirty = false
    private var lastSave = 0.0
    private var clock = GrowthClock()
    private var quiet = 0
    private let key = "petri-bloom.plist"

    init(stage: Stage = .loading, example: Strain? = nil) {
        self.stage = stage
        if let example {
            dish = Culture.example(example,steps:example == .spots ? 5100 : example == .coral ? 3700 : 2400)
            dish.stain = [.spots:.amber,.maze:.jade,.stripes:.iris][example] ?? .carmine
            refresh()
        }
    }

    @MainActor func load() async {
        guard !reading && !archive.ready else { return }
        reading = true
        stage = .loading
        defer { reading = false }
        do {
            let bytes = try await DM.dataGet(key)
            dish = try archive.open(bytes)
            refresh()
        } catch { stage = .error }
    }

    // Serialize writes. A change during a save schedules the latest full snapshot next.
    func save() {
        guard archive.ready && (dirty || unsaved || !drops.isEmpty) else { return }
        pending = true
        guard !writing else { return }
        writing = true
        Task { @MainActor in
            defer { writing = false }
            while pending {
                pending = false
                dirty = false
                lastSave = ProcessInfo.processInfo.systemUptime
                var snapshot = dish
                for drop in drops where !drop.landed { snapshot.dab(drop.point) }
                do {
                    let data = try archive.save(snapshot)
                    try await DM.dataSet(key,data)
                    unsaved = false
                } catch { unsaved = true }
            }
        }
    }

    private func refresh() {
        if rates != dish.rates { rates = dish.rates }
        if stain != dish.stain { stain = dish.stain }
        let empty = dish.empty
        let state: Stage = empty ? .empty : quiet >= 10 ? .still : .active
        if state != stage { stage = state }
        exposure.field = empty ? nil : Photo.field(dish)
    }
    func choose(_ new: Rates, commit: Bool = true) {
        guard archive.ready && new.valid else { return }
        if new != rates {
            rates = new
            dish.rates = new
            dirty = true
            quiet = 0
            if stage == .still { stage = .active }
        }
        if commit { save() }
    }
    func tint(_ new: Stain) {
        guard archive.ready, stain != new else { return }
        dish.stain = new
        refresh()
        dirty = true
        save()
    }
    private func remember(_ old: Culture) {
        // Bounded undo buffer. The grid always contains the entire reaction.
        if history.count >= 32 { history.removeFirst() }
        history.append(old)
    }
    private func paint(_ p: CGPoint, erase: Bool) {
        let before = dish
        guard dish.dab(p,erase:erase) else { return }
        remember(before)
        quiet = 0
        dirty = true
        refresh()
    }
    func tap(_ p: CGPoint, erase: Bool, reduce: Bool) {
        guard archive.ready && Culture.inside(p.x,p.y) else { return }
        if erase || reduce {
            landAll()
            paint(p,erase:erase)
        } else {
            exposure.now = ProcessInfo.processInfo.systemUptime
            drops.append(Drop(point:p,start:exposure.now))
        }
        save()
    }
    func undo() {
        guard archive.ready else { return }
        if let last = drops.last, !last.landed { drops.removeLast() }
        else if let before = history.popLast() {
            drops.removeAll()
            dish = before
            dish.rates = rates
            dish.stain = stain
            quiet = 0
            refresh()
        } else { return }
        dirty = true
        save()
    }
    func clear() {
        guard archive.ready else { return }
        landAll()
        remember(dish)
        dish = Culture()
        dish.rates = rates
        dish.stain = stain
        quiet = 0
        dirty = true
        refresh()
        save()
    }
    func landAll() {
        for drop in drops where !drop.landed { paint(drop.point,erase:false) }
        drops.removeAll()
    }
    func open() { clock.resume() }
    func close() {
        clock.pause()
        landAll()
        save()
    }
    func step(_ count: Int) {
        guard archive.ready && stage == .active else { return }
        let previous = dish.b
        dish.advance(count)
        let changed = previous.indices.contains { abs(dish.b[$0]-previous[$0]) > 0.00001 }
        quiet = changed ? 0 : quiet+1
        dirty = true
        refresh()
        if ProcessInfo.processInfo.systemUptime-lastSave > 5 { save() }
    }
    func tick() {
        guard archive.ready else { return }
        let time = ProcessInfo.processInfo.systemUptime
        if !drops.isEmpty {
            exposure.now = time
            for i in drops.indices where !drops[i].landed && time-drops[i].start >= 0.3 {
                paint(drops[i].point,erase:false)
                drops[i].landed = true
            }
            drops.removeAll { time-$0.start >= 0.8 }
        }
        let count = clock.steps(at:time)
        if count > 0 { step(count) }
    }

    @MainActor func savePicture(using save: (String, Data) async throws -> Void = { name, bytes in
        try await DM.saveFile(name:name, data:bytes)
    }) async throws {
        guard let bytes = png() else { throw CocoaError(.fileWriteUnknown) }
        try await save("Petri Bloom.png", bytes)
    }

    @MainActor private func png() -> Data? {
        let view = Plate(stain:stain,field:exposure.field).frame(width:540,height:540)
            .shadow(color:.black.opacity(0.85),radius:10,y:9)
            .padding(30).background(Color(rgb:0x171216))
        let renderer = ImageRenderer(content:view)
        renderer.scale = 2
        guard let cg = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage:cg).representation(using:.png,properties:[:])
    }
}
