import Foundation
import Combine
import DockMagicKit

struct Clue {
    let category: String
    let word: String
    let hint: String
    static let vowels = "AEIOU"
    var answer: String { word.filter { Self.vowels.contains($0) } }
    static let list: [Clue] = [
        ("Animal","Raccoon=Masked trash raider|Flamingo=Pink wader|Giraffe=Tall tree browser|Otter=Cracks shells with rocks|Penguin=Flightless swimmer|Kangaroo=Carries a joey|Elephant=Has a trunk|Octopus=Eight arms|Tiger=Striped cat|Zebra=Striped grazer"),
        ("Snack","Popcorn=Movie treat|Ice cream=Served in a cone|Pretzel=Salty knot|Cupcake=Frosted mini dessert|Cookie=May have chips|Nachos=Chips under cheese|Hot dog=Served in a bun|Brownie=Chocolate square|Doughnut=Glazed ring|Peanuts=Often sold in shells"),
        ("In space","Moonlight=Reflected sunlight|Saturn=Famous for rings|Comet=Has a glowing tail|Black hole=Traps even light|Galaxy=A family of stars|Asteroid=Rock in orbit|Neptune=Eighth planet|Rocket=Launch vehicle|Eclipse=Shadow in the sky|Milky Way=Our home galaxy"),
        ("Music","Piano=Has 88 keys|Guitar=Often six strings|Drum kit=Includes cymbals|Violin=Under the chin|Trumpet=Brass with valves|Flute=Held sideways|Ukulele=Four strings|Melody=A tune to hum|Opera=Sung drama|Bagpipes=Air stored in a sack"),
        ("Outdoors","Waterfall=A river takes a leap|Volcano=Can erupt|Sand dune=Hill shaped by wind|Forest=Many trees|Mountain=Climb to the summit|River=Flows to the sea|Cave=Underground chamber|Glacier=Slow stream of ice|Desert=Very little rain|Island=Surrounded by water"),
        ("On the move","Bicycle=Pedal power|Sailboat=Runs on wind|Train=Runs on rails|Scooter=Kick to ride|Airplane=Has wings|Taxi=Pay the fare|Subway=Underground ride|Cable car=Pulled by a wire|Ferry=Crosses water|Tractor=Pulls a plow"),
        ("At home","Mirror=Shows your reflection|Teapot=Has a spout|Sofa=Seats several|Blanket=Cozy cover|Doorbell=Announces guests|Bookshelf=Holds stories|Pillow=Rest your head|Curtain=Draw it for privacy|Toaster=Browns bread|Bathtub=Take a soak"),
        ("Weather","Rainbow=Colors after rain|Thunder=Follows a flash|Snowflake=Six icy arms|Tornado=Twisting funnel|Sunshine=Brightens the day|Drizzle=Light rain|Heat wave=Days of high temps|Hailstorm=Ice falls from above|Fog=Cloud at ground level|Blizzard=Wind and heavy snow"),
        ("Fruit","Banana=Yellow crescent|Apple=Core with seeds|Kiwi=Fuzzy brown skin|Peach=Fuzzy stone fruit|Pineapple=Spiky crown|Mango=Tropical golden flesh|Lemon=Sour citrus|Cherry=Often sold in pairs|Grape=Grows in bunches|Coconut=Hard shell with milk"),
        ("Playtime","Kite=Flies on a string|Teddy bear=Stuffed friend|Puzzle=Pieces fit together|Jump rope=Skip over it|Marbles=Small glass balls|Chess=Protect your king|Toy train=Tiny tracks|Balloon=Inflate for a party|Dollhouse=Tiny rooms|Seesaw=Up and down in pairs")
    ].flatMap { category, entries in
        entries.split(separator:"|").map { item in
            let parts = item.split(separator:"=")
            return Clue(category:category, word:parts[0].uppercased(), hint:String(parts[1]))
        }
    }
}

struct Round: Codable, Equatable {
    static func day(_ date: Date = Date(), zone: TimeZone = .current) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let local = cal.dateComponents([.year,.month,.day],from:date)
        cal.timeZone = TimeZone(secondsFromGMT:0)!
        return Int(cal.date(from:local)!.timeIntervalSince1970 / 86400) + 719163
    }
    var date = day()
    var streak = 0
    var results = [Bool]()
    var draft = ""
    var misses = 0
    var hinted = false
    var revealed = false
    var index: Int { max(0,results.count - (revealed ? 1 : 0)) }
    var finished: Bool { results.count == 10 && !revealed }
    var clue: Clue {
        let group = (date % 10 + index * 3) % 10
        return Clue.list[group * 10 + (date / 10 + date % 10 * 3 + group * 7) % 10]
    }
    mutating func rollover(_ today:Int) {
        guard today != date else { return }
        let carry = today == date + 1 && results.count == 10
        self = Round(date:today, streak:carry ? streak : 0)
    }
    mutating func type(_ input:String) {
        guard !finished && !revealed else { return }
        draft = String(input.filter { $0.isASCII }.uppercased().filter { Clue.vowels.contains($0) }.prefix(clue.answer.count))
    }
    mutating func submit() {
        guard !finished else { return }
        if revealed {
            draft = ""
            misses = 0
            hinted = false
            revealed = false
            return
        }
        guard draft.count == clue.answer.count else { return }
        let won = draft == clue.answer
        if !won { misses += 1; draft = "" }
        if won || misses == 3 {
            results.append(won)
            revealed = true
            if results.count == 10 { streak += 1 }
        }
    }
    func encoded() throws -> String { String(decoding:try JSONEncoder().encode(self),as:UTF8.self) }
    static func restore(_ string:String) throws -> Round {
        let r = try JSONDecoder().decode(Self.self,from:Data(string.utf8))
        guard (1...10000000).contains(r.date), (0...10000000).contains(r.streak), r.results.count <= 10,
              !r.revealed || !r.results.isEmpty, (0...(r.revealed ? 3 : 2)).contains(r.misses),
              r.draft.count <= r.clue.answer.count, r.draft.allSatisfy({Clue.vowels.contains($0)})
        else { throw CocoaError(.coderReadCorrupt) }
        return r
    }
}

final class Den: ObservableObject {
    static let shared = Den()
    @Published var game = Round()
    @Published var ready = false
    @Published var failed = false
    @Published var unsaved = false
    private var saving = false
    private var bag = Set<AnyCancellable>()
    init() {
        for event in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for:event).receive(on:RunLoop.main).sink { [weak self] _ in self?.edit { _ in } }.store(in:&bag)
        }
        Task { await load() }
    }
    @MainActor func load() async {
        failed = false
        do {
            if let value = try await DM.storageGet("vowel-thief-round") { game = try Round.restore(value) }
            ready = true
            edit { _ in }
        } catch { failed = true }
    }
    func edit(_ change:(inout Round)->Void) {
        guard ready else { return }
        var next = game
        let today = Round.day()
        if next.date != today { next.rollover(today) } else { change(&next) }
        guard next != game || unsaved else { return }
        game = next
        if !saving {
            saving = true
            Task { @MainActor in
                defer { saving = false }
                do {
                    while true {
                        let snapshot = game
                        try await DM.storageSet("vowel-thief-round",try snapshot.encoded())
                        unsaved = false
                        if snapshot == game { break }
                    }
                } catch { unsaved = true }
            }
        }
    }
}
