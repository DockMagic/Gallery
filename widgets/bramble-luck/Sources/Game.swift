import Foundation
import Combine
import DockMagicKit
import SwiftUI

enum Move: Equatable {
    case pick(Int), cloud, rain(Int), home(Int)
    var seconds: Double {
        switch self {
        case .pick: return 0.8
        case .cloud: return 0.55
        case .rain: return 1.1
        case .home: return 1.05
        }
    }
    var line: String {
        switch self {
        case .pick(let n): return "Picked \(Game.berries(n))"
        case .home(let n): return "Brought home \(Game.berries(n))"
        case .rain(let n): return n == 0 ? "Rain! Your apron was empty." : "Rain! Lost \(Game.berries(n))"
        case .cloud: return "One more cloud means rain!"
        }
    }
}

struct Outing: Codable, Equatable {
    let amount: Int
    let rainy: Bool
}

struct Game: Codable, Equatable {
    static let bag = Array(repeating: 0, count: 6) + (1...5).flatMap { Array(repeating: $0, count: $0 == 3 ? 4 : 5) }
    static let limit = 7
    static func berries(_ n: Int) -> String { n == 1 ? "1 berry" : "\(n) berries" }
    static func dateLabel(_ date: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        let day = calendar.startOfDay(for: date)
        let today = calendar.startOfDay(for: now)
        let delta = calendar.dateComponents([.day], from: today, to: day).day
        if delta == 0 { return "Today" }
        if delta == -1 { return "Yesterday" }
        if delta == 1 { return "Tomorrow" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = calendar.isDate(date, equalTo: now, toGranularity: .year) ? "MMM d" : "MMM d, yy"
        return formatter.string(from: date)
    }

    var deck = bag.shuffled()
    var drawn = 0
    var history: [Outing] = []
    var record: Int?
    var updated: Date?
    var jar: Int {
        history.prefix(Self.limit).reduce(0) { total, trip in
            total + (trip.rainy ? 0 : min(72,max(0,trip.amount)))
        }
    }
    var apron: Int {
        deck.prefix(min(25,max(0,drawn))).reduce(0) { $0 + min(5,max(0,$1)) }
    }
    var warning: Bool { deck.prefix(max(0,drawn)).contains(0) }
    var left: Int { deck.count - max(0,drawn) }
    var ended: Bool { history.count == Self.limit }
    var canHeadHome: Bool { drawn > 0 && !ended && valid }
    var empty: Bool { drawn == 0 && history.isEmpty && record == nil }
    var outing: Int { min(history.count + 1, Self.limit) }
    var recent: Move? {
        if drawn > 0, deck.indices.contains(drawn - 1) {
            let value = deck[drawn - 1]
            return value == 0 ? .cloud : .pick(value)
        }
        guard let last = history.last else { return nil }
        return last.rainy ? .rain(last.amount) : .home(last.amount)
    }
    var valid: Bool {
        guard deck.count == 30, deck.sorted() == Self.bag, (0...25).contains(drawn),
              history.count <= Self.limit, history.allSatisfy({ (0...72).contains($0.amount) }),
              (0...504).contains(record ?? 0), deck.prefix(drawn).filter({$0 == 0}).count < 2,
              !ended || (drawn == 0 && (record ?? -1) >= jar) else { return false }
        if let updated, abs(updated.timeIntervalSinceReferenceDate) > 252455616000 { return false }
        return true
    }
    mutating func pick(at date: Date = Date()) -> Move? {
        guard valid, !ended, deck.indices.contains(drawn) else { return nil }
        let card = deck[drawn]
        if card == 0 && warning { return finish(raining: true, date: date) }
        drawn += 1
        updated = date
        return card == 0 ? .cloud : .pick(card)
    }
    mutating func home(at date: Date = Date()) -> Move? {
        guard canHeadHome else { return nil }
        return finish(raining: false, date: date)
    }
    private mutating func finish(raining: Bool, date: Date) -> Move {
        let amount = apron
        history.append(Outing(amount: amount, rainy: raining))
        if ended { record = max(record ?? 0, jar) }
        deck = Self.bag.shuffled()
        drawn = 0
        updated = date
        return raining ? .rain(amount) : .home(amount)
    }
    mutating func replay(at date: Date = Date()) {
        guard ended else { return }
        self = Game(record: record, updated: date)
    }
}

// A versionless Game is the original save format. Unknown envelopes are read-only.
struct GameStore {
    struct Save: Codable {
        let version: Int
        let game: Game
    }
    enum Problem: Error { case invalid, unread }
    private(set) var canWrite = false
    mutating func read(_ value: String?) throws -> Game {
        canWrite = false
        guard let value else {
            canWrite = true
            return Game()
        }
        let data = Data(value.utf8)
        let decoder = JSONDecoder()
        let game: Game
        if let save = try? decoder.decode(Save.self, from: data) {
            guard save.version == 1 else { throw Problem.invalid }
            game = save.game
        } else {
            guard let root = try JSONSerialization.jsonObject(with: data) as? [String:Any],
                  root["version"] == nil, root["game"] == nil else { throw Problem.invalid }
            game = try decoder.decode(Game.self, from: data)
        }
        guard game.valid else { throw Problem.invalid }
        canWrite = true
        return game
    }
    func save(_ game: Game) throws -> String {
        guard canWrite else { throw Problem.unread }
        guard game.valid else { throw Problem.invalid }
        return String(decoding: try JSONEncoder().encode(Save(version: 1, game: game)), as: UTF8.self)
    }
}

enum Phase { case reading, failed, unsaved, ready }

// Only the illustration needs the old counts. Never retain the previous deck.
struct HarvestCounts {
    let jar: Int
    let apron: Int
    let warning: Bool
    let left: Int

    init(_ game: Game) {
        jar = game.jar
        apron = game.apron
        warning = game.warning
        left = game.left
    }
}

struct Flight {
    let move: Move
    let start: Date
    let before: HarvestCounts

    init(move: Move, start: Date, before: Game) {
        self.move = move
        self.start = start
        self.before = HarvestCounts(before)
    }

    func elapsed(_ time: Date) -> Double { max(0,time.timeIntervalSince(start)) }
}

struct Table {
    var game = Game()
    var phase: Phase = .reading
    var flight: Flight?
    var today = Date()
    var playable: Bool { phase == .ready && !game.ended }
    var stamp: String { game.updated.map { Game.dateLabel($0, now: today) } ?? "Finished" }
    var shortStamp: String {
        guard let date = game.updated else { return stamp }
        if stamp == "Today" { return stamp }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier:"en_US_POSIX")
        formatter.dateFormat = Calendar.current.isDate(date,equalTo:today,toGranularity:.year) ? "MMM d" : "MMM yy"
        return formatter.string(from:date)
    }
    var caption: String {
        switch phase {
        case .reading: return "Loading"
        case .failed: return "Retry"
        case .unsaved: return "Unsaved"
        case .ready: return game.empty ? "Empty jar" : "Jar \(game.jar)"
        }
    }
    static func example(_ state: PreviewState?, _ name: String?) -> Table {
        var demo = Table(phase: .ready)
        if state == .loading { demo.phase = .reading; return demo }
        if state == .failed { demo.phase = .failed; return demo }
        if state == .empty { return demo }
        var game = Game(history: [Outing(amount: 17, rainy: false), Outing(amount: 12, rainy: true), Outing(amount: 19, rainy: false)], record: 84, updated: Date())
        let picks = [3,5,0,2,4]
        var rest = Game.bag
        for n in picks {
            if let i = rest.firstIndex(of: n) { rest.remove(at: i) }
        }
        game.deck = picks + rest
        game.drawn = picks.count
        if name == "Unsaved" { demo.phase = .unsaved }
        if name == "Full bag" {
            game.history = Array(repeating: Outing(amount:72,rainy:false), count:6)
            game.record = 504
            game.deck = Array(Game.bag.reversed())
            game.drawn = 24
        }
        if name == "Rain" { _ = game.pick() }
        if name == "Finished" {
            game.history = Array(repeating: Outing(amount: 18, rainy: false), count: 6)
            _ = game.home()
        }
        if name == "Cloud" {
            game.drawn = 2
            let before = game
            if let move = game.pick() {
                demo.flight = Flight(move:move,start:demo.today.addingTimeInterval(-0.26),before:before)
            }
        }
        if name == "Pour" || name == "Drop" || name == "Shower" {
            if name == "Drop" { game.drawn -= 1 }
            let before = game
            let move = name == "Pour" ? game.home() : game.pick()
            if let move {
                demo.flight = Flight(move: move, start: demo.today.addingTimeInterval(name == "Shower" ? -0.68 : -0.44), before: before)
            }
        }
        demo.game = game
        return demo
    }
}

final class Orchard: ObservableObject {
    static let shared = Orchard()
    static let sample = Orchard(preview: true)
    @Published private(set) var table = Table()
    @Published private(set) var saving = false
    var reduceMotion = false
    private var subscriptions = Set<AnyCancellable>()
    private var store = GameStore()
    private let key = "bramble.luck.game"
    private init(preview: Bool = false) {
        guard !preview else { return }
        DM.tileActions.filter { $0.widget == "bramble-luck" && $0.action == "pick" }
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.play(pick: true) }.store(in: &subscriptions)
        NotificationCenter.default.publisher(for: .NSCalendarDayChanged)
            .receive(on: RunLoop.main).sink { [weak self] _ in self?.wake() }.store(in: &subscriptions)
        load()
    }
    func wake() {
        if !Calendar.current.isDateInToday(table.today) { table.today = Date() }
    }
    var busy: Bool { saving || table.flight != nil }
    func load() {
        guard !saving, table.phase == .reading || table.phase == .failed else { return }
        saving = true
        table.phase = .reading
        Task { @MainActor in
            defer { saving = false }
            do {
                let value = try await DM.storageGet(key)
                let game = try store.read(value)
                table = Table(game: game, phase: .ready)
            } catch { table.phase = .failed }
        }
    }
    func persist() {
        guard !saving, store.canWrite, table.phase == .ready || table.phase == .unsaved else { return }
        saving = true
        let game = table.game
        Task { @MainActor in
            defer { saving = false }
            do {
                let value = try store.save(game)
                try await DM.storageSet(key, value)
                table.phase = .ready
            } catch { table.phase = .unsaved }
        }
    }
    func play(pick: Bool) {
        guard table.playable, !busy else { return }
        let now = Date()
        let before = table.game
        var after = before
        guard let move = pick ? after.pick(at: now) : after.home(at: now) else { return }
        let flight = reduceMotion ? nil : Flight(move: move, start: now, before: before)
        table = Table(game: after, phase: .ready, flight: flight)
        persist()
        if flight != nil {
            Task { @MainActor in
                try? await Task.sleep(nanoseconds: UInt64(move.seconds * 1_000_000_000))
                if table.flight?.start == now { table.flight = nil }
            }
        }
    }
    func replace(_ game: Game) {
        guard !busy, table.phase == .ready, game.valid else { return }
        table = Table(game: game, phase: .ready)
        persist()
    }
}
