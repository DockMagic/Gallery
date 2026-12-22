import Foundation

var cabinet = try Cabinet.decode(nil)
expect(cabinet.items.isEmpty && cabinet.favourite == nil && cabinet.recent == nil, "first run is empty")
cabinet.draft = Drawer(title: "  ", text: "hello")
cabinet.commit()
expect(cabinet.items.isEmpty, "blank title")
cabinet.draft = Drawer(title: "Title", text: "\n  \t")
cabinet.commit()
expect(cabinet.items.isEmpty, "blank body")
let original = "  First line\nSecond line\n\tRésumé 📝 \"hey\"\n"
cabinet.draft = Drawer(title: "  Reply \n", group: " ", text: original)
cabinet.commit()
let a = cabinet.items[0]
expectEqual(a.title, "Reply")
expectEqual(a.text, original)
expectEqual(a.group, "General")
expectEqual(cabinet.favourite?.id, a.id)
cabinet.draft = Drawer(title: "Reply", group: "  Work ", text: "Follow up")
cabinet.commit()
let b = cabinet.items[1]
cabinet.draft = Drawer(title: "Link", group: "WORK", text: "Follow this link")
cabinet.commit()
let c = cabinet.items[2]
expectEqual(cabinet.shelves("  ").map(\.id), ["General","Work"])
expectEqual(cabinet.shelves("reply  RESUMe\tgeneral").first?.drawers, [a])
expectEqual(cabinet.shelves("work follow").first?.drawers, [b,c])
expectEqual(cabinet.shelves("📝").first?.drawers, [a])
expect(cabinet.shelves("nothing here").isEmpty, "no matches")
cabinet.star = c.id
cabinet.last = b.id
cabinet.draft = b
cabinet.draft?.title = "Edited"
cabinet.draft?.text = original
let roundTrip = try Cabinet.decode(cabinet.encoded())
expectEqual(roundTrip, cabinet)
expectEqual(roundTrip.recent?.title, "Reply")
expectEqual(roundTrip.favourite?.id, c.id)
expectEqual(roundTrip.draft?.title, "Edited")
cabinet.commit()
expectEqual(cabinet.recent?.title, "Edited")
expectEqual(cabinet.items.count, 3)
expectEqual(cabinet.items[1].text, original)
let grid = DrawerGrid(shelves: cabinet.shelves(""), columns: 2)
expectEqual(grid.move(a.id, dx: 0, dy: 1), b.id)
expectEqual(grid.move(b.id, dx: 1, dy: 0), c.id)
expectEqual(grid.move(c.id, dx: 0, dy: -1), a.id)
expectEqual(grid.move(c.id, dx: 1, dy: 0), c.id)
expectEqual(grid.move(c.id, dx: 0, dy: 1), c.id)
expectEqual(grid.move(nil, dx: 0, dy: 1), a.id)
expect(DrawerGrid(shelves: [], columns: 3).move(nil, dx: 1, dy: 0) == nil, "no result to copy")
let previewGrid = DrawerGrid(shelves: Cabinet.example.shelves(""), columns: 3)
expectEqual(previewGrid.rows.map(\.count), [3,3])
expectEqual(DrawerGrid(shelves: previewGrid.shelves, columns: 2).rows.map(\.count), [2,1,2,1])
cabinet.remove(c.id)
expectEqual(cabinet.favourite?.id, a.id)
cabinet.remove(b.id)
expect(cabinet.recent == nil, "delete last copied")
cabinet.draft = a
cabinet.remove(a.id)
expect(cabinet.items.isEmpty && cabinet.draft == nil && cabinet.star == nil, "empty again")
expect((try? Cabinet.decode("{")) == nil, "bad data is never mistaken for an empty cabinet")
print("Cabinet checks complete")

let full = Lettering("Meeting link", space: CGSize(width: 88, height: 43), preferred: 26)
expectEqual(full.lines.joined(separator: " "), "Meeting link")
let small = Lettering("Meeting link", space: CGSize(width: 33, height: 12), preferred: 13)
expectEqual(small.lines, ["link"])
for size in [CGSize(width: 28, height: 15), CGSize(width: 36, height: 12), CGSize(width: 120, height: 37)] {
    for label in ["Add", "Wait", "Reply", "A long title for a meeting", String(repeating: "🧡", count: 80)] {
        let fit = Lettering(label, space: size, preferred: 21)
        expect(fit.size >= 10.5 && !fit.lines.isEmpty && fit.lines.count <= 2, "readable tag")
    }
}

let session = UUID()
let click = CopyEvent(drawer: a.id, source: .popup(session))
let repeatCopy = CopyEvent(drawer: a.id, source: .popup(session))
let tap = CopyEvent(drawer: b.id, source: .tile)
expectEqual(click.trigger(.popup(session), drawer: a.id), click.id)
expect(click.trigger(.popup(session), drawer: b.id) == nil, "no neighbouring drawer moves")
expect(click.trigger(.popup(UUID()), drawer: a.id) == nil, "a reopened popup ignores previous success")
expect(click.trigger(.tile, drawer: a.id) == nil, "popup does not open the favourite")
expect(click.id != repeatCopy.id, "copying the same snippet replays the motion")
expectEqual(tap.trigger(.tile, drawer: b.id), tap.id)
expect(tap.trigger(.popup(session), drawer: b.id) == nil, "tile does not open a popup drawer")
expect(CopyPose(0).slide == 0 && CopyPose(0).paper == 0, "starts closed")
expect(CopyPose(0.12).slide > 0 && CopyPose(0.12).paper == 0, "drawer moves first")
expect(CopyPose(0.5).slide == 1 && CopyPose(0.5).paper == 1, "paper fully visible")
expect(CopyPose(0.9).slide > 0 && CopyPose(0.9).paper == 0, "paper withdraws before closing")
expect(CopyPose(1).slide == 0 && CopyPose(1).paper == 0, "ends closed")
let times = (0...100).map { Double($0) / 100 }
expect(times.allSatisfy { t in
    let pose = CopyPose(t)
    return 0 <= pose.paper && pose.paper <= pose.slide && pose.slide <= 1
}, "paper stays within opening")
expect(times.allSatisfy { t in
    let pose = CopyPose(t, reduced: true)
    return pose.slide == 0 && pose.paper == 0
}, "no movement with Reduce Motion")
