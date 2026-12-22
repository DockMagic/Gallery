import Foundation
import AppKit
import DockMagicKit

let instant = ISO8601DateFormatter().date(from:"2024-02-29T17:00:00Z")!
let east = TimeZone(secondsFromGMT:7*3600)!
let west = TimeZone(secondsFromGMT:-8*3600)!
expectEqual(Logbook.day(instant,zone:east),20240301)
expectEqual(Logbook.day(instant.addingTimeInterval(-1),zone:east),20240229)
expectEqual(Logbook.day(instant,zone:west),20240229)
expectEqual(Logbook.day(ISO8601DateFormatter().date(from:"2026-01-01T01:30:00Z")!,zone:west),20251231)
expectEqual(Hex.sea.count,37)
expectEqual(Set(Hex.sea).count,37)
expectEqual(Isle.reef.bonus([.reef,.reef,.grove]),6)
expectEqual(Isle.grove.bonus([.grove,.reef,.shrine]),4)
expectEqual(Isle.dock.bonus([.village,.reef,.dock]),6)
expectEqual(Isle.village.bonus([.grove,.dock,.reef,.grove]),9)
expectEqual(Isle.volcano.bonus([.village,.dock]),4)
expectEqual(Isle.beacon.bonus([.dock,.dock,.grove]),10)
expectEqual(Isle.falls.bonus([.grove,.volcano,.grove]),12)
expectEqual(Isle.shrine.bonus([.grove,.volcano,.dock]),6)
var base = Voyage.example(0)
base.undo()
expectEqual(base.left,24)
expectEqual(base.legal.count,6)
expect(!base.place(.home,at:base.legal[0]),"cannot play home")
expect(!base.place(.falls,at:base.legal[0]),"cannot place locked tile")
expect(!base.place(base.hand[0],at:.home),"cannot overwrite home")
expect(!base.place(base.hand[0],at:Hex(2,0)),"no distant placement")
expect(!base.place(base.hand[0],at:Hex(Int.max,Int.min)),"bad coordinates")
var archive = Atlas(run:base.log)
var maxScore = 0
var doubleClosures = 0
var multiUnlocks = 0
for seed in 20260801...20260812 {
    var v = Voyage(seed:seed,daily:true)
    var storms = 0
    var running = 0
    for i in 0..<24 {
        let old = v
        expectEqual(Set(v.hand).count,3)
        expect(!v.legal.isEmpty,"available frontier")
        if let closed = v.storm.first {
            storms += 1
            expect(!v.place(v.hand[0],at:closed),"storm blocks placement")
        }
        let pos = v.legal[(i*13+seed)%v.legal.count]
        let tile = v.hand[i%3]
        let gain = v.points(tile,at:pos)
        expect(v.place(tile,at:pos),"playable")
        let surrounded = Set(v.board.keys.filter { h in h.around.allSatisfy { v.board[$0] != nil } })
        expectEqual(v.rings,surrounded)
        let newCount = surrounded.count-old.rings.count
        if newCount > 1 { doubleClosures += 1 }
        running += 1 + tile.bonus(pos.around.compactMap {old.board[$0]}) + 6*newCount
        expectEqual(v.score,running)
        expectEqual(gain,v.score-old.score)
        if !v.over {
            let fresh = Voyage.rewards.filter { v.earned($0) && !old.earned($0) }
            if fresh.count > 1 { multiUnlocks += 1 }
            for reward in fresh { expect(v.hand.contains(reward),"new tile available immediately") }
        }
        if seed == 20260801 {
            var back = v
            back.undo()
            expectEqual(back.log,old.log)
            expectEqual(back.score,old.score)
            expectEqual(back.hand,old.hand)
            expectEqual(back.storm,old.storm)
            expectEqual(back.rings,old.rings)
        }
    }
    expectEqual(storms,4)
    expect(v.over && v.hand.isEmpty && v.legal.isEmpty,"finished")
    expect(!v.place(.reef,at:Hex(1,1)),"finished cannot play")
    expectEqual(v.board.count,25)
    expectEqual(Voyage(v.log)?.score,v.score)
    maxScore = max(maxScore,v.score)
    archive.record(v)
    archive.record(v)
}
expectEqual(archive.best.count,6)
expectEqual(Voyage(archive.best[0])?.score,maxScore)
expectEqual(Set(archive.best.map(\.seed)).count,6)
let saved = try! archive.encoded()
let restored = try! Atlas.read(saved)
expectEqual(restored.run,archive.run)
expectEqual(restored.best,archive.best)
expect(saved.utf8.count < 512000,"storage bound")
for text in ["", "null","{","[]","{\"run\":{}}",saved.replacingOccurrences(of:"\"kind\":0",with:"\"kind\":99")] {
    expect((try? Atlas.read(text)) == nil,"invalid save rejected")
}
var invalid = restored
invalid.run.moves.append(Move(at:.home,kind:.reef))
let tooLong = try! invalid.encoded()
expect((try? Atlas.read(tooLong)) == nil,"excess moves")
invalid.run.moves = [Move(at:.home,kind:.reef)]
let impossible = try! invalid.encoded()
expect((try? Atlas.read(impossible)) == nil,"invalid moves")
print("Simultaneous unlocks",multiUnlocks,"Multi-ring bonuses",doubleClosures,"Save bytes",saved.utf8.count)
let sample = Voyage.example(24)
expect(sample.earned(.shrine) && sample.earned(.beacon) && sample.earned(.falls),"all three rewards")
MainActor.assumeIsolated {
if DMResources.image("sea.jpg") == nil {
    expect(Harbor.picture(sample) == nil,"never save when resources are missing")
}
if let data = Harbor.renderPNG(sample), let img = NSBitmapImageRep(data:data) {
    expectEqual(img.pixelsWide,920)
    expectEqual(img.pixelsHigh,880)
    expect(data.count < 5000000 && data.count > 0,"PNG size")
    print("Picture bytes",data.count)
} else { expect(false,"renders picture") }
}

// Force a dock goal on the same move as surrounding home.
var simultaneous = false
for seed in 100001...100100 {
    var v = Voyage(seed:seed,daily:false)
    for turn in 0..<6 {
        guard let cell = v.legal.first(where: {Hex.home.around.contains($0)}) else { break }
        let wantDock = turn == 5 || !v.board.values.contains(.dock)
        let choice: Isle = wantDock && v.hand.contains(.dock) ? .dock : v.hand.first(where: {$0 != .dock})!
        v.place(choice,at:cell)
    }
    if v.unlocked.count == 2 {
        expect(v.hand.contains(.beacon) && v.hand.contains(.shrine),"both rewards in hand")
        let book = v.log
        v.undo()
        expect(!v.earned(.beacon) && !v.earned(.shrine),"undo both rewards")
        expectEqual(Voyage(book)?.hand.prefix(2),[Isle.beacon,Isle.shrine][...])
        simultaneous = true
        break
    }
}
expect(simultaneous,"exercise simultaneous rewards")

// Check bounds even for asymmetric islands on the smallest glyphs.
for size in [CGSize(width:22,height:26),CGSize(width:33,height:21),CGSize(width:43,height:51),CGSize(width:75,height:61),CGSize(width:110,height:113)] {
    for n in 0...24 {
        let cells = Array(Voyage.example(n).board.keys)
        let projection = Projection(size,zoom:cells)
        let radius = 0.565*projection.step
        expect(cells.allSatisfy { cell in
            let point = projection.point(cell)
            return min(point.x,size.width-point.x,point.y,size.height-point.y) > radius
        },"miniature stays inside tile")
    }
}
