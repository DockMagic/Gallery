import Foundation
var desk = Files()
expectEqual(desk.items(0).count,0)
desk.draft = "  \n"
desk.add()
expect(desk.slips.isEmpty,"Skip blank")
desk.draft = "  Send proof 📨  "
desk.add()
let slip = desk.slips[0]
expectEqual(slip.title,"Send proof 📨")
expectEqual(slip.bin,4)
expectEqual(desk.draft,"")
desk.draft = slip.title
desk.add()
expect(!desk.move("bad",to:0),"Reject outside text")
expect(!desk.move(slip.id.uuidString,to:5),"Reject unknown tray")
for bin in [0,1,2,3,4,0] {
    expect(desk.move(slip.id.uuidString,to:bin),"Move")
    expectEqual(desk.items(bin).first?.id,slip.id)
    expectEqual(desk.slips.count,2)
}
desk.finish(slip)
desk.finish(slip)
expectEqual(desk.items(0).count,0)
desk.draft = "Draft with \"quotes\""
do {
    let empty = try Files.read(nil)
    expectEqual(empty,Files())
    var saved = try Files.read(desk.encode())
    expectEqual(saved,desk)
    saved.undo()
    saved.undo()
    expectEqual(saved.items(0).count,1)
    expectEqual(saved.slips.count,2)
    expectEqual(saved.draft,desk.draft)
} catch {expect(false,"Round trip")}
expect((try? Files.read("{")) == nil,"Damaged data")
for _ in 0..<305 {desk.draft = "Task";desk.add()}
expectEqual(desk.slips.count,300)
expectEqual(desk.draft,"Task")
