import SwiftUI
expect((0.45...0.7).contains(Cleft.duration), "short chalk pass")
for (w,h) in [(40,40),(42,180),(210,42),(48,48),(760,56),(56,760)] {
    let r = CGRect(x:7,y:8,width:w,height:h)
    let mark = Cleft.outline(r,seed:1,inset:1.5)
    let box = mark.boundingRect
    expect(r.contains(box), "outline within tile")
    expect(box.width >= r.width-5 && box.height >= r.height-5, "full tile")
    expect(mark == Cleft.outline(r,seed:1,inset:1.5), "no drifting chalk")
    expect(mark != Cleft.outline(r,seed:85,inset:3.7), "independent second pass")
    expect(!mark.trimmedPath(from:0,to:0.5).isEmpty, "visible midway")
}
var rng = StoneRandom(seed:912)
for _ in 0..<10000 { expect((0..<1).contains(rng.next()), "grain range") }
let chalk = Cleft.chalk.resolve(in: EnvironmentValues())
expect(chalk.red > 0.9 && chalk.green > 0.9 && chalk.blue > 0.9, "pale chalk")
