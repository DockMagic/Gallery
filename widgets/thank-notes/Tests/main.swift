import Foundation
var checks = 0
func check(_ ok: Bool, _ label: String) {
    expect(ok,label)
    checks += 1
}
func rejects(_ input: String, event: String = "Day") -> Bool {
    var b = Book(event:event,lines:input)
    do { try b.add(); return false }
    catch { return b.notes.isEmpty && b.lines == input }
}
do {
    check(Book().oldest == nil,"empty")
    check(rejects(" \n\t"),"blank")
    check(rejects("A",event:" "),"occasion")
    check(rejects("A\n, gift"),"atomic batch")
    check(rejects(String(repeating:"a",count:101)),"name limit")
    check(rejects("A," + String(repeating:"x",count:501)),"gift limit")
    check(rejects(String(repeating:"A\n",count:1000)),"capacity")
    check(rejects(String(repeating:"9",count:100001)),"huge paste")
    var b = Book(event:" Party ",lines:" Iris, cups, tea\r\n\nLeo\tMusic\nLeo")
    let start = ISO8601DateFormatter().date(from:"2024-02-08T23:59:59Z") ?? Date()
    var cal = Calendar(identifier:.gregorian)
    cal.timeZone = TimeZone(secondsFromGMT:0) ?? .current
    try b.add(now:start)
    check(b.notes.count == 3 && b.lines == nil,"import")
    check(b.oldest?.name == "Iris" && b.notes[0].gift == "cups, tea","order and commas")
    check(b.notes[1].gift == "Music" && b.notes[2].gift.isEmpty,"tab and optional gift")
    check(b.notes[1].id != b.notes[2].id,"duplicate names")
    check(!b.notes[0].due(start.addingTimeInterval(21*86400),cal),"leap day threshold")
    check(b.notes[0].due(start.addingTimeInterval(21*86400+1),cal),"March midnight")
    b.notes[0].method = "Card"
    b.notes[1].draft = "Hello 🌻"
    b.lines = "New"
    check(!b.notes[0].due(Date.distantFuture,cal),"sent")
    check(b.pending.count == 2 && b.oldest?.id == b.notes[1].id,"next")
    let saved = try b.encoded()
    let restored = try Book.read(saved)
    check(restored.notes[0].method == "Card" && restored.notes[1].draft == "Hello 🌻" && restored.lines == "New","restore")
    let legacy = try Book.read(JSONEncoder().encode(b.notes))
    check(legacy.pending.count == 2,"legacy array")
    check((try? Book.read(Data("broken".utf8))) == nil,"corrupt")
    b.version = 20
    check((try? Book.read(b.encoded())) == nil,"future")
    b.version = 1
    b.notes.append(b.notes[0])
    check((try? Book.read(b.encoded())) == nil,"duplicate ID")
} catch { preconditionFailure("Unexpected error \(error)") }
