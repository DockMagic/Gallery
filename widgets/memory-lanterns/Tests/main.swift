var s = RoundState()
expect(RoundState.decode("bad") == nil,"invalid save")
for n in [8,12,16] {
    for misses in [3,0,2] {
        s.start(n)
        expectEqual(s.cards.sorted(),(0..<n).map { $0/2 })
        expectEqual(s.tries,0)
        s.cards = (0..<n).map { $0/2 }
        for _ in 0..<misses {
            _ = s.pick(-1)
            _ = s.pick(0)
            _ = s.pick(0)
            expectEqual(RoundState.decode(s.encoded!)?.first,0)
            expectEqual(s.pick(2),[0,2])
        }
        let ids = s.breeze()
        expectEqual(ids.count,2)
        let a = ids[0], b = ids[1]
        expectEqual(a/4,b/4)
        expectEqual(a+1,b)
        s.order.swapAt(a,b)
        expectEqual(RoundState.decode(s.encoded!)?.order,s.order)
        for i in stride(from:0,to:n,by:2) {
            _ = s.pick(i)
            _ = s.pick(i+1)
            _ = s.pick(i)
            expect(s.first == nil,"matched locked")
            expect(!s.breeze().contains(where: { $0 <= i+1 }),"skip solved")
        }
        expect(s.won && s.breeze().isEmpty,"finished")
        expectEqual(s.tries,n/2+misses)
        expectEqual(s.best[n],n/2+(misses == 3 ? 3 : 0))
    }
}
expectEqual(RoundState.decode(s.encoded!)?.best,[8:4,12:6,16:8])
s.order[0] = s.order[1]
expect(RoundState.decode(s.encoded!) == nil,"duplicate slot")
