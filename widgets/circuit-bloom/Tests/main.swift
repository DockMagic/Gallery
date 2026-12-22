for n in 4...7 {
    for seed in 1...100 {
        let solution = Garden.tree(n,seed:seed)
        expect(solution.valid && solution.won && !solution.buds.isEmpty,"connected")
        var b = Book(game:solution.scrambled())
        expect(!b.game.won,"scrambled")
        for i in solution.cells.indices {
            for _ in 0..<3 where b.game.cells[i] != solution.cells[i] { b.play(i) }
        }
        expect(b.game.won && b.history.count == 1,"solved")
        b.play(0)
        expect(b.history.count == 1,"locked")
        b.hidden = true
        expect(Book.read(b.encoded)==b,"saved")
    }
}
for i in 1...15 { expect(Garden.spin(Garden.spin(Garden.spin(Garden.spin(i)))) == i,"rotation") }
var g = Garden.fresh(7)
expect(g.neighbor(6,1)==nil && g.neighbor(7,3)==nil,"no wrapping")
g.tick(1)
g.turn(-1)
expect(g.seconds==0 && g.moves==0,"idle")
g.moves = 1
g.tick(1.25)
g.tick(-1)
g.tick(3600)
expect(g.seconds==1.25,"sleep and clock change")
g.seconds = 3599
expect(g.clock=="59:59","minute")
g.tick(1)
expect(g.clock=="1h 0m","hour")
var book = Book(game:g,history:Array(repeating:Garden.tree(7,seed:99),count:500))
expect(book.encoded.utf8.count<500000 && Book.read(book.encoded)==book,"full archive")
book.game.cells = []
expect(Book.read(book.encoded)==nil && Book.read("{")==nil,"bad data")
print("400 boards tested")
