import Foundation

expectEqual(Crossing.all.count,20,"twenty boards")
expectEqual(Crossing.targets.first,6,"first minimum")
expectEqual(Crossing.targets.last,25,"last minimum")
expect(Crossing(0,"").solve()==nil,"empty board")
expect(Crossing(0,"04").solve()==nil,"impassable wall")
let b = Crossing(0,"1c4")
expectEqual(b.height(1,0),2,"supported raft")
expectEqual(b.height(1,4),4,"floating raft")
expectEqual(b.height(0,4),1,"submerged stone stays fixed")
expect(b.move(b.start,"l")==nil,"left edge")
expect(b.move(b.start,"d")==nil,"lower bound")
expect(b.move(Position(tide:4),"u")==nil,"upper bound")
expect(b.move(b.start,"?")==nil,"bad action")
expect(b.move(Position(x:Int.max,tide:Int.min),"r")==nil,"huge position")
expect(b.move(Position(x:1,tide:0),"r")==nil,"two steps too high")
expect(b.move(b.start,"r") != nil,"one step allowed")
var game = Game()
game.select(Int.max)
game.play("z")
expectEqual(game.level,0,"bad selection ignored")
expectEqual(game.path,"","empty undo")
for i in Crossing.all.indices {
    game.select(i)
    let solution = game.board.solve() ?? ""
    for a in solution { game.play(a) }
    expect(game.won,"solvable level \(i+1)")
    expectEqual(game.scores[i],solution.count,"best recorded")
    game.play("u")
    expectEqual(game.path,solution,"finish freezes moves")
    game.play("z")
    expect(!game.won,"undo finish")
    game.play("s")
    expectEqual(game.position,game.board.start,"restart")
    expectEqual(game.scores[i],solution.count,"best survives")
}
game.play("d")
do {
    let raw = try game.saved()
    let restored = try Game.read(raw)
    expectEqual(restored.paths,game.paths,"restore actions")
    expectEqual(restored.scores,game.scores,"restore records")
    expectEqual(restored.level,19,"restore selection")
    let old = try Game.read(#"{"level":0,"scores":[7]}"#)
    expectEqual(old.scores.first,7,"legacy best")
    let fresh = try Game.read(nil)
    expectEqual(fresh.scores.reduce(0,+),0,"empty first run")
    for stamp in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2027-01-01T00:00:00Z"] {
        let date = ISO8601DateFormatter().date(from:stamp)
        let archive = try Game.read(String(raw.dropLast()) + ",\"date\":\(date?.timeIntervalSince1970 ?? 0)}")
        expectEqual(archive.paths,game.paths,"date independent progress \(stamp)")
    }
} catch { expect(false,"valid archive rejected") }
for raw in ["", "[]", #"{"level":99999999999999999999999999999}"#, #"{"level":0,"paths":["rr"]}"#] {
    expect((try? Game.read(raw)) == nil,"reject invalid archive")
}

let underway = example(nil,false)
expectEqual(underway.level,4,"preview shows level five")
expectEqual(underway.position,Position(x:1,tide:2),"walker rides first raft")
let finished = example(nil,true)
expectEqual(finished.position.x,finished.board.deck.count-1,"walker at the flag")
expectEqual(finished.position.tide,1,"winning tide")
