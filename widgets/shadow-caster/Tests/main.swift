import Foundation
let list = Puzzle.all
expectEqual(list.count,20)
expectEqual(Set(list.map(\.name)).count,20)
var game = Game()
for (level, puzzle) in list.enumerated() {
    game.level = level
    let initial = game.score
    expect(initial < 90,puzzle.name)
    expectEqual(puzzle.score(puzzle.home),100)
    var hints = 0
    while game.score != 100 && hints < puzzle.blocks.count {
        let old = game.poses
        let hint = game.hint()
        expect(hint != nil, "one hint available")
        expectEqual(zip(old,game.poses).filter { $0 != $1 }.count,1)
        hints += 1
    }
    print(puzzle.name,initial,hints)
    expectEqual(game.score,100)
    expect(game.hint() == nil, "solved")
    expectEqual(game.stars.count,level+1)
    expectEqual(Game.restore(game.encoded),game)
    for (i,block) in puzzle.blocks.enumerated() {
        for t in 0..<4 {
            let p = block.settled(Pose(x: -999, y: 999, turn:t))
            expect(block.polygon(p).allSatisfy { abs($0.x)<=10 && abs($0.y)<=5 },"in bounds")
        }
        var offset = puzzle.home
        offset[i].x += 0.5
        // The towers hide both ends of these crossbars, allowing alternate solutions.
        let alternate = i == 0 && ["Castle","Bridge"].contains(puzzle.name)
        expectEqual(puzzle.score(offset) == 100,alternate)
    }
}
expectEqual(Game.restore(nil),Game())
expectEqual(Game.restore("bad"),Game())
var broken = Game()
broken.level = 55
broken.stars = [-1,21]
broken.boards = [0:[], 1:[Pose](repeating:Pose(x:0,y:0,turn:-2),count:3),-1:[]]
expectEqual(Game.restore(broken.encoded),Game())
let square = Block([0,0,2,0,2,2,0,2])
let a = square.polygon(square.home)
let b = square.polygon(Pose(x:2,y:1))
let c = square.polygon(Pose(x:4,y:1))
expectEqual(Mask([a]).match(Mask([a,a])),100)
expectEqual(Mask([a]).match(Mask([b])),33)
expectEqual(Mask([a]).match(Mask([c])),0)
expectEqual(Mask([a]).match(Mask([a,b])),67)
expectEqual(Mask([a]).match(Mask([square.polygon(Pose(x:1,y:1,turn:1))])),100)
game.boards[19] = nil
expectEqual(game.stars.count,20)
expect(game.score < 100,"replay")
game.set(0,Pose(x:-999,y:-999,turn:2))
expectEqual(Game.restore(game.encoded),game)
let sail = list[0].blocks[1]
let near = Pose(x:sail.home.x-0.5,y:sail.home.y)
expectEqual(sail.settled(near),near)
expectEqual(sail.settled(near,assist:true),sail.home)
for puzzle in list {
    for (i,b) in puzzle.blocks.enumerated() {
        let p = puzzle.start[i]
        expectEqual(b.settled(p),p)
        for k in 0..<4 {
            let turn = (p.turn+k)%4
            let next = b.settled(Pose(x:p.x,y:p.y,turn:turn))
            let motion = PieceMotion(index:i,from:p,end:1)
            let end = motion.face(b,to:next,phase:1).boundingRect
            let wanted = polygon(b.polygon(next)).boundingRect
            expect(abs(end.minX-wanted.minX) < 0.001 && abs(end.maxY-wanted.maxY) < 0.001, "rotation endpoint")
        }
    }
}

var symmetric = Game()
symmetric.level = 2
let trunk = symmetric.puzzle.blocks[2]
var trunkPose = trunk.home
trunkPose.turn = 2
symmetric.set(2,trunkPose)
symmetric.set(0,symmetric.puzzle.blocks[0].home)
expectEqual(symmetric.hint(),1)
expectEqual(symmetric.score,100)
var rotated = Game()
rotated.level = 4
let body = rotated.puzzle.blocks[0]
rotated.set(0,Pose(x:body.home.x,y:body.home.y,turn:2))
expectEqual(rotated.hint(),1)
expectEqual(rotated.poses[0].turn,2)
