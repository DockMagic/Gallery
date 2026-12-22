var b = try Book.read(nil)
expectEqual(b.current.tilt,0)
b.current.left.draft = "   "
b.current.left.add()
expectEqual(b.current.left.items.count,0)
b.current.left.draft = "  Quiet 🌿  "
b.current.left.mass = 6
b.current.left.add()
expectEqual(b.current.left.total,0)
b.current.left.mass = 5
b.current.left.add()
expectEqual(b.current.left.items.first?.label,"Quiet 🌿")
expectEqual(b.current.result,"For by 5")
let angle = b.current.tilt
b.current.right = b.current.left
expectEqual(b.current.result,"Evenly balanced")
b.current.left.items.removeAll()
expectEqual(b.current.tilt,-angle)
expectEqual(b.current.result,"Against by 5")
for _ in 1...50 {
    b.current.right.draft = "another"
    b.current.right.add()
}
expectEqual(b.current.right.total,155)
expect(abs(b.current.tilt) <= 22,"travel limit")
b.current.choice = "For"
b.current.question = "Try it?"
b.current.left.draft = "unfinished"
let original = b.current
b.select(Decision.example)
let saved = try b.encode()
var restored = try Book.read(saved)
expectEqual(restored.current.difference,3)
expectEqual(restored.others.count,1)
restored.select(restored.others[0])
expectEqual(restored.current.id,original.id)
expectEqual(restored.current.choice,"For")
expectEqual(restored.current.left.draft,"unfinished")
expectEqual(restored.current.right.items,original.right.items)
expectEqual(restored.others.count,1)
expect((try? Book.read("{")) == nil,"reject damaged data")
