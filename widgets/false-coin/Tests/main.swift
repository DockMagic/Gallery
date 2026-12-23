import Foundation
var checks = 0
func check(_ ok:Bool, _ name:String) {
    expect(ok,name)
    checks += 1
}
var game = Assay()
check(game.possible.count == 24 && game.streak == 0 && game.solved == 0,"fresh")
for size in [8,9,12] {
    game.start(size)
    check(game.possible.count == size*2,"mode")
}
game.start(Int.max)
check(game.count == 12,"invalid size")
game.weigh()
game.place(-1,1)
game.place(Int.max,1)
game.place(2,4)
check(game.left.isEmpty && game.history.isEmpty,"invalid placements and empty scale")
game.place(1,1)
game.weigh()
check(game.history.isEmpty,"one empty pan")
game.place(1,-1)
game.place(1,-1)
check(game.left.isEmpty && game.right == [1],"exclusive placement")
game.place(2,1)
game.place(3,1)
game.weigh()
check(game.possible.count == 24 && game.history.first?.result == 1,"unequal counts")
game.call(Int.min)
check(game.guess == nil,"invalid call")
game.call(1)
check(!game.won && game.truth != 1 && game.possible.contains(game.truth ?? 0),"ambiguous call")
let r = Reading(left:[1],right:[2],result:0)
check(r.outcome(-1) == -1 && r.outcome(2) == -1 && r.outcome(-2) == 1 && r.outcome(3) == 0,"physics")
func solve(_ time:Date) throws {
    game.start(12)
    for (l,r) in [([1,2,3,4],[5,6,7,8]),([9,10,11],[1,2,3]),([9],[10])] {
        game.clear()
        for n in l { game.place(n,1) }
        for n in r { game.place(n,-1) }
        let before = game.possible
        game.weigh()
        let reading = game.history.last ?? Reading(left:[],right:[],result:9)
        let groups = Dictionary(grouping:before,by:reading.outcome)
        check(groups.values.map(\.count).max() == game.possible.count,"maximal partition")
        check(groups[reading.result] == game.possible,"retains all feasible answers")
        let loaded = try Assay.read(game.encoded())
        check(loaded.history == game.history && loaded.left == l && loaded.right == r && loaded.showing,"round trip")
    }
    check(game.possible == [11],"unique solution")
    game.clear()
    game.place(4,1)
    game.weigh()
    check(!game.editable && game.history.count == 3 && game.left.isEmpty,"three only")
    game.call(11,now:time)
    game.call(-11)
    game = try Assay.read(game.encoded())
    check(game.won && game.lastSolved == time,"date persistence and locked verdict")
}
do {
    try solve(Date(timeIntervalSince1970:1709251199))
    try solve(Date(timeIntervalSince1970:1709251200))
    check(game.streak == 2 && game.solved == 2,"leap day midnight")
    game.start(8)
    game.call(-2)
    check(game.streak == 0 && game.solved == 2,"loss")
    game = try Assay.read(#"{"solved":7,"streak":3}"#)
    check(game.solved == 7 && game.streak == 3,"legacy")
    game.solved = Int.max
    game.streak = Int.max
    try solve(Date(timeIntervalSince1970:0))
    check(game.solved == Int.max && game.streak == Int.max,"saturation")
    game.left = [1,1]
    check((try? Assay.read(game.encoded())) == nil,"duplicate saved coins")
    check((try? Assay.read("[]")) == nil,"malformed")
    print("Passed \(checks) checks")
} catch { preconditionFailure(String(describing:error)) }
