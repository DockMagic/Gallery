import Foundation

let usual = Setup(a: "North", b: "South")
expect(Motion.angle(0) == 0 && Motion.angle(0.25) == -45, "Front leaf rotates halfway to edge-on")
expect(Motion.angle(0.5) == 90 && Motion.angle(0.75) == 45 && Motion.angle(1) == 0, "Back turns from edge-on to upright")
expect(Motion.turn(88, diameter: 20) == 8.8 && Motion.turn(20, diameter: 10) == 4, "Ball turns by distance divided by radius")
expect(Motion.flipTime == 0.4 && Motion.rollTime == 0.6, "Four tenths to flip, six to roll")
let golden = Setup(a: "East", b: "West", first: .right, golden: true)
var score = Score(usual)
expect(score.card(.left) == "0" && score.server == .left, "Love, first side serves")
score.give(.left)
expect(score.card(.left) == "15", "First point")
score.give(.left)
expect(score.card(.left) == "30", "Second point")
score.give(.left)
expect(score.card(.left) == "40" && score.situation == "Game point", "Third point")
for _ in 0..<3 { score.give(.right) }
expect(score.deuce && score.situation == "Deuce", "Three each is deuce")
score.give(.right)
expect(score.card(.right) == "Ad" && score.card(.left) == "40", "Advantage receiver")
score.give(.left)
expect(score.deuce && score.games == Pair(), "Lose advantage, return to deuce")
for _ in 0..<1000 { score.give(.left); score.give(.right) }
expect(score.deuce && score.server == .left, "Repeated deuce leaves service alone")
score.give(.left); score.give(.left)
expect(score.games == Pair(a: 1,b: 0) && score.points == Pair() && score.server == .right, "Win game by two, switch service")
var noAd = Score(golden)
for _ in 0..<3 { noAd.give(.right); noAd.give(.left) }
expect(noAd.situation == "Golden point" && noAd.server == .right, "Golden point with second side serving first")
noAd.give(.left)
expect(noAd.games.a == 1 && noAd.server == .left, "Returner takes golden point")

func game(_ side: Side, _ match: inout Match) {
    for _ in 0..<4 { match.point(side) }
}
var long = Match(usual)
for _ in 0..<5 { game(.left, &long); game(.right, &long) }
game(.left, &long)
expect(long.score.completed.isEmpty && long.score.games.line == "6–5", "Six games alone is insufficient")
game(.left, &long)
expect(long.results == "7–5" && long.score.server == .left, "Seven-five is a set")
for _ in 0..<6 { game(.right, &long) }
expect(long.score.sets.line == "1–1" && long.score.winner == nil, "One set each needs a third set")
for _ in 0..<6 { game(.left, &long); game(.right, &long) }
expect(long.score.breaker && long.score.card(.left) == "0", "Six games all starts a tiebreak")
let servers: [Side] = [.left,.right,.right,.left,.left,.right,.right,.left,.left,.right,.right,.left,.left]
var observed = [long.score.server]
for i in 0..<12 { long.point(i % 2 == 0 ? .left : .right); observed.append(long.score.server) }
expect(observed == servers, "One serve then pairs of serves")
long.point(.right)
expect(long.score.card(.right) == "7" && long.score.winner == nil, "Seven-six in a breaker is still live")
long.point(.right)
expect(long.score.winner == .right && long.results == "7–5   0–6   6–7 (6–8)", "Eight-six breaker decides the third set")
expect(long.finalLines?.sets == "2–1" && long.finalLines?.games == "5–7  6–0  7–6", "Final tile puts the winning second team first in all three sets")
let savedCount = long.plays.count
long.point(.right)
expect(long.plays.count == savedCount, "No points after match point")
expect(long.undo() && long.score.breaker && long.score.points.line == "6–7", "Undo match point restores breaker")
for _ in 0..<savedCount { long.undo() }
expect(long.score == Score(usual) && !long.undo(), "Undo all the way to love, then stop")

var tie = Match(golden)
for _ in 0..<6 { game(.right, &tie); game(.left, &tie) }
for _ in 0..<3 { tie.point(.left); tie.point(.right) }
tie.point(.left)
expect(tie.score.games.line == "6–6", "Golden point never applies inside a breaker")
for _ in 0..<3 { tie.point(.left) }
expect(tie.results == "7–6 (7–3)" && tie.score.server == .left, "First receiver starts next set")
expect(Match.replay(usual, "AB9") == nil && Match.replay(usual, String(repeating: "A", count: 49)) == nil, "Reject corrupted and post-win points")
expect(Setup(a: "  New   Court \n", b: " West ").cleaned.a == "New Court", "Clean pasted whitespace")
expect(Setup(a: " ", b: "One").problem != nil && Setup(a: "North", b: "nORth").problem != nil, "Reject blank and repeated names")
expect(Setup(a: String(repeating: "a", count: 50000), b: "One").problem != nil, "Reject excessive pasted text")
let colors = Setup(a: "Team Red", b: "Team Blue")
expect(colors.short(.left) { $0.count <= 5 } == "Red" && colors.short(.right) { $0.count <= 5 } == "Blue", "Team Red and Team Blue use the distinct word on narrow boards")
expect(colors.initial(.left) == "R" && colors.initial(.right) == "B", "Initials come from the distinguishing words")
expect(colors.short(.right) { $0.count <= 9 } == "Team Blue", "Keep the full name when it fits")
expect(Setup(a: "Smashers", b: "Oaks").short(.left) { $0.count <= 6 } == "Smash…", "Mark a shortened single word with an ellipsis")
expect(Setup(a: "Club 0", b: "Club 2").initial(.right) == "2", "Use the real distinguishing character")
expect(Setup(a: "Pines", b: "Pikes").initial(.left) == "N" && Setup(a: "Pines", b: "Pikes").initial(.right) == "K", "Single words with matching prefixes have distinct tags")
expect(CourtFace.exampleBook("Final").final?.finalLines?.games == "6–4  6–3", "Pines final shows the two set scores")
expect(CourtDate.count(0) == "0 matches" && CourtDate.count(1) == "1 match" && CourtDate.count(2) == "2 matches", "Match plurals")

var cal = Calendar(identifier: .gregorian)
cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
let jan = Date(timeIntervalSince1970: 1735689600)
expect(CourtDate.day(jan, now: jan.addingTimeInterval(300), calendar: cal) == "Today", "First minutes of January")
expect(CourtDate.day(jan.addingTimeInterval(-1), now: jan, calendar: cal) == "Yesterday", "One second before New Year")
expect(CourtDate.day(jan, now: jan.addingTimeInterval(-1), calendar: cal) == "Tomorrow", "Tomorrow across New Year")
let feb = jan.addingTimeInterval(31 * 86400)
expect(CourtDate.day(feb.addingTimeInterval(-1), now: feb, calendar: cal) == "Yesterday", "End of January")
expect(CourtDate.day(jan, now: feb, calendar: cal) == "Jan 1, 2025", "Older date retains its year")

var book = Book()
expect(book.live == nil && book.history.isEmpty, "Empty first run")
expect(book.commit(Draft(setup: usual)) == nil, "Start a match")
for _ in 0..<47 { book.point(.left, now: jan) }
expect(book.live?.score.situation == "Match point", "One point away in the second set")
book.point(.left, now: jan)
expect(book.live == nil && book.history.count == 1 && book.final?.results == "6–0   6–0", "Archive straight sets immediately")
var ledger = Ledger()
expect((try? ledger.save(book)) == nil, "No save before read")
do {
    try ledger.load(nil)
    let text = try ledger.save(book)
    var restarted = Ledger()
    try restarted.load(text)
    expect(restarted.book == book, "Save and reload all scores, points, dates and identities")
    let earlier = "{\"history\":[]}"
    try restarted.load(earlier)
    expect(restarted.book == Book(), "Versionless scorebook migrates")
    var edited = book
    if let id = book.finished {
        expect(edited.commit(Draft(target: id, setup: golden)) == nil && edited.final?.setup == golden, "Edit a result")
        var next = edited
        next.prepareRematch()
        expect(next.draft == Draft(setup: golden) && next.final == nil && next.live == nil, "Rematch preloads names, first server and golden point without starting play")
        next.draft?.setup.a = "New side"
        expect(next.history.first?.setup == golden && next.draft?.setup.a == "New side", "Editing the draft keeps the result intact")
        let restoredDraft = try Book.read(next.encoded())
        expect(restoredDraft == next, "Prefilled rematch draft survives closing the popup")
        edited.undo(id, now: feb)
        expect(edited.live?.plays.count == 47 && edited.history.isEmpty, "Undo a final removes the history record")
        edited.draft = Draft(target: id, setup: Setup(a: "Partial", b: ""))
        let updated = try ledger.save(edited)
        try restarted.load(updated)
        expect(restarted.book == edited, "Live points and incomplete draft survive a restart")
        edited.remove(id)
        expect(edited.live == nil && edited.draft == nil, "Remove active match and associated draft")
        book.remove(id)
        expect(book.history.isEmpty && book.final == nil, "Remove a finished result")
    }
    try? restarted.load("not JSON")
    expect(!restarted.ready && (try? restarted.save(book)) == nil, "Failed read prevents saving")
    expect((try? Book.read("{\"version\":99,\"history\":[]}")) == nil, "Protect future file versions")
    var full = Book()
    full.draft = Draft(setup: Setup(a: String(repeating: "a", count: 520000)))
    expect((try? full.encoded()) == nil, "Reject oversized storage without truncation")
} catch {
    expect(false, "Unexpected scorebook I/O failure")
}
