import Foundation
import Combine
import DockMagicKit

enum Station: String, Codable, CaseIterable {
    case queued = "Queued", doing = "Doing", done = "Done"

    static func target(_ point: CGPoint, in size: CGSize) -> Station? {
        guard size.width > 0, size.height > 0, CGRect(origin:.zero,size:size).contains(point) else { return nil }
        return allCases[min(2,Int(3*point.x/size.width))]
    }
}

enum ParcelSize: String, Codable, CaseIterable {
    case small = "Small", medium = "Medium", large = "Large"
}

struct Parcel: Identifiable, Codable, Equatable {
    var id = UUID()
    var title: String
    var size: ParcelSize
    var station: Station = .queued
    var shipped: Date?
}

struct Board: Codable, Equatable {
    var parcels: [Parcel] = []
    var draft = ""
    var size = ParcelSize.medium
    var editing: UUID?
    var rename = ""

    static func title(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }

    func lane(_ station: Station) -> [Parcel] {
        parcels.filter { $0.station == station }
    }

    func weekly(at date: Date, calendar: Calendar = .current) -> Int {
        guard let week = calendar.dateInterval(of: .weekOfYear, for: date) else { return 0 }
        return parcels.filter {
            guard $0.station == .done, let time = $0.shipped else { return false }
            return time >= week.start && time <= date && time < week.end
        }.count
    }

    @discardableResult mutating func add() -> Bool {
        let title = Self.title(draft)
        guard !title.isEmpty else { return false }
        parcels.append(Parcel(title: title, size: size))
        draft = ""
        return true
    }

    enum Result { case moved, jam, unchanged }
    mutating func move(_ id: UUID, to target: Station, now: Date = Date()) -> Result {
        guard let index = parcels.firstIndex(where: { $0.id == id }),
              parcels[index].station != target else { return .unchanged }
        guard target != .doing || lane(.doing).count < 2 else { return .jam }
        var p = parcels.remove(at: index)
        p.station = target
        p.shipped = target == .done ? now : nil
        parcels.append(p)
        return .moved
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }

    static func read(_ string: String?) throws -> Board {
        guard let string else { return Board() }
        let b = try JSONDecoder().decode(Board.self, from: Data(string.utf8))
        guard Set(b.parcels.map(\.id)).count == b.parcels.count,
              b.lane(.doing).count <= 2,
              b.parcels.allSatisfy({ !$0.title.isEmpty && ($0.shipped != nil) == ($0.station == .done) })
        else { throw CocoaError(.coderReadCorrupt) }
        return b
    }

    static func sample(_ example: String?) -> Board {
        let now = Date()
        var b = Board(parcels: [
            Parcel(title: "Print labels", size: .small),
            Parcel(title: "Order supplies", size: .medium),
            Parcel(title: "Pack kits", size: .large, station: .doing),
            Parcel(title: "Send sketches", size: .medium, station: .done, shipped: now),
            Parcel(title: "Pick colors", size: .small, station: .done, shipped: now)
        ])
        if example == "Full" {
            _ = b.move(b.parcels[0].id, to: .doing)
            b.parcels.append(Parcel(title: "Review the final packaging with the design team", size: .large))
            b.parcels.append(Parcel(title: "Book a room", size: .small))
        }
        if example == "Queued" { b.parcels = b.lane(.queued) }
        return b
    }
}

enum Phase { case loading, ready, failed }

final class LineModel: ObservableObject {
    static let shared = LineModel()
    @Published private(set) var board = Board()
    @Published private(set) var phase: Phase = .loading
    @Published private(set) var saveError = false
    @Published private(set) var shifts = 0
    @Published private(set) var jams = 0
    @Published private(set) var jammed = false
    private var saving = false
    private var dirty = false
    private let key = "conveyor-board-v1"

    private init() { Task { await load() } }

    @MainActor func load() async {
        phase = .loading
        do {
            board = try Board.read(try await DM.storageGet(key))
            phase = .ready
        } catch { phase = .failed }
    }

    // One writer, coalescing keystrokes while an earlier snapshot is in flight.
    func persist() {
        guard phase == .ready else { return }
        dirty = true
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while dirty {
                dirty = false
                do {
                    try await DM.storageSet(key, board.encoded())
                    saveError = false
                } catch { saveError = true }
            }
        }
    }

    func change(shift: Bool = false, _ update: (inout Board) -> Void) {
        guard phase == .ready else { return }
        var copy = board
        update(&copy)
        guard copy != board else { return }
        board = copy
        if shift { shifts += 1; jammed = false }
        persist()
    }

    func submit() {
        change(shift: true) { b in
            if let id = b.editing {
                let name = Board.title(b.rename)
                guard !name.isEmpty, let i = b.parcels.firstIndex(where: { $0.id == id }) else { return }
                b.parcels[i].title = name
                b.editing = nil
                b.rename = ""
            } else { b.add() }
        }
    }

    func move(_ id: UUID, to target: Station) {
        var copy = board
        switch copy.move(id, to: target) {
        case .unchanged: break
        case .moved: change(shift: true) { $0 = copy }
        case .jam:
            jams += 1
            jammed = true
            let serial = jams
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                if jams == serial { jammed = false }
            }
        }
    }
}
