import Foundation
var b = Board()
let starter = b
for s in ["", "  \n", String(repeating:"a",count:21),String(repeating:"W",count:20)] {
    b.draft = s
    expect(!b.add(),"reject blank or oversize")
}
b.draft = "  buy  more\nmilk  "
expect(b.add(),"space for note")
expectEqual(b.pieces.last?.text,"buy more milk")
expectEqual(b.draft,"")
b.draft = "Q"
expect(b.add(),"add letter")
expect(b.pieces.last!.kind >= 0,"letter style")
b.draft = "unfinished"
let decoded = try Board.decode(b.encoded)
expectEqual(decoded,b)
expect((try? Board.decode("{")) == nil,"bad save")
let ids = Set(b.pieces.map(\.id))
for _ in 0..<20 {
    b.shake()
    expect(Set(b.pieces.map(\.id)) == ids,"preserve set")
    expect(b.pieces.allSatisfy { p in
        let a = CGFloat(abs(p.angle)) * CGFloat.pi / 180
        return min(p.x,378-p.x) >= (p.width*cos(a)+p.height*sin(a))/2 &&
               min(p.y,392-p.y) >= (p.height*cos(a)+p.width*sin(a))/2
    },"rotated bounds")
}
let edge = b.pieces[0].placed(CGPoint(x:-800,y:900),angle:12)
expect(edge.x>0 && edge.y<392,"clamp")
var dense = Board()
dense.draft = "X"
for _ in 0..<100 { if !dense.add() { break }; dense.draft = "X" }
expect(!dense.add(),"full board")
expectEqual(dense.draft,"X")
expectEqual(decoded.miniature(spacing:0),decoded.pieces)
for spacing:CGFloat in [88,116] {
    var door = Board.note
    for _ in 0..<5 {
        door.shake()
        expectEqual(door.miniature(spacing:0),door.pieces)
        let moved = door.pieces.removeFirst().placed(CGPoint(x:145,y:213),angle:-2)
        door.pieces.append(moved)
        let chips = door.miniature(spacing:spacing)
        expectEqual(chips.last,moved)
        expect(chips.allSatisfy { door.pieces.contains($0) },"saved positions")
        expect(chips.count < door.pieces.count,"simplified")
    }
}
