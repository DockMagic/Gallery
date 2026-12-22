import Foundation
do {
    var list = try Slip.decode(nil)
    expectEqual(list, Slip())
    list.draft = " \t\n "
    list.feed()
    expectEqual(list.remaining, 0)
    list.draft = " Buy tea \r\n\n Buy tea\n 2028-02-29 ☕️ "
    list.feed()
    expectEqual(list.remaining, 3)
    expectEqual(Set(list.rows.map(\.id)).count, 3)
    let id = list.rows[0].id
    list.stamp(id)
    expectEqual(list.plain, "[x] Buy tea\n[ ] Buy tea\n[ ] 2028-02-29 ☕️")
    list.stamp(id)
    expectEqual(list.remaining, 3)
    list.stamp(id)
    list.stamp(list.rows[1].id)
    expectEqual(list.top, "2028-02-29 ☕️")
    list.draft = "Unfinished"
    let restored = try Slip.decode(list.encoded())
    expectEqual(restored, list)
    list.tear()
    list.stamp(id)
    expectEqual(list.rows.count, 1)
    expectEqual(list.draft, "Unfinished")
    list.stamp(list.rows[0].id)
    expect(list.top == nil, "all complete")
    list.tear()
    list.tear()
    expectEqual(list.plain, "")
    expect((try? Slip.decode("{")) == nil, "reject damaged state")
    list.draft = Array(repeating:"Task",count:1001).joined(separator:"\n")
    list.feed()
    expectEqual(list.remaining,1001)
} catch { expect(false, "Unexpected save error") }
