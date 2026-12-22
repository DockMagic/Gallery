import Foundation
let t = Date(timeIntervalSince1970: 1704067199)
var session = Session(minutes:1,title:"  Study  ")
session.toggle(t)
session.advance(t.addingTimeInterval(0.9))
expectEqual(session.clock,"01:00")
session.toggle(t.addingTimeInterval(1.25))
expectEqual(session.clock,"00:59")
expect(!session.running,"snuffed")
session.advance(t.addingTimeInterval(500))
expectEqual(session.elapsed,1.25)
let saved = Session.restore(session.encoded,at:t)
expectEqual(saved.title,"  Study  ")
expectEqual(saved.elapsed,1.25)
session.toggle(t)
let resume = Session.restore(session.encoded,at:t.addingTimeInterval(2))
expectEqual(resume.elapsed,3.25)
for offset in [-1.0,7,3600] {
    let pause = Session.restore(session.encoded,at:t.addingTimeInterval(offset))
    expect(!pause.running && pause.elapsed == 1.25,"clock discontinuity")
}
for i in 1...60 {session.advance(t.addingTimeInterval(Double(i)))}
expect(session.done && !session.running,"completed")
expectEqual(session.log.count,1)
expectEqual(session.log.first?.title,"Study")
expectEqual(session.log.first?.date,t.addingTimeInterval(58.75))
expectEqual(session.clock,"00:00")
expectEqual(session.fraction,0)
for i in 1...4 {
    session.title = i == 4 ? "  " : String(i)
    session.toggle(t)
    expectEqual(session.fraction,1)
    for j in 1...10 {session.advance(t.addingTimeInterval(Double(j*6)))}
}
expectEqual(Session.restore(session.encoded,at:t).log.map{$0.title},["Focus","3","2"])
session.reset()
expectEqual(session.log.count,3)
expectEqual(Session(minutes:99).clock,"99:00")
for bad in ["{",Session(minutes:0).encoded!,Session(elapsed:-1).encoded!] {
    expectEqual(Session.restore(bad,at:t).clock,"25:00")
}
print("Local finish",session.log[0].stamp)
