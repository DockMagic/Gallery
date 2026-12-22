let fixture = """
{"results":[
{"id":1,"title":" A ","news_site":"One","published_at":"2025-12-31T23:59:00Z","url":"https://example.org/a"},
{"id":2,"title":"B","news_site":"Two","published_at":"2026-01-01T07:00:00.500+07:00","url":"https://example.org/b"},
{"id":2,"title":"B","news_site":"Two","published_at":"2026-01-01T00:00:00Z","url":"https://example.org/b"},
{"id":3,"title":"C","news_site":"Two","published_at":"bad","url":"https://example.org/c"},
{"id":4,"title":"D","news_site":"Two","published_at":"2026-01-01T00:00:00Z","url":"file:///bad"},null]}
"""
let items = try Story.parse(Data(fixture.utf8))
expectEqual(items.map(\.id),[2,1])
expectEqual(items.last?.title,"A")
let now = items[0].date
expectEqual(now.timeIntervalSince(items[1].date),60.5)
for (delta,label) in [(-100,"just now"),(0,"just now"),(59,"just now"),(60,"1m ago"),(3599,"59m ago"),(3600,"1h ago"),(86399,"23h ago"),(86400,"1d ago"),(432000,"5d ago")] {
    expectEqual(elapsed(now.addingTimeInterval(-Double(delta)),now),label)
}
for bad in ["invalid","{}","{\"results\":[{}]}"] {
    expect((try? Story.parse(Data(bad.utf8))) == nil,"invalid response must fail")
}
let empty = try Story.parse(Data("{\"results\":[]}".utf8))
expect(empty.isEmpty,"empty roll")
var roll = Roll()
roll.replace(items,at:now)
expectEqual(roll.unread,2)
roll.muted.insert("One")
roll.sound = false
roll.printed.insert(2)
expectEqual(roll.unread,1)
roll.markAll()
expectEqual(roll.unread,0)
let saved = try Roll.decode(roll.encoded())
expectEqual(saved,roll)
expect((try? Roll.decode("bad")) == nil,"corrupt cache")
roll.replace([],at:now)
expectEqual(roll.sources,["One"])
expect(roll.printed.contains(2),"no replay")
roll.replace((1...45).map { Story(id:$0,title:"A",source:"Two",link:"",date:now) },at:now)
expectEqual(roll.unread,40)
roll.muted.insert("Two")
expectEqual(roll.visible.count,0)
expectEqual(CosmosWire().refreshInterval,1800)
