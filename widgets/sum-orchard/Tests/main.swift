import Foundation
let instant = Date(timeIntervalSince1970:1709251200)
expectEqual(Harvest.dateKey(instant,zone:TimeZone(secondsFromGMT:-3600)!),20240229)
expectEqual(Harvest.dateKey(instant,zone:TimeZone(secondsFromGMT:0)!),20240301)
let day = 20261223
let fresh = Harvest(day:day)
let invalid: [String?] = [
    nil, "bad", "{}",
    try Harvest(day:day-1).encoded(),
    try Harvest(day:day,picks:[1,1]).encoded(),
    try Harvest(day:day,picks:[99]).encoded(),
    try Harvest(day:day,won:true).encoded(),
    try Harvest(day:day,scores:[99]).encoded()
]
for raw in invalid {
    expectEqual(Harvest.load(raw,day:day),fresh)
}
for d in 20261201...20261231 {
    var h = Harvest(day:d)
    for r in 0..<5 {
        let b = h.board
        expectEqual(b.values.count,6+r)
        expectEqual(Set(b.values).count,6+r)
        var paths = [0:[Int]()]
        for (i,v) in b.values.enumerated() {
            for (sum,path) in paths {
                if (paths[sum+v]?.count ?? 99) > path.count+1 { paths[sum+v] = path+[i] }
            }
        }
        let best = paths[b.target] ?? []
        expectEqual(best.count,[2,2,3,3,4][r])
        expectEqual(b.counts.min(),best.count)
        var miss = h
        expect(!miss.pick(-1),"invalid pick")
        for i in b.values.indices.sorted(by:{b.values[$0] > b.values[$1]}) {
            if miss.sum+b.values[i] == b.target { continue }
            _ = miss.pick(i)
            if miss.picks.isEmpty { break }
        }
        expectEqual(miss,h)
        for i in best {
            expect(h.pick(i),"valid pick")
            expect(!h.pick(i),"duplicate")
            let saved = try h.encoded()
            expectEqual(Harvest.load(saved,day:d),h)
            expectEqual(Harvest.load(saved,day:d+1),Harvest(day:d+1))
        }
        expect(h.won,"match")
        expectEqual(h.sum,b.target)
        expectEqual(h.scores.count,r+1)
        if r<4 { h.won = false; h.picks = [] }
    }
    expectEqual(h.scores.reduce(0,+),14)
}
