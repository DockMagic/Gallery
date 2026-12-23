import Foundation

let fresh = Game()
var untouched = fresh
let earlyHome = untouched.home()
expect(!untouched.canHeadHome && earlyHome == nil && untouched == fresh, "Head home cannot consume a fresh outing")
expect(fresh.empty && fresh.history.isEmpty && fresh.record == nil, "first run has no scores")
expect(fresh.jar == 0 && fresh.apron == 0 && fresh.outing == 1, "begin on outing one")
expect(fresh.deck.count == 30 && fresh.deck.filter { $0 == 0 }.count == 6, "30 cards with six clouds")
expect((1...5).map { v in Game.bag.filter { $0 == v }.count } == [5,5,4,5,5], "specified balanced berry distribution")
expect(Game.bag.reduce(0,+) == 72, "5 + 10 + 12 + 20 + 25 is 72")
expect(Game.berries(0) == "0 berries", "zero berries")
expect(Game.berries(1) == "1 berry", "one berry")
expect(Game.berries(2) == "2 berries", "two berries")

let reference = Date(timeIntervalSince1970: 1704067200)
var testCalendar = Calendar(identifier:.gregorian)
testCalendar.timeZone = TimeZone(secondsFromGMT:0) ?? .current
expect(Game.dateLabel(reference,now:reference,calendar:testCalendar) == "Today", "today at New Year")
expect(Game.dateLabel(reference.addingTimeInterval(-1),now:reference,calendar:testCalendar) == "Yesterday", "a second before New Year")
expect(Game.dateLabel(reference,now:reference.addingTimeInterval(-1),calendar:testCalendar) == "Tomorrow", "a second into the next year")
let march = Date(timeIntervalSince1970:1709251200)
expect(Game.dateLabel(march.addingTimeInterval(-1),now:march,calendar:testCalendar) == "Yesterday", "February 29 at midnight boundary")
expect(Game.dateLabel(reference,now:march,calendar:testCalendar) == "Jan 1", "old score shows month and day")
expect(Game.dateLabel(reference.addingTimeInterval(-86400),now:march,calendar:testCalendar) == "Dec 31, 23", "prior year stays in the past")

var start = Game(deck:Game.bag)
start.deck.swapAt(0,6) // 1, cloud, cloud
start.deck.swapAt(2,29) // 1, cloud, 5, cloud
let first = start.pick(at:reference)
expect(first == .pick(1) && start.jar == 0 && start.apron == 1, "first berry is unsafe")
expect(start.canHeadHome, "a first berry unlocks Head home")
let firstCloud = start.pick(at:reference)
expect(firstCloud == .cloud && start.warning && start.left == 28 && start.apron == 1, "a single cloud costs nothing")
expect(start.deck.dropFirst(2).filter { $0 == 0 }.count == 5, "five clouds left out of 28")
let more = start.pick(at:reference)
expect(more == .pick(5) && start.apron == 6 && start.warning, "1 + 5 still at risk")
let savedRound = start
let rain = start.pick(at:reference)
expect(rain == .rain(6) && start.apron == 0 && start.jar == 0, "second cloud loses all six")
expect(!start.warning && start.left == 30 && start.outing == 2 && start.valid, "refill after rain")
var bank = savedRound
let banked = bank.home(at:reference)
expect(banked == .home(6) && bank.jar == 6 && bank.apron == 0, "banking saves all six")
expect(bank.left == 30 && !bank.warning && bank.history.count == 1, "refill after walking home")
let afterPour = bank
let secondHome = bank.home()
expect(!bank.canHeadHome && secondHome == nil && bank == afterPour, "a repeated Head home after pouring leaves the entire game unchanged")
bank.deck = Game.bag
_ = bank.pick()
let downpour = bank.pick()
expect(downpour == .rain(0) && bank.jar == 6 && bank.outing == 3, "rain on an empty apron cannot touch the jar")
let afterShower = bank
let skip = bank.home()
expect(!bank.canHeadHome && skip == nil && bank == afterShower, "Head home after rain cannot skip the next outing")
bank.deck = Game.bag
let openingCloud = bank.pick()
expect(openingCloud == .cloud && bank.apron == 0 && bank.canHeadHome, "the first cloud counts as a draw even with an empty apron")
let leaveAfterCloud = bank.home()
expect(leaveAfterCloud == .home(0) && bank.jar == 6 && bank.outing == 4, "leaving after one cloud ends exactly one outing")
let warningPreview = Table.example(nil,nil)
expect(warningPreview.game.warning && warningPreview.game.apron == 14, "the warning example has fourteen berries at risk")
var maxDraw = Game(deck:Array(Game.bag.reversed()),drawn:24)
expect(maxDraw.apron == 72 && maxDraw.left == 6 && !maxDraw.warning, "all 24 berry cards")
_ = maxDraw.pick()
expect(maxDraw.left == 5 && maxDraw.warning && maxDraw.apron == 72, "last five cards guarantee rain")
let last = maxDraw.pick()
expect(last == .rain(72) && maxDraw.left == 30, "card 26 ends the outing safely for the deck")
var perfect = Game()
for _ in 1...7 {
    perfect.deck = Array(Game.bag.reversed())
    for _ in 0..<24 { _ = perfect.pick(at:reference) }
    _ = perfect.home(at:reference)
}
expect(perfect.jar == 504 && perfect.record == 504 && perfect.ended, "seven perfect outings, 7 times 72")
let end = perfect
let extraPick = perfect.pick()
let extraHome = perfect.home()
expect(extraPick == nil && extraHome == nil && perfect == end, "no eighth outing")
perfect.replay()
expect(perfect.record == 504 && perfect.jar == 0 && !perfect.ended, "replay retains best only")
expect(!perfect.canHeadHome && perfect.home() == nil, "replay needs its own first draw")
for _ in 0..<7 {
    perfect.deck = Array(Game.bag.reversed())
    _ = perfect.pick()
    _ = perfect.home()
}
expect(perfect.ended && perfect.record == 504 && perfect.jar == 35, "banking one five per outing preserves the higher record")
var zero = Game()
for _ in 0..<7 {
    zero.deck = Game.bag
    _ = zero.pick()
    _ = zero.home()
}
expect(zero.record == 0 && zero.ended && !zero.empty,"a finished zero is distinct from no score")
var malformed = Game(deck:[])
expect(malformed.pick() == nil && !malformed.valid, "empty bag rejected")
malformed = Game(deck:Game.bag,drawn:Int.max)
expect(!malformed.valid && malformed.pick() == nil, "huge draw count rejected")
malformed.drawn = -1
expect(!malformed.valid && malformed.home() == nil, "negative draw count rejected")
malformed.drawn = 2
expect(!malformed.valid, "two unresolved clouds rejected")
malformed = Game(history:[Outing(amount:Int.max,rainy:false)])
expect(!malformed.valid, "absurd totals cannot enter storage")
malformed = Game(record:505)
expect(!malformed.valid, "record limited to seven outings")
malformed = Game(deck:Array(repeating:1,count:30))
expect(!malformed.valid, "wrong card counts rejected")

var storage = GameStore()
expect((try? storage.save(savedRound)) == nil, "never write before reading")
do {
    let empty = try storage.read(nil)
    expect(empty.empty && storage.canWrite,"absent save opens a fresh game")
    let text = try storage.save(savedRound)
    var reopened = GameStore()
    var resume = try reopened.read(text)
    expect(resume == savedRound, "save and read back full deck, draw index, date and game")
    let resumedDraw = resume.pick()
    expect(resumedDraw == .rain(6), "resume preserves the next card")
    let finished = try storage.save(end)
    let result = try reopened.read(finished)
    expect(result == end && result.record == 504 && result.ended, "finished game and record round trip")
    let legacy = String(decoding:try JSONEncoder().encode(savedRound),as:UTF8.self)
    let migrated = try storage.read(legacy)
    expect(migrated == savedRound, "older unversioned save reads unchanged")
    let future = "{\"version\":2,\"game\":" + legacy + "}"
    expect((try? storage.read(future)) == nil && !storage.canWrite, "unknown version protected")
    expect((try? storage.save(fresh)) == nil, "failed read closes write gate")
    expect((try? storage.read(" {partial")) == nil && !storage.canWrite, "unfinished save protected")
    let badText = String(decoding:try JSONEncoder().encode(malformed),as:UTF8.self)
    expect((try? storage.read(badText)) == nil && !storage.canWrite, "valid JSON with wrong bag rejected")
    _ = try storage.read(text)
    expect((try? storage.save(malformed)) == nil, "cannot write invalid game")
} catch { expect(false,"save and restore must succeed") }

expect(Pour.tilt(at:0) == 0 && Pour.tilt(at:0.32) == 1, "apron reaches full tilt in 3.2 tenths")
let launch = Pour.position(0,launch:0.32,index:0,jarCount:0)
expect(abs(launch.x-275.66) < 0.1 && abs(launch.y-85.57) < 0.1, "release at the rotated pocket lip")
let mouth = Pour.position(0.75,launch:0.32,index:0,jarCount:0)
expect(mouth.x == 100 && mouth.y == 65, "trajectory passes through the open rim")
let landing = Pour.position(1,launch:0.32,index:0,jarCount:0)
expect(landing.x == 60 && landing.y == 177, "first berry reaches bottom of empty jar")
let peak = Pour.position(0.375,launch:0.32,index:0,jarCount:0)
expect(peak.y > 15 && peak.y < 45,"pour rises well above rim within the picture")
