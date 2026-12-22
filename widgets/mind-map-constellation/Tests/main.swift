import Foundation
import AppKit

var sky = SkyMap()
expectEqual(sky.visible.count,1)
sky.add(child:true)
expectEqual(sky.stars.count,1)
sky.rename("  \n ")
sky.add(child:false)
expectEqual(sky.stars.count,1)
sky.rename("Focus")
sky.add(child:true)
expectEqual(sky.current.parent,0)
sky.rename("Read")
sky.update { $0.mark = .moon }
sky.add(child:true)
sky.rename("Fiction")
sky.add(child:false)
sky.rename("History")
expectEqual(sky.current.parent,1)
expectEqual(sky.colors[3],.moon)
sky.selection = 1
sky.add(child:false)
sky.rename("Write")
expectEqual(sky.current.parent,0)
expectEqual(sky.outline,"Focus\n  Read\n    Fiction\n    History\n  Write")
sky.selection = 1
sky.fold()
expectEqual(sky.visible.map(\.id),[0,1,4])
expectEqual(sky.outline,"Focus\n  Read\n    Fiction\n    History\n  Write")
let before = sky
let delta = CGPoint(x:-40,y:42)
sky.move(delta)
for id in [1,2,3] { expectEqual(sky.star(id).point,before.star(id).point+delta) }
expectEqual(sky.star(4),before.star(4))
let target = sky.star(4).point - sky.current.point
let safe = sky.safeMove(target)
expect(safe != target,"Occupied landing avoided")
sky.move(safe)
expect(!sky.current.bounds.intersects(sky.star(4).bounds),"No overlapping labels")
sky.add(child:true)
expect(!sky.star(1).folded,"New child is visible")
sky.rename("Été\t☀️\nGarden")
expectEqual(sky.current.text,"Été ☀️ Garden")
sky.rename(String(repeating:"🌱",count:100))
expectEqual(sky.current.text.count,80)
sky.selection = 1
sky.remove()
expectEqual(sky.stars.map(\.id),[0,4])
expectEqual(sky.selection,0)
sky.remove()
expectEqual(sky.stars.count,2)
sky.selection = 4
sky.fold()
expect(!sky.current.folded,"Leaf stays open")
var atlas = Atlas(maps:[before])
atlas.create()
atlas.create()
expectEqual(atlas.maps.count,2)
atlas.map = sky
let data = try JSONEncoder().encode(atlas)
let decoded = try Atlas.decode(data)
expectEqual(decoded,atlas)
expectEqual(decoded.map,sky)
expectEqual(decoded.maps[0].visible.count,3)
atlas.deleteMap()
expectEqual(atlas.map,before)
atlas.deleteMap()
expectEqual(atlas.maps.count,1)
expectEqual(atlas.map.stars[0].text,"")
atlas.index = 20
let bad = try JSONEncoder().encode(atlas)
expect((try? Atlas.decode(bad)) == nil,"Invalid map index rejected")
expect((try? Atlas.decode(Data())) == nil,"Corrupt file rejected")
atlas.index = 0
atlas.map.stars[0].parent = 0
let cyclic = try JSONEncoder().encode(atlas)
expect((try? Atlas.decode(cyclic)) == nil,"Cycle rejected")
var large = SkyMap.example
for i in 1...28 {
    large.selection = i % 12
    large.add(child:true)
    large.rename("A much longer idea for testing the sky \(i)")
}
for s in large.stars {
    expect(!large.stars.contains { $0.id != s.id && $0.bounds.intersects(s.bounds) },"Spacing for \(s.id)")
}
let png = MainActor.assumeIsolated { Picture.png(SkyMap.example) }
expect(png != nil, "PNG generated")
if let png, let rep = NSBitmapImageRep(data:png) {
    expectEqual(Array(png.prefix(8)),[137,80,78,71,13,10,26,10])
    expect(rep.pixelsWide > 1000 && rep.pixelsHigh > 700,"Picture includes chart at double resolution")
    print("Picture",rep.pixelsWide,rep.pixelsHigh,png.count)
}
let pull = CGPoint(x:150,y:200)
expectEqual(ThreadMotion.pull(pull,trailing:false),pull)
expectEqual(ThreadMotion.pull(.zero,trailing:true),.zero)
expect(abs(ThreadMotion.pull(pull,trailing:true).length-234)<0.001,"Spring displacement bounded")
expectEqual(ThreadMotion.flex(.zero),0)
expectEqual(ThreadMotion.flex(pull),19)
expect(ThreadMotion.flex(CGPoint(x:20,y:0)) < ThreadMotion.flex(pull),"Thread bends with drag distance")
MainActor.assumeIsolated {
    let input = IdeaTextView(frame:NSRect(x:0,y:0,width:200,height:20))
    var commands = [Bool]()
    input.add = { commands.append($0) }
    input.insertTab(nil)
    input.insertNewline(nil)
    expectEqual(commands,[true,false])
}
