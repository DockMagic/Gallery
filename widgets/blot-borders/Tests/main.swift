var board = Sheet()
expect(board.cells.count == 81 && board.cells.filter{$0 == -1}.count == 6,"9 by 9 with six tears")
expect(board.spread(Drop(at:40,size:1)).count == 5,"center cross")
expect(board.spread(Drop(at:40,size:2)).count == 13,"center diamond 1+4+8")
expect(board.spread(Drop(at:40,size:3)).count == 23,"25 less two tears")
expect(board.spread(Drop(at:0,size:3)).count == 10,"corner triangle 1+2+3+4")
expect(board.spread(Drop(at:8,size:1))[9] == nil,"no wrapping")
expect(!board.play(Drop(at:12,size:1)),"holes reject drops")
expect(!board.play(Drop(at:Int.max,size:2)) && !board.play(Drop(at:Int.min,size:2)),"extreme indexes")
expect(!board.play(Drop(at:0,size:Int.max)) && !board.play(Drop(at:0,size:0)),"invalid radius")
expect(board.play(Drop(at:40,size:1)) && board.score(1) == 5 && board.turn == 2,"first turn")
expect(!board.play(Drop(at:39,size:1)) && board.stock[1][0] == 4,"occupied costs nothing")
expect(board.spread(Drop(at:38,size:3))[40] == nil,"opponent protected")
var path = Sheet()
path.cells[1] = 2
expect(path.spread(Drop(at:0,size:3))[2] == nil,"cannot cross opponent")
path.cells[1] = 1
expect(path.spread(Drop(at:0,size:2))[2]?.distance == 2,"own ink conducts")
expect(path.spread(Drop(at:11,size:3))[13] == nil,"hole blocks route")
var limited = Sheet()
for i in [0,8,18,26,36,44,54,62] { limited.play(Drop(at:i,size:1)) }
expect(limited.stock == [[0,4,4],[0,4,4]] && !limited.play(Drop(at:80,size:1)),"four each")
var game = Match()
while let d = game.board.best() { game.board.play(d) }
expect(game.board.done && game.board.moves.count <= 24,"computer completes game")
expect(game.board.score(1)+game.board.score(2) == 75 || game.board.moves.count == 24,"no legal move left")
let score = game.board.result
game.restart(true)
game.board.play(Drop(at:0,size:1))
let restored = Match.read(game.save() ?? "")
expect(restored?.last?.result == score && restored?.local == true && restored?.board.cells == game.board.cells,"round trip")
expect(Match.read("{\"moves\":[]}")?.local == false,"legacy save")
expect(Match.read("{\"moves\":[{\"at\":12,\"size\":1}]}") == nil && Match.read("broken") == nil,"corrupt save")
game.undo()
expect(game.board.moves.isEmpty && game.last?.result == score,"undo keeps prior result")
let calendar = Calendar(identifier:.gregorian)
if let start = calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59)), let end = calendar.date(byAdding:.minute,value:1,to:start) {
    expect(calendar.component(.month,from:end) == 3 && Match.read(game.save() ?? "")?.last?.result == score,"no date expiry across leap midnight")
}

let active = Match.sample(false)
let finished = Match.sample(true)
expect(!active.canSwitch(to:false) && active.canSwitch(to:true),"ignore active computer mode")
expect(!finished.canSwitch(to:true) && finished.canSwitch(to:false),"preserve finished two-player board on reselection")
var poolBoard = Sheet()
poolBoard.play(Drop(at:40,size:2))
let pool = Pool(poolBoard,1)
expect(pool.loops.count == 1 && pool.loops.first?.count == 20,"13-square diamond has 20 exposed edges")
expect(poolBoard.dryness(at:4) == 0 && poolBoard.dryness(at:6.5) == 0.5 && poolBoard.dryness(at:9) == 1,"one second to dry after size two lands and spreads")
expect(poolBoard.dryness(at:3,mini:true) == 0 && poolBoard.dryness(at:8,mini:true) == 1,"miniature dries after six tenths")
poolBoard.cells[40] = 0
expect(Pool(poolBoard,1).loops.map{$0.count}.sorted() == [4,20],"inner gap has its own rim")
var diagonal = Sheet()
diagonal.cells[0] = 1
diagonal.cells[10] = 1
expect(Pool(diagonal,1).loops.count == 2,"diagonal blots stay separate")
