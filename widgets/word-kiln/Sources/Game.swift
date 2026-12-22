import SwiftUI
import Combine
import DockMagicKit

struct Rack: Codable {
    static let sets = "PAINTER ROASTED FLOWERS GARDENS PASTELS PLANETS CANDLES COASTED PICTURE THUNDER PLASTER JOURNEY BLANKET COMPANY STONIER MUSICAL OUTSIDE BRIGHTS COASTER".split(separator:" ").map(String.init).filter { Set($0).count == 7 }
    static let words = Set(sets + """
    KILN CLAY GLAZE FIRE HEAT POT HOT ASH EARTH STONE ROCK GOLD GLASS MUD SUN SAND SEA SKY WIND RAIN STAR MOON AIR
    PAINT PANT PANE PAN PIN PEN PIT PIE PAT PET PINT PAIR PINE PART PEAR PIER PRINT TRAP TRIP TRAIN RANT RATE RAT RIP RITE RIPE RAP TIE TIP TAP TEA TAN TIN TEAR TIRE TAR NET NAP NIP ANT ATE ART ARE APT EAR EAT ERA IRE INERT INTER RETAIN RETINA PARENT PIRATE REPAINT NIT RATE TAPE PATE TIER NEAR EARN
    ROAST ROAD RODE ROSE REST RED READ ROD ROT RAT ROD TOE TOES TORE TORN TOAD TEAS TREAD TRADE STORE STORED STARE START SORT SORE SWORD SAD SAT SET SEAT SODA SEA EAST EARS EATS DATE DATES DOT DOE DOSE DARE DEAR DRAT DART DARTS ADS OAR OAT OATS ORE ORES ASTER
    FLOWER FLOWS FLOW LOW LOWER SLOW SOWER SEW SOW WOE WORE ROW ROWS OWL OWLS WOLF WOLVES FOE FOR FOUR FLEW FEW FOWL FROST FROZE FORE FOES ELF FLOE REF LOSE LOSER ROLES ROLE OWE OWES LORE SELF
    GARDEN GRADE GRADES GRAND RANGE RANGES ANGER DANGER DANGERS DARN DARE DEAN DEAR AGE AGES AGED AND END ENDS GAS SAG SAD SAGE SAND SEND REND RAG RAN RAGE DRAG DRAGS DEN DENS GEAR GEARS GREEN EGG GRIN GAIN RING
    PLANET PLAN PLANE PLANT PETAL LATE PLATE PLEAT LEAP PEAL LANE LEAN LENT LEND TALE TEAL TALES SALT SEAL SALE SLAP LAP PAL ALE LET EEL LEAST SLATE STEAL STALE TALES PAST PASTE PALE PEAS PEA EAT PLEASE PANEL PLANES PLANTS PETALS PLATES PALES PAUSE PULSE
    CANDLE DANCE LACE LACES CANE CAN CANS SCAN CLEAN CLEANS LANCE SAND DEAL LEAD DALE LAND LANDS SCALE LACED CASE CASED SAD CAKE CALL SEALED CLAN SEND SLED SLIDE SLID SIDE SAID SAIL LAID
    COAST COAT COATS CAST COST CAT CATS ACT ACTS ACE ACES CODE CODES COD COT CUT CUTE DUST DUE TEAS EASE ACED EAST SECT SEED
    ICE PRICE CURE RICE EPIC RIPE TRUCE CITE CUE CUP PURE PUT PIE TIE PIT PET TIP RIP TRIP TRUE RUE TIRE CUT RUT CUTE CRY CITY CREW
    UNDER HUNT HUNTER HURT HUT HUE HER HEN THEN THE TEN TEND TUNE TURN TUNED RUN RUNT RUDE NUDE DUNE NUT DUE DUET DENT NET RED RENT TRUE HIDE HIT HAT HARE HEART TEAR TEAR HEAR HARD HEAD
    PASTEL MASTER PEARL PLATE STAPLE PLEAS ALERT ALTER LATER STARE TEARS RATES STAR EARL REAL REAP SPARE SPEAR PEARS PARSE PARE PARTS TRAPS STRAP TAPER TAPE TAPS SAT LAP LAST PEST STEP BEST REST LEST LESS LETS SLAT
    JOY JOURNEY JURY JOE JET URN YEN YOU YOUR OUR ONE RUN ROE RYE YON NOR YET YES RUE ENJOY NOSE ROPE OPEN ONCE EON SON SOON
    BANK BAKE BAKED LAKE TAKE TAKEN TALE TALK BEAT BEAN BEAK BENT BELT BAT BET BAN ABLE ANT ANT TAN TEA TEN NET TEAK TANK LATE LANE LEAK LEAN BALE BLANK BLACK BACK BENCH BLUE BIRD BITE BAD BED BIG BAG
    COPY CAMP CAP CAN PAN MAN MANY MAY MAP MOAN MOON PAY PONY COMA CON YAM ANY NAP WAY DAY PLAY GAME NAME MADE MAD MIND MINE MORE MOST MOVE COME SOME SAME HOME HOPE HAND MAN MAIN MAIL MET MAT MEAT TEAM TIME
    TONE TONES NOTE NOTES STONE STORE SIRE SINE SITE SIT SIN SET SON NEST SENT RISE RISEN ROSE NOISE TIN TIE TIRES TIES INTO IRON IRONS ORE SORT TORN TEN NET TOE ONE ONES ION RINSE INSERT INSET TIRE NOSE
    MUSIC CLAIM CALM CLAM SLIM SUM LAM AIM AIL MAIL SAIL LAIC LIMA CAM SCAM SAC SLAM ALUM AMUSING MUSE
    OUT USE USED DUO DUET TIDE TIED SIDE DIE DOES SUIT SUITED STUDIO STUD DUST DOUSE OUST SUE SIT SET SOD DOE DOTE DOSE TOES TIES TOSS
    BRIGHT RIGHT RIGHTS SIGHT SIGH THIS HIS HIT HITS BIT BITS BIG RIG GIST GRIT SHIRT STIR RIB BIRTH HIGH LIGHT NIGHT MIGHT THIN THING
    CREATE TRACE REACT CARE RACE CART CARS CAR SCAR CORE SCORE SOAR ROSE OAR RATE TEAR EARS SEAT OATS COAT SECTOR ACTOR ACTORS CRATE CATER CRAFT
    DOG GOD LOG FOG HOG CAT HEN MEN TEN RED FED LED WET YET GET LET SET MET BET PET NET VET FIT FAT FAR BAR WAR WAS HAS HAD DID DIG FIG PIG WIG WIN BIN FIN FAN FUN RUN BUN GUN BUG RUG MUG HUG BUS BUT NUT PUT TOP POP HOP STOP SHOP SHIP LIP SIP ZIP DIP BAD PAD SAD LAD ADD OLD COLD SOLD FOLD HOLD TOLD WILD TILE LINE FINE FIND KIND KING LOVE LIVE GIVE FIVE DIVE DRIVE
    """.uppercased().split(whereSeparator: { $0.isWhitespace }).map(String.init))
    static let playable = words.sorted().filter { Set($0).count == $0.count }
    var letters: [String]
    var cool = Set<Int>()
    var draft = [Int]()
    var score = 0
    var seed: Int
    init(_ n:Int) {
        seed = n
        letters = Self.sets[n % Self.sets.count].map(String.init)
        for i in 1..<7 { let j = draw(i+1); letters.swapAt(i,j) }
    }
    mutating func draw(_ count:Int) -> Int {
        seed = (seed * 48271 + 1) % 2147483647
        return seed % count
    }
    var word:String { draft.map { letters[$0] }.joined() }
    var points:Int { draft.count * draft.count }
    mutating func type(_ input:String) -> Bool {
        guard input.utf8.count == 1, let i = letters.firstIndex(of:input.uppercased()), !draft.contains(i) else { return false }
        draft.append(i)
        return true
    }
    mutating func fire() -> Set<Int>? {
        guard Self.words.contains(word) else { return nil }
        let spent = cool.intersection(draft)
        cool.formSymmetricDifference(draft)
        score += points
        draft = []
        guard !spent.isEmpty else { return spent }
        // Keep a playable word on the rack even when only one tile breaks.
        let kept = Set(letters.indices.filter { !spent.contains($0) }.map { letters[$0] })
        let pool = "AEIOUNRSTLDCMPHGBYFWK".map(String.init).filter { !letters.contains($0) }
        var choices = [[String]]()
        for w in Self.playable {
            let missing = w.map(String.init).filter { !kept.contains($0) }
            if !missing.isEmpty && missing.count <= spent.count && missing.allSatisfy(pool.contains) {
                choices.append(missing)
            }
        }
        // If no different letter works, re-fire the original letters on new clay.
        var fresh = choices.isEmpty ? spent.sorted().map { letters[$0] } : choices[draw(choices.count)]
        while fresh.count < spent.count {
            let options = pool.filter { !fresh.contains($0) }
            let vowels = options.filter { "AEIOU".contains($0) }
            let list = kept.union(fresh).filter { "AEIOU".contains($0) }.count < 2 && !vowels.isEmpty ? vowels : options
            fresh.append(list[draw(list.count)])
        }
        for (i,l) in zip(spent.sorted(),fresh) { letters[i] = l }
        return spent
    }
}
struct Journal: Codable {
    static func date(_ now:Date = Date(), zone:TimeZone = .current) -> Int {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        let d = cal.dateComponents([.year,.month,.day],from:now)
        return d.year! * 10000 + d.month! * 100 + d.day!
    }
    var day:Int
    var daily:Rack
    var play = Rack(Int.random(in:1...9999999))
    var free = false
    var best = [String]()
    init(_ day:Int) { self.day = day; daily = Rack(day) }
    var rack:Rack {
        get { free ? play : daily }
        set { if free { play = newValue } else { daily = newValue } }
    }
    mutating func rollover(_ next:Int) {
        if next != day { day = next; daily = Rack(day) }
    }
    mutating func submit() -> Set<Int>? {
        let word = rack.word
        guard let spent = rack.fire() else { return nil }
        best.removeAll { $0 == word }
        best.insert(word,at:0)
        best = Array(best.sorted { $0.count > $1.count }.prefix(3))
        return spent
    }
}
final class Studio: ObservableObject {
    static let shared = Studio()
    @Published var book = Journal(Journal.date())
    @Published var ready = false
    @Published var failed = false
    private var saves: Task<Void,Never>?
    private var token:AnyCancellable?
    init() {
        token = NotificationCenter.default.publisher(for:.NSCalendarDayChanged).receive(on:RunLoop.main).sink { [weak self] _ in self?.check() }
        Task { await load() }
    }
    @MainActor func load() async {
        do {
            if let raw = try await DM.storageGet("kiln") {
                book = try JSONDecoder().decode(Journal.self,from:Data(raw.utf8))
            }
            failed = false
            ready = true
            check()
        } catch { failed = true }
    }
    func check() {
        if ready && book.day != Journal.date() { book.rollover(Journal.date()); save() }
    }
    func save() {
        guard let data = try? JSONEncoder().encode(book) else { return }
        let last = saves
        saves = Task { @MainActor in
            await last?.value
            do { try await DM.storageSet("kiln",String(decoding:data,as:UTF8.self)); failed = false }
            catch { failed = true }
        }
    }
}
