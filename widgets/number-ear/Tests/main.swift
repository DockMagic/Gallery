import Foundation

let price = Lesson.prices
expect(price.parse("3750") == "3750", "Digits are cents")
expect(price.parse("37,50") == "3750", "French decimal comma")
expect(price.parse("37.5") == "3750", "Missing trailing zero")
expect(price.display("5") == "€0.05", "Five cents")
expect(price.display("1200") == "€12.00", "Show whole euros with both zeros")
expect(price.parse("99.99") == "9999" && price.parse("100.00") == nil, "Price boundaries")
expect(price.parse("١٢٫٣٤") == "1234", "Decimal digits from other keyboards")
expect(price.parse("1.2.3") == nil && price.parse("1.234") == nil, "Reject malformed prices")
expect(price.parse("-20") == nil && price.parse("12e3") == nil && price.parse("  ") == nil, "No negatives, exponents or blanks")
expect(price.parse(String(repeating:"9",count:100000)) == nil, "Huge input cannot overflow")
expect(Lesson.small.parse("0") == "0" && Lesson.small.parse("20") == "20" && Lesson.small.parse("21") == nil, "Small range includes endpoints")
expect(Lesson.hundred.parse("100") == "100" && Lesson.hundred.parse("101") == nil, "Hundred boundary")
expect(Lesson.years.parse("1999") == "1999" && Lesson.years.parse("99") == nil, "Year length")
expect(Lesson.phone.parse("01 02 03 04 05") == "0102030405", "Preserve leading zeros")
expect(Lesson.phone.parse("123456789") == nil && Lesson.phone.parse("12345678900") == nil, "Ten digits only")
expect(Lesson.phone.display("0102030405") == "01 02 03 04 05", "Phone pairs")
expect(Lesson.phone.speech("0102030405",language:"fr-FR") == "zéro un, zéro deux, zéro trois, zéro quatre, zéro cinq", "French phone pairs read the zero")
expect(Lesson.hundred.speech("70",language:"fr-FR") == "soixante-dix", "French seventy")
expect(Lesson.hundred.speech("80",language:"fr-FR") == "quatre-vingts", "French eighty")
expect(Lesson.hundred.speech("90",language:"fr-FR") == "quatre-vingt-dix", "French ninety")
expect(price.speech("1205",language:"fr-FR") == "douze euros et cinq centimes", "Euros with single digit cents")
expect(price.speech("101",language:"en-US") == "one euro and one cent", "Singular currency units")
expect(Lesson.years.speech("2000",language:"fr-FR") == "deux mille", "Year two thousand")
for lesson in Lesson.allCases {
    let batch = lesson.generate()
    expect(batch.count == 10 && Set(batch).count == 10 && batch.allSatisfy({ lesson.parse($0) == $0 }), "Ten distinct playable prompts for \(lesson.title)")
    if lesson == .years { expect(batch.allSatisfy({ (1900...2099).contains(Int($0) ?? 0) }), "Year limits") }
    if lesson == .hundred {
        expect(["7","8","9"].allSatisfy { d in batch.contains { $0.count == 2 && $0.hasPrefix(d) } }, "Include every difficult decade")
    }
}

var r = Record()
r.start(.small,review:true)
expect(r.session == nil, "Empty review does not start")
r.session = Session(prompts:["70","80","90","45","11","5","2","31","32","60"])
r.session?.draft = "70"
r.check(.hundred,elapsed:3.22)
expect(r.streak == 1 && r.best == 3.22 && r.session?.feedback == true, "Correct answer increments streak")
r.check(.hundred,elapsed:0.1)
expect(r.session?.answers.count == 1 && r.best == 3.22, "Double submit ignored")
r.session?.feedback = false
r.session?.draft = "not a number"
r.check(.hundred,elapsed:0.01)
expect(r.session?.answers.count == 1 && r.streak == 1, "Invalid answer costs no points")
for answer in ["70","80","45","11","5","2","31","32","60"] {
    r.session?.feedback = false
    r.session?.draft = answer
    r.check(.hundred,elapsed:answer == "11" ? 2.43 : 4)
}
expect(r.streak == 7 && r.best == 2.43, "Streak resets and best improves")
expect(r.session?.score == 8 && r.session?.done == true && r.lastRound.count == 10, "Round ends after ten answers")
expect(r.confusions["80 → 70"] == 1 && r.confusions["90 → 80"] == 1, "Tens substitutions")
r.start(.hundred,review:true)
expect(r.session?.prompts == ["80","90"], "Replay just the misses in order")
r.session?.draft = "80"
r.check(.hundred,elapsed:0.1)
expect(r.streak == 7 && r.best == 2.43 && r.lastRound.count == 10, "Review cannot inflate records")
expect(elapsedText(2.43) == "2.4 s" && elapsedText(125) == "2.1 min", "Consistent time rounding")
var timer = AnswerClock()
let t0 = SuspendingClock.now
timer.begin(now:t0)
timer.begin(now:t0.advanced(by:.seconds(1)))
expect(timer.end(now:t0.advanced(by:.seconds(3))) == 3, "Replaying does not restart the clock")
expect(timer.end() == nil, "Suspended question cannot earn a time")
let formatter = ISO8601DateFormatter()
for (from,to) in [("2024-02-29T23:59:59Z","2024-03-01T00:00:01Z"), ("2025-12-31T23:59:59Z","2026-01-01T00:00:01Z")] {
    let start = formatter.date(from:from) ?? .distantPast
    let end = formatter.date(from:to) ?? .distantPast
    timer.begin(now:t0)
    expect(timer.end(now:t0.advanced(by:.seconds(end.timeIntervalSince(start)))) == 2, "Midnight across \(from) counts two seconds")
}

var ledger = Ledger()
expect((try? ledger.save(Book())) == nil, "No writing before loading")
var book = (try? ledger.load(nil)) ?? Book()
expect(book.records.isEmpty && !book.record.played, "Fresh install has no examples")
book.level = .hundred
book.record = r
book.level = .phone
expect(!book.record.played, "Separate level records")
book.record.start(.phone)
book.record.session?.draft = "01 02"
let saved = try? ledger.save(book)
var reopened = Ledger()
let restored = try? reopened.load(saved)
expect(saved != nil && restored == book && restored?.record.session?.draft == "01 02", "Save, restart and read the exact book and draft")
book.language = "en-US"
expect(!book.record.played, "Separate language records")
expect((try? reopened.load("{")) == nil && (try? reopened.save(book)) == nil, "Read failure protects existing records")
expect((try? reopened.load(#"{"version":99}"#)) == nil && !reopened.canWrite, "Future saves stay intact")
let prior = try? reopened.load(#"{"version":1,"language":"fr-FR","level":"years","streak":8,"best":3.2}"#)
expect(prior?.record.streak == 8 && prior?.record.best == 3.2 && prior?.level == .years, "Migrate first-version records")
var malformed = Book()
malformed.record.session = Session(prompts:[])
expect((try? reopened.load(malformed.encoded())) == nil && !reopened.canWrite, "Corrupt empty session protected")

var overflowRecord = Record(streak:Int.max, session:Session(prompts:["3"],draft:"3"))
overflowRecord.check(.small,elapsed:.infinity)
expect(overflowRecord.streak == Int.max && overflowRecord.best == nil, "Extreme counters and nonfinite times stay safe")
var priceResult = Record(session:Session(prompts:["5"],draft:"0,05"))
priceResult.check(.prices,elapsed:1.5)
expect(priceResult.session?.score == 1 && priceResult.best == 1.5, "Decimal answers score in cents")
var firstMiss = Record(session:Session(prompts:["17"],draft:"7"))
firstMiss.check(.small,elapsed:1)
expect(firstMiss.confusions["10 → 0"] == 1 && firstMiss.best == nil, "Missed tens are reported as zero")
var phoneResult = Record(session:Session(prompts:["0102030405"],draft:"01 02 30 04 05"))
phoneResult.check(.phone,elapsed:8)
expect(phoneResult.confusions["0 → 3"] == 1 && phoneResult.confusions["3 → 0"] == 1, "Swapped telephone digits")
var cleared = restored ?? Book()
cleared.records.removeValue(forKey:cleared.key)
let clearedText = try? cleared.encoded()
let recovered = try? Book.read(clearedText)
expect(recovered?.record.session == nil && recovered?.records.count == 1, "Clear only the selected level and persist the removal")

// Years use the spoken calendar form for each language.
let yearExamples = [
    ("en-US","1900","nineteen hundred"),
    ("en-GB","1908","nineteen oh eight"),
    ("en-US","1998","nineteen ninety-eight"),
    ("en-US","2000","two thousand"),
    ("en-GB","2005","two thousand and five"),
    ("en-AU","2010","twenty ten"),
    ("en-US","2024","twenty twenty-four"),
    ("de-DE","1900","neunzehnhundert"),
    ("de-AT","1901","neunzehnhunderteins"),
    ("de-DE","1998","neunzehnhundertachtundneunzig"),
    ("de-DE","2005","zweitausendfünf"),
    ("nl-NL","1900","negentienhonderd"),
    ("nl-BE","1906","negentienhonderdzes"),
    ("nl-NL","1998","negentienhonderdachtennegentig"),
    ("nl-NL","2005","tweeduizend vijf"),
    ("fr-FR","1998","mille neuf cent quatre-vingt-dix-huit"),
    ("es-ES","1998","mil novecientos noventa y ocho"),
    ("it-IT","1998","millenovecentonovantotto"),
    ("pt-BR","1998","mil novecentos e noventa e oito"),
    ("zh-CN","1998","一九九八年"),
    ("zh-TW","2005","二零零五年"),
    ("ja-JP","1998","千九百九十八年"),
    ("ko-KR","1998","천구백구십팔년"),
    ("sv-SE","1998","nittonhundranittioåtta"),
    ("da-DK","1992","nitten hundrede og tooghalvfems"),
    ("nb-NO","1995","nitten hundre og nittifem")
]
for (tag, year, expected) in yearExamples {
    expect(Lesson.years.speech(year, language:tag) == expected, "\(tag) reads \(year) as \(expected)")
}
expect(Lesson.prices.speech("1998",language:"en-US") == "nineteen euros and ninety-eight cents", "Year rules leave prices alone")

// Reproducible draws exercise duplicates and repeated bands/endings.
struct PracticeRNG: RandomNumberGenerator {
    var state: UInt64 = 56
    var calls = 0
    mutating func next() -> UInt64 {
        defer { calls += 1 }
        if calls != 1 { state = state &* 6364136223846793005 &+ 1442695040888963407 }
        return state
    }
}
var priceRNG = PracticeRNG()
let drawnPrices = Lesson.prices.generate(using:&priceRNG).compactMap(Int.init)
expect(drawnPrices.count == 10 && Set(drawnPrices).count == 10 && priceRNG.calls > 10, "Repeat a price draw only on duplicate")
expect(Set(drawnPrices.map { $0 / 1000 }).count < 10, "Prices can share a ten-euro band")
expect(drawnPrices.allSatisfy { (1...9999).contains($0) }, "All random prices are positive and below a hundred euros")
var phoneRNG = PracticeRNG()
let drawnPhones = Lesson.phone.generate(using:&phoneRNG)
expect(drawnPhones.count == 10 && Set(drawnPhones).count == 10 && phoneRNG.calls > 10, "Repeat a phone draw only on duplicate")
expect(Set(drawnPhones.map { $0.suffix(1) }).count < 10, "Phone endings can repeat")
expect(drawnPhones.allSatisfy { $0.hasPrefix("0") && $0.count == 10 }, "Keep ten digits and the phone prefix")

var drawerRecord = Record(session:Session(prompts:["8","10","7"],draft:"8"))
expect(drawerRecord.session?.drawerOpen == false, "Closed while typing")
drawerRecord.check(.small,elapsed:3)
expect(drawerRecord.session?.drawerOpen == true, "Correct feedback opens the drawer")
drawerRecord.session?.feedback = false
expect(drawerRecord.session?.drawerOpen == false, "Next shuts the drawer")
drawerRecord.session?.draft = "9"
drawerRecord.check(.small,elapsed:3)
expect(drawerRecord.session?.drawerOpen == false, "Miss leaves drawer closed")
drawerRecord.session?.feedback = false
drawerRecord.session?.draft = "7"
drawerRecord.check(.small,elapsed:3)
expect(drawerRecord.session?.drawerOpen == true, "Correct final answer opens the drawer on the receipt")
drawerRecord.start(.small)
expect(drawerRecord.session?.drawerOpen == false, "Starting another round closes the drawer")
expect(firstMiss.session?.drawerOpen == false, "Final miss leaves drawer closed")
expect(r.session?.drawerOpen == true, "Correct review answer opens drawer without scoring")
