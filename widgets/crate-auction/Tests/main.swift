var game = Sale(rolls:[2,2])
expect(game.valid && game.coins == [50,50,50], "Equal opening purses")
expect((3...30).contains(game.value), "Random clue range")
game.clues = [1,1,1]
expect(game.value == 3, "Lowest crate")
game.clues = [10,10,10]
expect(game.value == 30, "Highest crate")
game.edit(Int.max)
expect(game.draft == 50, "Clamp huge draft")
game.edit(Int.min)
expect(game.draft == 0, "Clamp negative draft")
game.seal(-1)
game.seal(Int.max)
expect(game.winner == nil, "Reject illegal offers")
expect(game.offers(22) == [22,16,19], "Private estimates")
game.seal(22)
expect(game.coins == [58,50,50], "Only winner pays and receives")
game.seal(30)
expect(game.draft == 22 && game.coins[0] == 58, "No double settlement")
let raw = (try? game.saved()) ?? ""
expect((try? Sale.read(raw)) == game, "Restore reveal across midnight or month end without clock dependency")
expect((try? Sale.read("{\"coins\":[]}")) == nil, "Malformed save rejected")
game.next()
expect(game.round == 2 && game.beaten && game.bids == nil, "Next sealed round")
game.rolls = [2,2]
game.clues = [2,4,7]
expect(game.offers(0)[2] == 20, "Flint raises after defeat")
game.seal(0)
expect(game.coins[2] == 43, "Overpaying costs coins")
game.next()
expect(!game.beaten, "Flint cools off")
for _ in 3...8 { game.seal(0); game.next() }
expect(game.done && game.round == 8, "Stops on eighth reveal")
game.version = nil
expect((try? Sale.read(game.saved())) == game, "Unversioned save")
game.clues = []
expect(!game.valid, "Reject missing clues")
var tied = Sale(clues:[1,4,1],rolls:[2,2])
tied.seal(10)
expect(tied.coins.reduce(0,+) == 146, "One settlement even on three-way tie")
expect(money(-1) == "-1 coin" && money(0) == "0 coins", "Coin labels")
var late = Sale()
late.edit(37)
let january = Date(timeIntervalSince1970: 1706745599)
let dates = [january, january.addingTimeInterval(1), january.addingTimeInterval(86400*29+1)]
let archive = (try? late.saved()) ?? ""
let launches = dates.map { ($0,try? Sale.read(archive)) }
expect(launches.allSatisfy { $0.1 == late }, "Draft and private clues survive reloads at UTC month boundaries")
var broke = Sale(round:7,coins:[0,2,1],clues:[10,10,10])
expect(broke.offers(0) == [0,2,1], "Rivals cannot borrow")
broke.seal(0)
expect(broke.coins == [0,30,1], "Empty purse can still play")
var future = Sale()
future.version = 99
expect((try? Sale.read(future.saved())) == nil, "Avoid overwriting unknown versions")
var lot = Sale(clues:[3,5,5],rolls:[0,4])
expect(lot.offers(0) == [0,9,16], "Independent low and high swings")
lot.rolls = [18,19]
expect(lot.offers(0) == [0,15,19], "Both traders can bluff")
lot.beaten = true
expect(lot.offers(0)[2] == 23, "Loss premium also applies to bluffs")
for _ in 0..<5 { lot.step(5) }
expect(lot.draft == 25, "Five clicks reach 25")
expect((try? Sale.read(lot.saved()))?.offers(25) == [25,15,23], "Saved rolls hold throughout bidding")
lot.step(Int.max)
expect(lot.draft == 50, "Overflow stops at purse")
lot.step(-48)
lot.step(-5)
expect(lot.draft == 0, "Five step stops at zero")
lot.edit(49)
lot.step(5)
expect(lot.draft == 50, "Five step stops at purse")
lot.seal(50)
expect(lot.openingCoins == [50,50,50] && lot.valid, "Hide payout until lid opens")
lot.rolls = [Int.max]
expect(!lot.valid, "Reject broken rolls")
let old = Sale(clues:[2,3,5],rolls:nil)
expect((try? Sale.read(old.saved()))?.offers(1) == [1,9,14], "Original save retains its bids")
expect((0..<20).filter { Sale.swing($0,bold:false)>2 }.count == 2, "One in ten Moss offers is a bluff")
