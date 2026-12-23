import Foundation

func reload(_ game: Beach) -> Beach? {
    try? Beach.read(game.save())
}

var game = Beach()
game.hit()
game.undo()
game.add(0)
expect(game == Beach(), "No actions before starting")
expect((try? Beach.read(nil)) == game, "New install")
expect((try? Beach.read("19"))?.best == 19, "Old score")
expect((try? Beach.read("999999999999999999999999")) == nil, "Huge number")
expect((try? Beach.read("{")) == nil, "Truncated JSON")
let midnight = Date(timeIntervalSince1970:1709251200)
game.start(now:midnight.addingTimeInterval(-1))
expect(game.waves.count == 10 && game.blocks == 15, "Starting defenses")
expect(game.waves.allSatisfy { (0..<5).contains($0.lane) && (3...5).contains($0.power) }, "Forecast bounds")
let original = game
game.add(Int.max)
game.add(Int.min)
expect(game == original, "Invalid coordinates")
for _ in 0..<5 { game.add(2) }
expect(game.cells[2] == 4 && game.placements.count == 3, "Height limit")
game.add(3)
game.add(4)
expect(game.cells[4] == 1 && game.blocks == 19, "Scoop budget")
expect(reload(game) == game, "Preserve undo and forecast")
game.start(now:midnight.addingTimeInterval(1))
expect(game.started == original.started && game.placements.count == 4, "No reset across leap day midnight")
game.undo()
expect(game.cells[3] == 1 && game.placements.count == 3, "Undo last")
game.waves[0] = Wave(lane:2,power:4)
game.hit()
expect(game.cells[2] == 0 && game.cells[7] == 1 && game.cells[1] == 1, "Exact hit")
expect(game.round == 1 && game.placements.isEmpty, "New turn")
game = original
game.waves[0] = Wave(lane:2,power:4)
game.cells[1] = 4
game.hit()
expect(game.cells[1] == 3 && game.cells[3] == 0, "Odd excess spills down on both sides")
expect(game.lost && game.next == nil && game.best == nil, "Flag breached")
let fallen = game
game.hit()
game.add(1)
expect(game == fallen, "Terminal state locked")
game = original
game.waves[0] = Wave(lane:0,power:3)
game.hit()
expect(!game.lost && game.cells[1] == 0 && game.cells[4] == 1, "No wrapping at edge, exact defense holds")
game = original
game.waves = Array(repeating:Wave(lane:0,power:4),count:10)
for _ in 0..<10 {
    for _ in 0..<4 { game.add(0) }
    game.hit()
}
expect(!game.playing && !game.lost && game.best == 14 && game.blocks == 14, "Ten waves score")
expect(reload(game) == game, "Final save")
game.start()
expect(game.best == 14 && game.round == 0, "Best survives restart")
game.version = nil
expect(reload(game) == game, "Unversioned save")
game.cells = []
expect(reload(game) == nil, "Empty board")
game = original
game.waves[0] = Wave(lane:5,power:Int.max)
expect(reload(game) == nil, "Invalid wave")
game = original
game.placements = [2,2]
expect(reload(game) == nil, "Impossible undo")
game = original
game.round = Int.max
expect(reload(game) == nil, "Round overflow")
