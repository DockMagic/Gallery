import Foundation

var checks = 0
func verify(_ condition:Bool,_ message:String) {
    expect(condition,message)
    checks += 1
}
verify(Set(Street.letters) == Set("АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯ".map(String.init)), "complete alphabet")
verify(Street.key.count == 33,"no duplicates")
verify(Set(Street.all.flatMap { $0.glyphs }) == Set(Street.letters),"practice every letter")
for s in Street.all {
    verify(s.tokens.allSatisfy { !$0.isEmpty },s.word)
    verify(s.grade(s.answer).hits.allSatisfy { $0 },s.word)
}
verify(Street.original.prefix(7).map { $0.answer } == ["metro","apteka","vkhod","vykhod","kassa","vokzal","restoran"],"travel readings")
verify(Street.clean("  MeTrO\n") == "metro","case")
verify(Street.clean("’“") == "'\"","smart quotes")
var n = Notebook()
verify(n.missed.isEmpty && n.solved.isEmpty,"first run")
n.check()
verify(!n.checked,"empty entry")
var course = Notebook()
var seen = Set<String>()
for i in Street.all.indices {
    if course.learning {
        let level = course.lessonGroup
        for l in Street.groups[level].map(String.init) {
            verify(course.letter == l,"teach in order")
            seen.insert(l)
            course.advance()
        }
        verify(course.quiz,"check before reading")
        course.choose("wrong")
        verify(course.retry && course.learning,"wrong choice stays")
        let resume = try Notebook.read(course.encodeText())
        verify(resume.quiz && resume.retry,"resume quiz")
        course.choose(Street.key[course.letter] ?? "")
    }
    verify(!course.learning && course.group == course.street.level,"latest group")
    verify(Set(course.street.glyphs).isSubset(of:seen),"sign after lesson")
    course.move(1)
}
verify(course.completed == 6 && seen.count == 33,"six lessons")
n.completed = 6
n.move(1)
n.draft = "mtro"
n.check()
verify(n.missed == ["Е"],"skipped letter")
verify(n.street.grade("metxro").extra,"insertion")
verify(n.street.grade(String(repeating:"9",count:50000)).extra,"large numeric input")
verify(!n.street.grade("МЕТРО").hits.contains(true),"wrong alphabet")
n.draft = "metro"
n.check()
verify(n.lit && n.missed.isEmpty,"recovery")
n.move((Street.all.firstIndex { $0.word == "ВХОД" } ?? 0)-n.index)
n.draft = "vhod"
n.check()
verify(n.missed == ["Х"],"partial kh")
n.move(1)
n.move(-1)
verify(n.draft == "vhod","unfinished answer survives navigation")
n.check()
let saved = try n.encodeText()
let restored = try Notebook.read(saved)
verify(restored.missed == n.missed && restored.draft == "vhod" && restored.checked && restored.solved.contains("МЕТРО"),"round trip")
let old = try Notebook.read("{\"index\":-5,\"group\":9999,\"draft\":\"me\"}")
verify(old.index == 0 && old.group == 0 && old.draft == "me","earlier version")
verify((try? Notebook.read("broken")) == nil,"corrupt state")
n.move(Int.min)
verify(Street.all.indices.contains(n.index),"large backwards step")
n.move(Int.max)
verify(Street.all.indices.contains(n.index),"large forward step")
let calendar = Calendar(identifier:.gregorian)
let day = calendar.date(from:DateComponents(year:2024,month:2,day:29,hour:23,minute:59))
if let day, let next = calendar.date(byAdding:.minute,value:1,to:day) {
    let after = try Notebook.read(saved)
    verify(calendar.component(.month,from:next) == 3 && after.solved == restored.solved && after.missed == restored.missed,"progress has no calendar expiry")
}
for street in Street.all where street.neon {
    verify(street.word.allSatisfy { Tubes.bends[$0] != nil },"all glass letters for "+street.word)
}
var migrated = try Notebook.read("{\"index\":1,\"draft\":\"apt\",\"solved\":[\"МЕТРО\"]}")
verify(migrated.street.word == "АПТЕКА" && migrated.draft == "apt" && migrated.solved.contains("МЕТРО"),"old order migrated")
migrated.completed = 1
migrated.previousSigns()
verify(migrated.street.word == "ТОМАТ" && migrated.drafts["АПТЕКА"] == "apt","return to unlocked signs")
