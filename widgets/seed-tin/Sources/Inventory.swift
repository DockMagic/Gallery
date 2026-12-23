import Foundation
import SwiftUI
import Combine
import DockMagicKit

enum Season: String {
    case fresh = "Fresh", due = "Use this year", test = "Test first"
}

enum Crops {
    static let table = [("Onion",1), ("Parsnip",1), ("Sweet corn",2), ("Pepper",2),
                        ("Bean",3), ("Pea",3), ("Carrot",3), ("Tomato",4),
                        ("Brassicas",4), ("Cucumber",5), ("Squash",5), ("Lettuce",5)]
    static let months = ["Jan","Feb","Mar","Apr","May","Jun","Jul","Aug","Sep","Oct","Nov","Dec"]
    static let levels = ["A few", "¼ full", "½ full", "¾ full", "Full"]
    static func year(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = zone
        return cal.component(.year, from: date)
    }
    static func clean(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
    static let names = Dictionary(uniqueKeysWithValues:table.map { ($0.0.lowercased(),$0.1) })
    static func key(_ text: String) -> String {
        let s = clean(text).lowercased()
        switch s {
        case "corn", "sweetcorn": return "sweet corn"
        case "tomatoes": return "tomato"
        case "squashes": return "squash"
        case "brassica", "broccoli", "cabbage", "kale", "cauliflower", "brussels sprouts", "radish", "turnip": return "brassicas"
        default: if s.hasSuffix("s"), names[String(s.dropLast())] != nil { return String(s.dropLast()) }; return s
        }
    }
    static func standard(_ name: String) -> Int? { names[key(name)] }
    static func years(_ n: Int) -> String { "\(n) " + (n == 1 ? "year" : "years") }
    static func packets(_ n: Int) -> String { "\(n) " + (n == 1 ? "packet" : "packets") }
    static func parseLife(_ s: String) -> Int? {
        guard let n = Int(clean(s)), (1...100).contains(n) else { return nil }
        return n
    }
}

struct Packet: Identifiable, Codable, Equatable {
    var id = UUID()
    var crop: String
    var variety: String
    var year: Int
    var level: Int = 4
    var months: Set<Int> = []
    func age(_ now: Int) -> Int {
        guard year > 0, now >= year else { return 0 }
        return now - year
    }
    func status(_ now: Int, life: Int) -> Season {
        let a = age(now)
        return a == life ? .due : a > life ? .test : .fresh
    }
    func matches(_ search: String, month: Int?) -> Bool {
        let term = Crops.clean(search)
        if let month, !months.contains(month) { return false }
        return term.isEmpty || "\(crop) \(variety) \(year)".localizedStandardContains(term)
    }
    var calendarLabel: String {
        let list = Crops.months.enumerated().compactMap { months.contains($0.offset + 1) ? $0.element : nil }
        return list.count == 12 ? "All year" : list.isEmpty ? "Not set" : list.joined(separator: " · ")
    }
    var fullness: String { Crops.levels.indices.contains(level) ? Crops.levels[level] : "Unknown" }

    func issue(_ now: Int) -> String? {
        if Crops.clean(crop).isEmpty { return "Enter a crop name." }
        if crop.count > 80 || variety.count > 160 { return "Use up to 80 letters for crop and 160 for variety." }
        if year < 1000 || year > now { return "Pick a purchase year from 1000 through \(now)." }
        if !Crops.levels.indices.contains(level) { return "Pick how full the packet is." }
        if months.contains(where: { !(1...12).contains($0) }) { return "Select months from January through December." }
        return nil
    }
}

struct Draft: Codable, Equatable {
    var packet: Packet
    var life: String
    var editing: Bool
    func error(_ now: Int) -> String? {
        if let issue = packet.issue(now) { return issue }
        return Crops.parseLife(life) == nil ? "Set storage life to 1–100 whole years." : nil
    }
}

struct Inventory: Codable, Equatable {
    var packets: [Packet] = []
    var lives: [String:Int] = [:]
    var draft: Draft?
    var version: Int? = 1
    func life(_ crop: String) -> Int? { lives[Crops.key(crop)] ?? Crops.standard(crop) }
    func status(_ p: Packet, _ year: Int) -> Season { p.status(year, life: life(p.crop) ?? 1) }
    func count(_ season: Season, _ year: Int) -> Int {
        packets.filter { status($0,year) == season }.count
    }
    mutating func apply(_ d: Draft, year: Int) -> Bool {
        guard d.error(year) == nil, let life = Crops.parseLife(d.life) else { return false }
        var p = d.packet
        p.crop = Crops.clean(p.crop)
        p.variety = Crops.clean(p.variety)
        if let i = packets.firstIndex(where: { $0.id == p.id }) {
            guard d.editing else { return false }
            packets[i] = p
        }
        else if d.editing { return false }
        else { packets.insert(p, at: 0) }
        lives[Crops.key(p.crop)] = life
        draft = nil
        discardUnusedLives()
        return true
    }
    mutating func remove(_ id: UUID) {
        packets.removeAll { $0.id == id }
        if draft?.packet.id == id { draft = nil }
        discardUnusedLives()
    }

    private mutating func discardUnusedLives() {
        let active=Set(packets.map { Crops.key($0.crop) })
        lives=lives.filter { active.contains($0.key) || Crops.names[$0.key] != nil }
    }

    enum Problem: Error { case unreadable, tooLarge }
    static func read(_ raw: String?) throws -> Inventory {
        guard let raw else { return Inventory() }
        let data = Data(raw.utf8)
        let decoder = JSONDecoder()
        var tin: Inventory
        if let current = try? decoder.decode(Inventory.self, from:data) { tin = current }
        else {
            struct Legacy: Decodable {
                var id: UUID?
                var crop: String
                var variety: String?
                var year: Int
                var level: Int?
                var months: Set<Int>?
            }
            let old = try decoder.decode([Legacy].self, from:data)
            tin = Inventory(packets: old.map { Packet(id:$0.id ?? UUID(),crop:$0.crop,variety:$0.variety ?? "",year:$0.year,level:$0.level ?? 4,months:$0.months ?? []) })
        }
        guard (tin.version ?? 1) == 1, Set(tin.packets.map(\.id)).count == tin.packets.count,
              tin.lives.values.allSatisfy({ (1...100).contains($0) }),
              tin.packets.allSatisfy({ $0.issue(9999) == nil && tin.life($0.crop) != nil }) else { throw Problem.unreadable }
        if let draft=tin.draft {
            let exists=tin.packets.contains { $0.id == draft.packet.id }
            guard exists == draft.editing, (1000...9999).contains(draft.packet.year),
                  Crops.levels.indices.contains(draft.packet.level),
                  draft.packet.months.allSatisfy({ (1...12).contains($0) }) else { throw Problem.unreadable }
        }
        tin.version = 1
        return tin
    }
    func saved() throws -> String {
        let data = try JSONEncoder().encode(self)
        guard data.count <= 510_000 else { throw Problem.tooLarge }
        return String(decoding:data,as:UTF8.self)
    }
}

enum LoadState { case loading, ready, failed }

final class TinModel: ObservableObject {
    static let shared = TinModel()
    @Published private(set) var phase: LoadState = .loading
    @Published private(set) var tin = Inventory()
    @Published var year = Crops.year()
    @Published private(set) var warning = ""
    @Published var selected: UUID?
    private var subscriptions = Set<AnyCancellable>()
    private var readSucceeded = false
    private var reading = false
    private var writing = false
    private var revision = 0
    private let key = "seed-tin"
    init() {
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange, .NSSystemClockDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on: RunLoop.main)
                .sink { [weak self] _ in self?.updateYear() }.store(in:&subscriptions)
        }
    }
    func updateYear() {
        let y = Crops.year()
        if y != year { year = y }
    }
    @MainActor func load() async {
        updateYear()
        guard phase == .loading, !reading else { return }
        reading = true
        defer { reading = false }
        do {
            let raw = try await DM.storageGet(key)
            tin = try Inventory.read(raw)
            selected = tin.packets.first(where:{tin.status($0,year) == .due})?.id ?? tin.packets.first?.id
            readSucceeded = true
            phase = .ready
        } catch { phase = .failed }
    }
    @MainActor func retry() {
        if phase == .failed { phase = .loading; Task { await load() } }
        else { save() }
    }
    @MainActor func change(_ block: (inout Inventory) -> Void) {
        guard phase == .ready else { return }
        var updated = tin
        block(&updated)
        guard updated != tin else { return }
        tin = updated
        revision &+= 1
        save()
    }
    @MainActor private func save() {
        guard readSucceeded, phase == .ready, !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let current = revision
                do {
                    try await DM.storageSet(key, tin.saved())
                    if !warning.isEmpty { warning = "" }
                } catch Inventory.Problem.tooLarge {
                    warning = "Unsaved · Shorten entries or remove a packet."
                } catch { warning = "Unsaved · Couldn’t write to the tin." }
                if current == revision { break }
            }
        }
    }
    static func sample(_ state: PreviewState?, _ example: String?) -> TinModel {
        let m = TinModel()
        if state == .failed { m.phase = .failed; return m }
        if state == .loading { return m }
        m.phase = .ready
        if state == .empty { return m }
        m.year = 2026
        m.tin.packets = [
            Packet(crop:"Tomato",variety:"Black Krim",year:2022,level:2,months:[2,3,4]),
            Packet(crop:"Pea",variety:"Sugar Snap",year:2025,level:3,months:[3,4,9]),
            Packet(crop:"Carrot",variety:"Nantes",year:2023,level:4,months:[4,5,6]),
            Packet(crop:"Onion",variety:"Red Baron",year:2023,level:1,months:[2,3]),
            Packet(crop:"Squash",variety:"Delicata",year:2025,level:4,months:[5,6])]
        if example == "Full tin" {
            m.tin.packets += [
                Packet(crop:"Lettuce",variety:"Little Gem",year:2024,level:0,months:[4,5]),
                Packet(crop:"Pepper",variety:"Cayenne",year:2024,level:3,months:[1,2]),
                Packet(crop:"Cucumber",variety:"Marketmore",year:2020,level:1,months:[4,5]),
                Packet(crop:"Sweet corn",variety:"Golden Bantam",year:2026,level:4,months:[5,6])]
            m.tin.packets.swapAt(0,2)
        }
        if example == "Test first" { m.tin.packets = m.tin.packets.filter { $0.crop=="Onion" } }
        if example == "Edit" , let p = m.tin.packets.first {
            m.tin.draft = Draft(packet:p,life:"4",editing:true)
        }
        m.selected = m.tin.packets.first?.id
        return m
    }
}
