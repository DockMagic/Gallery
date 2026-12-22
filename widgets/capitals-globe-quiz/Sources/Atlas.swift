import Foundation
import SwiftUI
import DockMagicKit

let regions = ["Worldwide","Africa","Asia","Europe","North America","South America","Oceania"]
struct Place {
    let name, city: String
    let region: Int
}
let atlas: [Place] = [
"Egypt:Cairo|Kenya:Nairobi|Ghana:Accra|Morocco:Rabat|Senegal:Dakar|Tunisia:Tunis|Uganda:Kampala|Rwanda:Kigali|Nigeria:Abuja|Angola:Luanda|Zambia:Lusaka|Algeria:Algiers",
"Japan:Tokyo|India:New Delhi|Vietnam:Hanoi|Thailand:Bangkok|China:Beijing|Nepal:Kathmandu|Laos:Vientiane|Oman:Muscat|Jordan:Amman|Mongolia:Ulaanbaatar|South Korea:Seoul|Malaysia:Kuala Lumpur",
"Italy:Rome|France:Paris|Spain:Madrid|Portugal:Lisbon|Poland:Warsaw|Greece:Athens|Norway:Oslo|Sweden:Stockholm|Finland:Helsinki|Ireland:Dublin|Austria:Vienna|Germany:Berlin",
"Canada:Ottawa|Mexico:Mexico City|Cuba:Havana|Jamaica:Kingston|Belize:Belmopan|Panama:Panama City|Costa Rica:San José|Haiti:Port-au-Prince|Bahamas:Nassau|Barbados:Bridgetown|Honduras:Tegucigalpa|United States:Washington, D.C.",
"Peru:Lima|Brazil:Brasília|Chile:Santiago|Ecuador:Quito|Argentina:Buenos Aires|Colombia:Bogotá|Uruguay:Montevideo|Guyana:Georgetown|Paraguay:Asunción|Suriname:Paramaribo|Venezuela:Caracas",
"Australia:Canberra|New Zealand:Wellington|Fiji:Suva|Samoa:Apia|Tonga:Nukuʻalofa|Vanuatu:Port Vila|Palau:Ngerulmud|Tuvalu:Funafuti|Papua New Guinea:Port Moresby"
].enumerated().flatMap { index, line in
    line.split(separator:"|").map { pair in
        let parts = pair.components(separatedBy:":")
        return Place(name:parts[0], city:parts[1], region:index+1)
    }
}
func pool(_ region:Int) -> [Int] { atlas.indices.filter { region == 0 || atlas[$0].region == region } }
func dayNumber(_ date:Date, zone:TimeZone = .current) -> Int {
    let local = date.timeIntervalSince1970 + Double(zone.secondsFromGMT(for:date))
    return Int(floor(local / 86400))
}
func daily(_ day:Int) -> Int {
    let ids = atlas.indices.filter { atlas[$0].name.count <= 7 }
    return ids[(day % ids.count + ids.count) % ids.count]
}
func normalized(_ answer:String) -> String {
    answer.folding(options:[.diacriticInsensitive,.caseInsensitive],locale:Locale(identifier:"en_US"))
        .filter { ($0.isLetter || $0.isNumber) && $0 != "ʻ" }
}
struct ProgressBook: Codable {
    var stamps = Set<Int>()
    var queues = [Int:[Int]]()
    var region = 0
    var page = 1
    var typing = false
    var draft = ""
    var day = 0
    var isDaily = true
    var options = [Int]()
    var result:Bool?
    var current = 0
    mutating func start(_ date:Int) {
        if date != day {
            day = date
            if isDaily { deal() }
        }
        if options.isEmpty { deal() }
    }
    mutating func deal() {
        result = nil
        draft = ""
        if queues[region,default:[]].isEmpty { queues[region] = pool(region).shuffled() }
        let id = isDaily ? daily(day) : queues[region]![0]
        current = id
        let others = pool(atlas[id].region).filter { $0 != id }.shuffled()
        options = ([id] + others.prefix(3)).shuffled()
    }
    mutating func select(_ r:Int) {
        region = r
        isDaily = false
        deal()
    }
    mutating func submit(_ answer:String) {
        let key = normalized(answer)
        guard result == nil, !key.isEmpty else { return }
        let id = current
        let hit = key == normalized(atlas[id].city) || (atlas[id].city == "Washington, D.C." && key == "washington")
        result = hit
        if hit { stamps.insert(id) }
        if isDaily && !hit {
            for r in [0,atlas[id].region] {
                var list = queues[r] ?? pool(r).shuffled()
                list.removeAll { $0 == id }
                list.insert(id,at:min(2,list.count))
                queues[r] = list
            }
        }
        if !isDaily {
            var list = queues[region]!
            let id = list.removeFirst()
            if !hit { list.insert(id,at:min(2,list.count)) }
            queues[region] = list
        }
    }
    mutating func next() {
        guard result != nil else { return }
        isDaily = false
        deal()
    }
}
@MainActor final class Journal: ObservableObject {
    static let shared = Journal()
    @Published var book = ProgressBook() { didSet { if ready { save() } } }
    @Published var ready = false
    @Published var problem = false
    private var loading = false
    private var write: Task<Void,Never>?
    func load() async {
        guard !loading, !ready else { return }
        loading = true
        defer { loading = false }
        do {
            if let raw = try await DM.storageGet("passport-v1") {
                book = try JSONDecoder().decode(ProgressBook.self,from:Data(raw.utf8))
            }
            problem = false
            ready = true
            book.start(dayNumber(Date()))
        } catch { problem = true }
    }
    func save() {
        let snapshot = book
        let prior = write
        write = Task {
            await prior?.value
            do {
                let raw = try JSONEncoder().encode(snapshot)
                try await DM.storageSet("passport-v1",String(decoding:raw,as:UTF8.self))
                problem = false
            } catch { problem = true }
        }
    }
}
