import Foundation
import AppKit

let original = Garden.starter
expect(original.valid,"starter can be reopened")
expect(Garden().valid,"empty can be reopened")
for n in [1,3,5] {
    var s = Stroke(teeth:n,points:[Point(5,200)])
    s.extend(to:Point(5,200))
    expect(s.tracks(around:[]).isEmpty,"click leaves no stroke")
    s.extend(to:Point(595,200))
    let paths = s.tracks(around:[])
    expectEqual(paths.count,n)
    expectEqual(paths[n/2][3].y,200.0)
    expectEqual(paths[n-1][3].y-paths[0][3].y,Double(n-1)*Stroke.pitch)
    let island = Stone(id:0,center:Point(300,200))
    let curved = s.tracks(around:[island])
    expect(curved != paths,"paths bend")
    for line in curved {
        expect(line.allSatisfy { ($0-island.center).length > island.radius },"teeth go around stone")
        expect(zip(line,line.dropFirst()).allSatisfy { a,b in ((a+b)*0.5-island.center).length > island.radius },"no chord cuts across")
        expectEqual(line[0].x,paths[0][0].x)
    }
    expectEqual(s.tracks(around:[Stone(id:0,center:Point(100,62))]),paths)
}
var rocks = Garden()
expect(rocks.add(at:Point(-100,500)),"clamped edge placement")
expectEqual(rocks.stones[0].center,Point(38,362))
expect(!rocks.add(at:Point(38,362)),"collision refused")
for x in [120,220,320,420] { expect(rocks.add(at:Point(Double(x),210)),"add stone") }
expect(!rocks.add(at:Point(530,50)),"limit")
let old = rocks.stones[1]
rocks.move(1,to:rocks.stones[2].center)
expectEqual(rocks.stones[1],old)
rocks.move(1,to:Point(600,0))
expect(rocks.valid && rocks.stones[1] != old,"move to edge")
var state = CollectionState()
state.keep()
state.keep()
expectEqual(state.favorites.count,1)
state.garden.strokes.removeAll()
expectEqual(state.garden.stones,original.stones)
expectEqual(state.favorites[0],original)
state.keep()
state.garden = Garden()
state.keep()
state.garden = rocks
state.keep()
state.garden = Garden(strokes:original.strokes)
state.keep()
expectEqual(state.favorites.count,4)
state.tool = 0
let saved = try! JSONEncoder().encode(state)
expectEqual(try! CollectionState.read(saved),state)
expect((try? CollectionState.read(saved.dropLast())) == nil,"truncated JSON")
state.garden = Garden(stones:[Stone(id:-1,center:Point(0,0))])
expect((try? CollectionState.read(JSONEncoder().encode(state))) == nil,"bad stone")
state.garden = Garden(strokes:[Stroke(teeth:7,points:[Point(0,0),Point(100,100)])])
expect(!state.garden.valid,"bad tool")
state.garden = Garden(strokes:[Stroke(teeth:1,points:[Point(0,0),Point(700,100)])])
expect(!state.garden.valid,"bad coordinates")
var full = Garden()
for _ in 0..<180 { full.lay(original.strokes[2]) }
expect(full.valid && full.strokes.count<180,"bounded history")
let largest = CollectionState(garden:full,favorites:Array(repeating:full,count:4))
let big = try! JSONEncoder().encode(largest)
expect(big.count < 5_000_000,"five detailed gardens fit")
print("Storage bytes",big.count)
expect(Drawing.marks(Garden()) == nil,"smooth removes all furrows")
let png = Drawing.png(original)!
expectEqual(Array(png.prefix(8)),[137,80,78,71,13,10,26,10])
let decoded = NSBitmapImageRep(data:png)!
expectEqual(decoded.pixelsWide,1800)
expectEqual(decoded.pixelsHigh,1200)
let ink = Drawing.marks(original)!
let start = Date()
let extended = Drawing.marks(Garden(strokes:[original.strokes[2]]),underlay:ink)
print("Add stroke ms",Date().timeIntervalSince(start)*1000)
expectEqual(extended?.width,1200)
