var h = Hanging()
h.tick(1_700_000_000)
expectEqual(h.index,0)
h.tick(1_700_010_799)
expectEqual(h.index,0)
h.tick(1_700_010_800)
expectEqual(h.index,1)
h.tick(1_700_010_800)
expectEqual(h.index,1)
h.tick(1_700_043_201)
expectEqual(h.index,4)
expectEqual(h.start,1700043200)
h.tick(500)
expectEqual(h.start,500)
for theme in 1...3 {
    h.theme = theme
    var ids = Set<Int>()
    for _ in 0..<3 {
        let last = h.index
        h.advance()
        expect(h.index != last,"changes")
        expectEqual(h.index%3,theme-1)
        ids.insert(h.index)
    }
    expectEqual(ids.count,3)
}
h.toggle()
let restored = Hanging.restore(h.saved)
expectEqual(restored.hearts,[h.index])
expectEqual(restored.theme,3)
expectEqual(restored.start,500)
h.toggle()
expect(h.hearts.isEmpty,"removed")
h.hearts = [-1,4,4,999,2]
expectEqual(Hanging.restore(h.saved).hearts,[4,2])
h.index = 999
expectEqual(Hanging.restore(h.saved).index,0)
expectEqual(Hanging.restore("bad").theme,0)
expectEqual(Hanging.restore(nil).index,0)
// dm_test runs at the project root. Test the shipped artwork independently of saved HTTP samples.
for i in 0..<9 {
    let path = "Resources/p\(i).jpg"
    let data = try Data(contentsOf: URL(fileURLWithPath: path))
    expect(!data.isEmpty && data.count < 2000000,"\(path) has a valid file size")
    let image = NSImage(data:data)
    expect(image?.cgImage(forProposedRect:nil,context:nil,hints:nil) != nil,"\(path) decodes")
    expectEqual(URL(string:works[i].url)?.host,"upload.wikimedia.org")
}
let canvasSize = CGSize(width:200,height:100)
let far = CGSize(width:900,height:-800)
expectEqual(bounded(far,canvasSize,1),.zero)
expectEqual(bounded(far,canvasSize,2),CGSize(width:100,height:-50))
expectEqual(bounded(far,canvasSize,5),CGSize(width:400,height:-200))
expectEqual(bounded(far,canvasSize,0),.zero)
expectEqual(Set(works.map(\.url)).count,51)
for t in 1...3 {
    var rotation = Hanging(index:51-t)
    var seen = Set<Int>()
    for _ in 0..<17 {
        let i = rotation.candidates(t).first!
        expectEqual(i%3,t-1)
        expect(seen.insert(i).inserted,"No early repeat")
        rotation.record(i,works[i])
    }
    let url = Museum.query(t,page:2).removingPercentEncoding!
    expect(url.contains(["","landscape","portrait","still life"][t]),"correct theme")
    expect(url.contains("\"is_public_domain\":true"),"public domain filter")
}
let fixture = #"{"data":[{"id":55,"artist_title":"Artist","title":"Title","date_display":"1857","image_id":"843a2e98-bac7-4a44-5e51-3e19fbd1ba64","artwork_type_title":"Painting","is_public_domain":true}]}"#
let records = Museum.parse(Data(fixture.utf8))
expectEqual(records.count,1)
expectEqual(records.first?.0,-55)
for bad in ["bad","<html>",fixture.replacingOccurrences(of:"true",with:"false"),fixture.replacingOccurrences(of:"true",with:"null"),fixture.replacingOccurrences(of:"Painting",with:"Print"),fixture.replacingOccurrences(of:"843a",with:"xyz")] {
    expect(Museum.parse(Data(bad.utf8)).isEmpty,"reject malformed or ineligible")
}
var legacy = Hanging.restore(#"{"index":2,"hearts":[0,2],"start":20,"theme":3}"#)
expectEqual(legacy.hearts,[0,2])
legacy.record(-55,records[0].1)
legacy.toggle()
legacy.record(10,works[10])
let saved = Hanging.restore(legacy.saved)
expectEqual(saved.hearts,[0,2,-55])
expectEqual(saved.item(-55).year,"1857")
