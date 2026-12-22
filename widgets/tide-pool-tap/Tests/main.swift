var game=Round()
game.start()
game.advance(-1)
game.advance(100)
expect(game.elapsed==0,"game.elapsed==0")
let slots=game.layouts[0]
game.tap(slots[2])
expect(game.score==0,"game.score==0")
game.tap(slots[0])
game.tap(slots[0])
expect(game.score==1,"game.score==1")
let saved=String(decoding:try! JSONEncoder().encode(game),as:UTF8.self)
game=Round.decode(saved)
game.tap(slots[0])
expect(game.score==1 && game.layouts.count==20,"game.score==1 && game.layouts.count==20")
expect(Round.decode(nil).best==0 && !Round.decode("bad").active,"Round.decode(nil).best==0 && !Round.decode('bad').active")
game.advance(1.4)
game.tap(game.layouts[1][2])
expect(game.score==0,"game.score==0")
game.start()
var waves=0
var wet=false
for _ in 0..<601 {
 if game.wave && !wet { waves+=1 }
 wet=game.wave
 if game.active && !wet {
 let set=game.layouts[game.index]
 expect(Set(set).count==3,"Set(set).count==3")
 game.tap(set[0]);game.tap(set[1])
 } else {for i in 0..<9 {game.tap(i)}}
 game.advance(0.05)
}
game.finishIfNeeded()
print(game.elapsed,game.best,game.score,waves)
expect(game.elapsed==30 && game.best==40 && waves==4,"game.elapsed==30 && game.best==40 && waves==4")
game.start()
expect(game.score==0 && game.best==40,"game.score==0 && game.best==40")
print("Passed")
let encoded=String(decoding:try! JSONEncoder().encode(game),as:UTF8.self)
expectEqual(Round.decode(encoded).best,40)
game.elapsed=29.99
game.advance(0.05)
game.finishIfNeeded()
expectEqual(game.best,40)
expect(!game.active,"End of round")
