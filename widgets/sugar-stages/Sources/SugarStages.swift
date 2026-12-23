import DockMagicKit
import SwiftUI

struct SugarStages: DockWidget {
    let id = "sugar-stages"
    let name = "Sugar Stages"
    let symbol = "thermometer.medium"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Hard crack","Thread","Soft ball","Hard ball","Soft crack"] }
    var popupSizing: PopupSizing {
        let size = CGSize(width: 604, height: 464)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c: TileContext) -> some View { SugarTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SugarPanel(c:c) }
}

enum Stage: String, Codable, CaseIterable {
    case thread = "Thread", soft = "Soft ball", firm = "Firm ball", hard = "Hard ball", bend = "Soft crack", snap = "Hard crack"
    var info: (low:Int, high:Int, test:String, food:String) {
        switch self {
        case .thread: (106,112,"Fine strands dissolve in the water.","Dessert syrups")
        case .soft: (112,116,"A soft ball flattens when lifted out.","Fudge, fondant")
        case .firm: (118,120,"The ball holds its shape but yields to a squeeze.","Chewy caramels")
        case .hard: (121,130,"A stiff ball deforms only with firm pressure.","Nougat, marshmallows")
        case .bend: (132,143,"Strands bend a little before they break.","Saltwater taffy")
        case .snap: (146,154,"Glasslike shards snap without bending.","Brittle, lollipops")
        }
    }
    var middle: Double { Double(info.low+info.high)/2 }
}

struct Recipe: Equatable {
    var target: Stage?
    var metres = ""
    var fahrenheit = false
    var reading: Double?
    var unit: String { fahrenheit ? "°F" : "°C" }
    static func altitude(_ text:String) -> Int? {
        let clean = text.trimmingCharacters(in:.whitespacesAndNewlines)
        if clean.isEmpty { return 0 }
        guard let n = Int(clean), (-500...9000).contains(n) else { return nil }
        return n
    }
    var valid: Bool { Self.altitude(metres) != nil }
    func degrees(_ base:Double) -> Int {
        let corrected = base - Double(Self.altitude(metres) ?? 0)/300
        let result = fahrenheit ? corrected * 1.8 + 32 : corrected
        return result.isFinite && abs(result)<10000 ? Int(result.rounded()) : 0
    }
    func range(_ stage:Stage) -> String {
        "\(degrees(Double(stage.info.low)))–\(degrees(Double(stage.info.high)))\(unit)"
    }
    mutating func select(_ stage:Stage?) { target = stage; reading = stage?.middle }
    mutating func drag(_ fraction:Double) {
        guard fraction.isFinite else { return }
        let low = degrees(106), high = degrees(154)
        let value = low + Int((min(1,max(0,fraction))*Double(high-low)).rounded())
        let celsius = fahrenheit ? (Double(value)-32)/1.8 : Double(value)
        reading = min(154,max(106,celsius + Double(Self.altitude(metres) ?? 0)/300))
    }
    var matches: [Stage] {
        guard let reading else { return [] }
        return Stage.allCases.filter { (degrees(Double($0.info.low))...degrees(Double($0.info.high))).contains(degrees(reading)) }
    }
    var shape: Stage? {
        guard let reading else { return nil }
        if let target, matches.contains(target) { return target }
        return matches.last ?? Stage.allCases.last(where:{ Double($0.info.low)<=reading })
    }
    struct Record: Codable {
        var target:String?
        var metres:String?
        var fahrenheit:Bool?
        var reading:Double?
    }
    func encoded() throws -> String {
        String(decoding:try JSONEncoder().encode(Record(target:target?.rawValue,metres:metres,fahrenheit:fahrenheit,reading:reading)),as:UTF8.self)
    }
    static func restore(_ string:String) throws -> Recipe {
        let r = try JSONDecoder().decode(Record.self,from:Data(string.utf8))
        let stage = r.target.flatMap(Stage.init(rawValue:))
        return Recipe(target:stage,metres:r.metres ?? "",fahrenheit:r.fahrenheit ?? false,
                      reading:r.reading.flatMap { (106...154).contains($0) ? $0 : nil } ?? stage?.middle)
    }
}

enum Status { case ready, loading, failed, unsaved }
struct Kitchen {
    var recipe = Recipe()
    var status = Status.ready
    var busy: Bool { status == .loading || status == .failed }
    var hint:String {
        switch status {
        case .loading: "Loading…"
        case .failed: "Tap to retry"
        case .unsaved: "Unsaved"
        case .ready: recipe.valid ? "Pick stage" : "Altitude"
        }
    }
    static func sample(_ state:PreviewState?,_ example:String?) -> Kitchen {
        if state == .empty { return Kitchen() }
        if state == .failed { return Kitchen(status:.failed) }
        if state == .loading { return Kitchen(status:.loading) }
        var r = Recipe()
        r.select(example.flatMap(Stage.init(rawValue:)) ?? .firm)
        if r.target == .snap { r.fahrenheit = true; r.metres = "600" }
        return Kitchen(recipe:r)
    }
}

@MainActor final class Pantry: ObservableObject {
    static let shared = Pantry()
    @Published var kitchen = Kitchen(status:.loading)
    private let key = "sugar-stages.settings"
    private var writing = false
    init() { load() }
    func load() {
        kitchen.status = .loading
        Task {
            do {
                let saved = try await DM.storageGet(key)
                kitchen = Kitchen(recipe:try saved.map(Recipe.restore) ?? Recipe())
            } catch { kitchen.status = .failed }
        }
    }
    func update(_ r:Recipe) {
        guard !kitchen.busy else { return }
        kitchen.recipe = r
        guard !writing else { return }
        writing = true
        Task {
            defer { writing = false }
            while true {
                let current = kitchen.recipe
                do {
                    try await DM.storageSet(key,try current.encoded())
                    kitchen.status = .ready
                } catch { kitchen.status = .unsaved }
                if current == kitchen.recipe { break }
            }
        }
    }
}
