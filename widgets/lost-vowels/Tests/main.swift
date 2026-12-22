import Foundation
let utc = TimeZone(secondsFromGMT:0)!
let t = ISO8601DateFormatter().date(from:"2024-02-29T23:59:59Z")!
expectEqual(Round.day(t,zone:utc)+1, Round.day(t.addingTimeInterval(1),zone:utc))
expectEqual(Round.day(t,zone:utc)+1, Round.day(t,zone:TimeZone(secondsFromGMT:25200)!))
let dst = ISO8601DateFormatter().date(from:"2025-03-09T05:00:00Z")!
let ny = TimeZone(identifier:"America/New_York")!
expectEqual(Round.day(dst,zone:ny)+1, Round.day(dst.addingTimeInterval(23*3600),zone:ny))
expectEqual(Set(Clue.list.map{$0.word}).count,100)
expect(Clue.list.allSatisfy{ !$0.answer.isEmpty && !$0.hint.isEmpty && $0.word.count <= 10 },"bank")
var r = Round(date:739800)
expectEqual(r.clue.answer,"AOO")
r.submit()
expectEqual(r.misses,0)
r.type("🐾Ra c-c00ooN!u")
expectEqual(r.draft,"AOO")
r.hinted = true
let stored = try r.encoded()
let recovered = try Round.restore(stored)
expectEqual(recovered,r)
expect((try? Round.restore("bad")) == nil,"invalid save")
for i in 1...3 {
    r.type("eeE")
    r.submit()
    expectEqual(r.misses,i)
    expectEqual(r.revealed,i == 3)
}
expectEqual(r.results,[false])
r.submit()
expect(!r.hinted && r.draft.isEmpty && r.misses == 0,"reset")
for d in 739800..<739830 {
    var run = Round(date:d)
    var words = Set<String>()
    for _ in 0..<10 {
        words.insert(run.clue.word)
        run.type(run.clue.answer.lowercased())
        run.submit()
        expect(run.revealed,"reveal")
        run.submit()
    }
    run.submit()
    expectEqual(words.count,10)
    expectEqual(run.results.filter{$0}.count,10)
    expect(run.finished,"complete")
    run.rollover(d+1)
    expectEqual(run.streak,1)
    expectEqual(run.results.count,0)
    run.rollover(d+3)
    expectEqual(run.streak,0)
}
var chain = Round(date:739800, streak:6)
chain.type("EEE")
chain.submit()
chain.type("AOO")
chain.submit()
expectEqual(chain.results,[true])
let revealedSave = try chain.encoded()
let revealedLoad = try Round.restore(revealedSave)
expectEqual(revealedLoad,chain)
chain.rollover(739801)
expectEqual(chain.streak,0)
chain.streak = 6
for _ in 0..<10 {
    chain.type(chain.clue.answer)
    chain.submit()
    if chain.results.count < 10 { chain.submit() }
}
expectEqual(chain.streak,7)
chain.rollover(739802)
expectEqual(chain.streak,7)
expect(!chain.revealed && chain.index == 0,"midnight while showing last answer")
expectEqual(Clue.list.first{$0.word == "ICE CREAM"}?.answer,"IEEA")
