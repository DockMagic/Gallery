import Foundation
import SwiftUI
import DockMagicKit

enum Bulb: String, Codable, CaseIterable {
    case snowdrop, crocus, daffodil, hyacinth, tulip
    var name: String { rawValue.capitalized }
    var layer: Int {
        switch self {
        case .snowdrop,.crocus: 0
        case .daffodil,.hyacinth: 1
        case .tulip: 2
        }
    }
    var height: Int { [2,4,6][layer] }
    var spacing: Int { [4,7,8][layer] }
    var season: ClosedRange<Int> {
        switch self {
        case .snowdrop: 1...2
        case .crocus: 2...3
        case .daffodil: 3...4
        case .hyacinth: 3...4
        case .tulip: 4...5
        }
    }
}
struct Plan: Codable, Equatable {
    var width = 32
    var south = false
    var bulbs: Set<Bulb> = []
    static let months = ["January","February","March","April","May","June","July","August","September","October","November","December"]
    static func month(_ date: Date, zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        return cal.component(.month, from:date)
    }
    func local(_ m:Int) -> Int { (min(12,max(1,m))-1+(south ? 6 : 0))%12+1 }
    func label(_ m:Int) -> String { Self.months[local(m)-1] }
    func row(_ i:Int) -> [Bulb] { Bulb.allCases.filter { bulbs.contains($0) && $0.layer == i } }
    func open(_ m:Int) -> [Bulb] { Bulb.allCases.filter { bulbs.contains($0) && $0.season.contains(m) } }
    func fit(_ b:Bulb) -> Int {
        let diameter = Double(min(80,max(20,width))) * (1 - 0.08 * Double(b.layer))
        return max(1,Int((0.785 * pow(diameter / Double(b.spacing),2)).rounded()))
    }
    mutating func plant(_ b:Bulb, in layer:Int) {
        if layer == b.layer { bulbs.insert(b) }
    }
    static func read(_ value:String) throws -> Plan {
        let decoder = JSONDecoder()
        let data = Data(value.utf8)
        if let old = try? decoder.decode([Bulb].self,from:data) { return Plan(bulbs:Set(old)) }
        struct Record: Decodable { var width:Int?; var south:Bool?; var bulbs:Set<Bulb> }
        let r = try decoder.decode(Record.self,from:data)
        return Plan(width:min(80,max(20,r.width ?? 32)),south:r.south ?? false,bulbs:r.bulbs)
    }
    func saved() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
}
enum Phase { case ready, loading, failed, unsaved }
@MainActor final class Garden: ObservableObject {
    static let shared = Garden()
    @Published var plan = Plan()
    @Published var phase = Phase.loading
    @Published var scrub:Double?
    @Published var month = Plan.month(Date())
    private var writing = false
    private let key = "bulb-plan"
    func load() async {
        phase = .loading
        do {
            if let raw = try await DM.storageGet(key) { plan = try Plan.read(raw) }
            phase = .ready
        } catch { phase = .failed }
    }
    func change(_ edit:(inout Plan)->Void) {
        edit(&plan)
        save()
    }
    func save() {
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let snapshot = plan
                do { try await DM.storageSet(key,try snapshot.saved()) }
                catch { phase = .unsaved; return }
                if snapshot == plan { phase = .ready; return }
            }
        }
    }
    private init() { Task { await load() } }
}
