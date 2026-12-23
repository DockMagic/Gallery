import Foundation
expect(Light.white.through(.cyan) == .cyan,"White minus red")
expect(Light.white.through(.magenta) == .magenta,"White minus green")
expect(Light.white.through(.yellow) == .yellow,"White minus blue")
expect(Light.magenta.through(.yellow) == .red,"Only red survives magenta and yellow")
expect(Light.cyan.through(.yellow) == .green,"Only green survives cyan and yellow")
expect(Light.magenta.through(.cyan) == .blue,"Only blue survives magenta and cyan")
expect(Light.cyan.through(.cyan) == .cyan,"Repeated filter removes no more light")
var s = Stage.make(3)
expect(s.pieces.isEmpty && !s.won,"Starts blank")
expect(!s.place(Placement(kind:3,row:0,col:2)),"Long strip cannot hang off right edge")
expect(!s.place(Placement(kind:Int.min,row:0,col:0)),"Invalid kind")
expect(!s.place(Placement(kind:3,row:0,col:Int.max)),"Huge coordinate")
expect(!s.place(Placement(kind:3,row:2,col:0)),"No third slot")
expect(s.place(Placement(kind:3,row:0,col:0)),"Fit double cyan")
expect(s.light(1) == .cyan && s.light(2) == .white,"Double reaches exactly two lamps")
expect(!s.place(Placement(kind:1,row:0,col:1)),"Cannot overlap second half")
expect(!s.place(Placement(kind:3,row:1,col:0)),"Cannot exceed inventory")
expect(Stage.read(s.saved ?? "") == s,"Saved board restores exactly")
expect(Stage.read("{}") == nil && Stage.read("") == nil,"Older or empty records safely rejected")
expect(Stage.scores.count == 25,"Campaign length")
expect(Set(Stage.scores).count == 25,"Distinct scores")
for i in 0..<25 {
    var game = Stage.make(i)
    expect(Stage.read(game.saved ?? "") == game,"Valid new stage \(i)")
    for p in game.solution {
        expect(game.place(p),"Legal solution piece \(i)")
    }
    expect(game.won && game.pieces.allSatisfy{game.left($0.kind) == 0},"Solvable stage \(i)")
    expect(Stage.read(game.saved ?? "") == game,"Solved stage restores \(i)")
}
let oldRandom = Stage(level:25,width:6,solution:Stage.make(24).solution)
expect(Stage.read(oldRandom.saved ?? "") == oldRandom,"Older full random stages still load")
for i in 1...500 {
    var game = Stage.randomStage()
    let targets = (0..<game.width).map { game.light($0,target:true) }
    let singles = targets.filter { [.cyan,.magenta,.yellow].contains($0) }
    let doubles = targets.filter { [.red,.green,.blue].contains($0) }
    expect(game.width == 6 && singles.count == 2 && doubles.count == 4,"Random \(i) has two single and four double costumes")
    expect(!targets.contains(.white) && game.pieces.isEmpty,"Random \(i) starts empty with no white targets")
    expect(game.solution.contains { $0.gel.span == 2 },"Random \(i) includes a long gel")
    expect(game.solution.reduce(0) { $0 + $1.gel.span } == 10,"Random \(i) leaves two slots empty")
    expect(Stage.read(game.saved ?? "") == game,"Random \(i) loads before play")
    expect(game.solution.allSatisfy { game.place($0) },"Random \(i) fits every gel legally")
    expect(game.won && Gel.kinds.indices.allSatisfy { game.left($0) == 0 },"Random \(i) is solvable with exactly the box contents")
    expect(Stage.read(game.saved ?? "") == game,"Random \(i) restores after solving")
}
for i in 0..<25 {
    let game = Stage.make(i)
    expect((0..<game.width).allSatisfy { x in
        game.solution.filter{$0.covers(x)}.count == game.light(x,target:true).rawValue.nonzeroBitCount
    },"No wasted filters in level \(i+1)")
}
var pair = Stage.make(6)
expect(pair.place(Placement(kind:2,row:1,col:0)) && pair.place(Placement(kind:2,row:1,col:1)), "Two copies can be fitted")
pair.pieces.removeFirst()
expect(Stage.read(pair.saved ?? "")?.pieces.first?.copy == 1,"Returning one strip preserves identity of the other")
expect(pair.place(Placement(kind:2,row:1,col:0)) && pair.pieces.last?.copy == 0,"Returned strip can be reused")
expect(Stage.make(6).tileLabel(width:38) == "Level 7","Bottom glyph spells out the level")
expect(Stage.make(6).tileLabel(width:31) == "Lv 7","Side glyph keeps level number")
expect(Stage.make(24).tileLabel(width:45) == "Level 25","Compact side fits a two-digit level")
expect(Stage.make(24).tileLabel(width:31) == "Lv 25","Smallest side keeps two digits")
var solvedTile = Stage.make(0)
for piece in solvedTile.solution { _ = solvedTile.place(piece) }
expect(solvedTile.tileLabel(width:31) == "Won","Solved glyph uses a short word")
