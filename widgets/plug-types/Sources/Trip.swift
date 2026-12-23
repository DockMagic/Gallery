import SwiftUI
import DockMagicKit

struct Country: Identifiable {
    var shortName: String { Self.codes[id] ?? id }
    private static let codes = [
        "Argentina": "AR",
        "Australia": "AU",
        "Austria": "AT",
        "Belgium": "BE",
        "Canada": "CA",
        "China (mainland)": "CN",
        "Croatia": "HR",
        "Czechia": "CZ",
        "Egypt": "EG",
        "Finland": "FI",
        "France": "FR",
        "Germany": "DE",
        "Greece": "GR",
        "Hungary": "HU",
        "Iceland": "IS",
        "India": "IN",
        "Indonesia": "ID",
        "Ireland": "IE",
        "Italy": "IT",
        "Japan": "JP",
        "Malaysia": "MY",
        "Mexico": "MX",
        "Morocco": "MA",
        "Netherlands": "NL",
        "New Zealand": "NZ",
        "Norway": "NO",
        "Poland": "PL",
        "Portugal": "PT",
        "Romania": "RO",
        "Singapore": "SG",
        "Slovakia": "SK",
        "Slovenia": "SI",
        "South Korea": "KR",
        "Spain": "ES",
        "Sweden": "SE",
        "Switzerland": "CH",
        "Taiwan": "TW",
        "Turkey": "TR",
        "United Arab Emirates": "AE",
        "United Kingdom": "UK",
        "United States": "US",
        "Vietnam": "VN",
    ]
    let id: String
    let types: [String]
    let volts: Int
    let hz: String
    init(_ name: String, _ letters: String, _ v: Int = 230, _ frequency: String = "50") {
        id = name
        types = letters.map { String($0) }
        volts = v
        hz = frequency
    }
    var supply: String { "\(volts) V · \(hz) Hz" }
    static let all: [Country] = [
        .init("Argentina","I"), .init("Australia","I"), .init("Austria","CF"),
        .init("Belgium","CE"), .init("Canada","AB",120,"60"), .init("China (mainland)","AI"),
        .init("Croatia","CF"), .init("Czechia","CE"), .init("Egypt","CF"),
        .init("Finland","CF"), .init("France","CE"), .init("Germany","CF"),
        .init("Greece","CF"), .init("Hungary","CF"), .init("Iceland","CF"),
        .init("India","DM"), .init("Indonesia","CF"), .init("Ireland","G"),
        .init("Italy","CFL"), .init("Japan","AB",100,"50/60"), .init("Malaysia","G"),
        .init("Mexico","AB",127,"60"), .init("Morocco","CE"), .init("Netherlands","CF"),
        .init("New Zealand","I"), .init("Norway","CF"), .init("Poland","CE"),
        .init("Portugal","CF"), .init("Romania","CF"), .init("Singapore","G"),
        .init("Slovakia","CE"), .init("Slovenia","CF"), .init("South Korea","CF",230,"60"),
        .init("Spain","CF"), .init("Sweden","CF"), .init("Switzerland","CJ"),
        .init("Taiwan","AB",110,"60"), .init("Turkey","CF"), .init("United Arab Emirates","G"),
        .init("United Kingdom","G"), .init("United States","AB",120,"60"), .init("Vietnam","ABC")
    ]
    static let letters = Array(Set(all.flatMap(\.types))).sorted()
}

struct Trip: Codable, Equatable {
    var home: String?
    var destination: String?
    var plug: String?
    var socket: String?
    var adapters: [String]?
    var origin: Country? { Country.all.first { $0.id == home } }
    var target: Country? { Country.all.first { $0.id == destination } }
    var owned: [String] { adapters ?? [] }
    var ready: Bool { origin != nil && target != nil }
    static func accepts(_ p: String, _ s: String) -> Bool {
        guard Country.letters.contains(p) else { return false }
        return p == s || (p == "A" && s == "B") || (p == "C" && ["E","F","J","L"].contains(s))
    }
    var fits: Bool { ready && Self.accepts(plug ?? "",socket ?? "") }
    var warning: String? {
        guard let h = origin, let d = target else { return nil }
        let v = h.volts != d.volts
        let f = h.hz != d.hz
        if v || f {
            return (v && f ? "Voltage and frequency differ" : v ? "Voltage differs" : "Frequency differs") + ". Check your device label for \(d.supply)."
        }
        return "Supply matches. Check your device label for \(d.supply)."
    }
    mutating func normalize() {
        if origin == nil { home = nil }
        if target == nil { destination = nil }
        if origin?.types.contains(plug ?? "") != true { plug = origin?.types.first }
        let options = target?.types ?? []
        if !options.contains(socket ?? "") {
            socket = options.last { Self.accepts(plug ?? "", $0) } ?? options.last
        }
        if adapters != nil { adapters = Country.letters.filter(Set(owned).contains) }
    }
    mutating func toggle(_ letter: String) {
        guard Country.letters.contains(letter) else { return }
        adapters = owned.contains(letter) ? owned.filter { $0 != letter } : owned + [letter]
        normalize()
    }
    func encoded() throws -> String { String(decoding: try JSONEncoder().encode(self), as: UTF8.self) }
    static func read(_ value: String?) throws -> Trip {
        guard let value else { return Trip() }
        var t = try JSONDecoder().decode(Trip.self, from: Data(value.utf8))
        t.normalize()
        return t
    }
}

enum Phase { case loading, live, failed, unsaved }
final class TripStore: ObservableObject {
    static let shared = TripStore()
    @Published var trip = Trip()
    @Published var phase = Phase.loading
    private var saving = false
    private let key = "plug-types.trip"
    init() { Task { @MainActor in await load() } }
    @MainActor func load() async {
        phase = .loading
        do {
            trip = try Trip.read(try await DM.storageGet(key))
            phase = .live
        } catch { phase = .failed }
    }
    func update(_ next: Trip) {
        guard phase == .live || phase == .unsaved else { return }
        trip = next
        guard !saving else { return }
        saving = true
        Task { @MainActor in
            defer { saving = false }
            do {
                repeat {
                    let snapshot = trip
                    try await DM.storageSet(key, snapshot.encoded())
                    if trip == snapshot { phase = .live; break }
                } while true
            } catch { phase = .unsaved }
        }
    }
    func display(_ preview: Bool, _ state: PreviewState?, _ example: String?) -> (Trip, Phase) {
        guard preview else { return (trip,phase) }
        if state == .empty { return (Trip(),.live) }
        if state == .loading { return (Trip(),.loading) }
        if state == .failed { return (Trip(),.failed) }
        var t = Trip(home:"United States",destination:example == "Fits" ? "Japan" : "United Kingdom",adapters:["F","I"])
        switch example {
        case "British": t = Trip(home:"United Kingdom",destination:"Australia")
        case "Australian": t = Trip(home:"Australia",destination:"New Zealand")
        case "Italy": t = Trip(home:"France",destination:"Italy",plug:"C",socket:"L")
        case "Grounded": t = Trip(home:"Canada",destination:"United States",plug:"B")
        default: break
        }
        t.normalize()
        return (t,.live)
    }
}
