import Foundation
import Combine
import AVFoundation
import DockMagicKit

// A destination date stays on the same calendar page when the user travels.
// Use a fixed zone only to count pages, never to decide which page is today.
struct Day: Codable, Equatable, Comparable {
    let year: Int
    let month: Int
    let day: Int
    static let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
    static let calendar: Calendar = {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(secondsFromGMT: 0)!
        return value
    }()

    static func local(_ instant: Date = Date(), zone: TimeZone = .current) -> Day {
        let parts = calendar.dateComponents(in: zone, from: instant)
        return Day(year: parts.year!, month: parts.month!, day: parts.day!)
    }

    static func < (a: Day, b: Day) -> Bool {
        (a.year, a.month, a.day) < (b.year, b.month, b.day)
    }

    private var date: Date {
        Self.calendar.date(from: DateComponents(year: year, month: month, day: day))!
    }
    var valid: Bool {
        (1900...9999).contains(year) && (1...12).contains(month)
            && (1...31).contains(day) && day <= monthLength
    }
    var monthLength: Int {
        let first = Day(year: year, month: month, day: 1)
        return Self.calendar.range(of: .day, in: .month, for: first.date)!.count
    }
    func changing(year y: Int? = nil, month m: Int? = nil, day d: Int? = nil) -> Day {
        let first = Day(year: y ?? year, month: m ?? month, day: 1)
        return Day(year: first.year, month: first.month, day: min(first.monthLength, d ?? day))
    }
    func plus(_ n: Int) -> Day {
        Self.local(Self.calendar.date(byAdding: .day, value: n, to: date)!, zone: Self.calendar.timeZone)
    }
    func until(_ target: Day) -> Int {
        Self.calendar.dateComponents([.day], from: date, to: target.date).day!
    }
    var label: String { String(format: "%02d", day) + " " + Self.months[month-1] + " \(year)" }
    var weekday: String {
        ["Sunday","Monday","Tuesday","Wednesday","Thursday","Friday","Saturday"][Self.calendar.component(.weekday, from: date)-1]
    }
}

struct Departure: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var date: Day

    static let width = 16
    static func limited(_ input: String) -> String {
        var result = ""
        for character in input.prefix(width) {
            if character.utf8.count > 64 || character.isNewline || character == "\t" { continue }
            let next = result + String(character)
            if next.uppercased().count > width { break }
            result = next
        }
        return result
    }
    var trimmed: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }
    var title: String { trimmed.uppercased() }
    func remaining(on today: Day) -> String {
        let n = today.until(date)
        if n < 0 { return "PAST" }
        if n == 0 { return "TODAY" }
        return String(n)
    }
}

struct Schedule: Codable, Equatable {
    static let capacity = 6
    var events: [Departure] = []
    var draft: Departure?
    var clack = false

    var editing: Bool { events.contains { $0.id == draft?.id } }
    var full: Bool { events.count >= Self.capacity }
    func ranked(on today: Day) -> [Departure] {
        events.sorted {
            if ($0.date < today) != ($1.date < today) { return $0.date >= today }
            return $0.date < today ? $0.date > $1.date : $0.date < $1.date
        }
    }
    func nearest(on today: Day) -> Departure? {
        ranked(on: today).first { $0.date >= today }
    }
    mutating func begin(on today: Day) {
        guard !full, draft == nil else { return }
        draft = Departure(name: "", date: today.plus(1))
    }
    mutating func commit() {
        guard var item = draft, !item.trimmed.isEmpty, item.date.valid,
              item.name == Departure.limited(item.name) else { return }
        item.name = item.trimmed
        if let index = events.firstIndex(where: { $0.id == item.id }) {
            events[index] = item
        } else {
            guard !full else { return }
            events.append(item)
        }
        draft = nil
    }
    mutating func deleteDraftEvent() {
        guard let draft else { return }
        events.removeAll { $0.id == draft.id }
        self.draft = nil
    }

    func encoded() throws -> String {
        String(decoding: try JSONEncoder().encode(self), as: UTF8.self)
    }
    static func read(_ string: String?) throws -> Schedule {
        guard let string else { return Schedule() }
        let board = try JSONDecoder().decode(Self.self, from: Data(string.utf8))
        let items = board.events + [board.draft].compactMap { $0 }
        guard board.events.count <= capacity,
              Set(board.events.map(\.id)).count == board.events.count,
              board.events.allSatisfy({ !$0.trimmed.isEmpty }),
              items.allSatisfy({ $0.date.valid && $0.name == Departure.limited($0.name) }),
              !board.full || board.draft == nil || board.editing else {
            throw CocoaError(.coderReadCorrupt)
        }
        return board
    }
}

final class BoardStore: ObservableObject {
    static let shared = BoardStore()
    private let key = "flap-countdown.board.v1"
    @Published private(set) var board = Schedule()
    @Published private(set) var ready = false
    @Published private(set) var failed = false
    @Published private(set) var today = Day.local()
    private var loading = false
    private var saving = false
    private var pending: Schedule?
    private var player: AVAudioPlayer?
    private var bag = Set<AnyCancellable>()

    private init() {
        let notifications = NotificationCenter.default
        notifications.publisher(for: .NSCalendarDayChanged)
            .merge(with: notifications.publisher(for: .NSSystemTimeZoneDidChange),
                   notifications.publisher(for: .NSSystemClockDidChange))
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.checkDate() }.store(in: &bag)
        DM.removals.filter { $0 == "flap-countdown" }.receive(on: RunLoop.main)
            .sink { [weak self] _ in self?.player?.stop() }.store(in: &bag)
    }

    func checkDate() {
        let now = Day.local()
        if today != now {
            today = now
            if !board.events.isEmpty { play() }
        }
    }

    @MainActor func load() async {
        guard !ready, !loading else { return }
        loading = true
        defer { loading = false }
        do {
            board = try Schedule.read(try await DM.storageGet(key))
            today = Day.local()
            ready = true
            failed = false
        } catch { failed = true }
    }

    func update(_ change: (inout Schedule) -> Void) {
        guard ready else { return }
        var next = board
        change(&next)
        guard board != next else { return }
        let changed = next.events != board.events || next.clack != board.clack
        board = next
        if changed { play() }
        save()
    }

    // Only one write in flight. A new keystroke replaces the queued snapshot.
    func save() {
        guard ready else { return }
        pending = board
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            while let value = self.pending {
                self.pending = nil
                do {
                    try await DM.storageSet(self.key, value.encoded())
                    self.failed = false
                } catch { self.failed = true }
            }
        }
    }

    private func play() {
        guard board.clack else { player?.stop(); return }
        if player == nil, let url = DMResources.url("Clack.wav") {
            player = try? AVAudioPlayer(contentsOf: url)
            player?.prepareToPlay()
        }
        player?.currentTime = 0
        player?.play()
    }
}
