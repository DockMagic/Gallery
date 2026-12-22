import Foundation
let sample = Experiment.samples[0]
let reading = Reading.scan(sample)
expectEqual(reading.count, 4)
expectEqual(reading.matches[0].count, 3)
expect(reading.replacing(sample).text.contains("042 / ALP"), "reorder references")
let dates = Experiment.samples[1]
expect(Reading.scan(dates).replacing(dates).text.contains("18/03/2026"), "date replacement")
let sizes = Experiment.samples[2]
expectEqual(Breakdown(sizes).names[1], "size")
expectEqual(Reading.scan(sizes).count, 3)
for experiment in Experiment.samples {
    expectEqual(Breakdown(experiment).rows.map(\.token).joined(), experiment.pattern)
}
let flags = Experiment(pattern: "^a.b$", text: "A\nb\nA\nb", flags: [.lines, .dot, .insensitive, .all])
expectEqual(Reading.scan(flags).count, 2)
var firstOnly = flags
firstOnly.flags.remove(.all)
expectEqual(Reading.scan(firstOnly).count, 1)
let unicode = Experiment(pattern: "(🌱)(A)?", text: "🌱 🌱A", template: "$$ $0-$2")
let plants = Reading.scan(unicode)
expectEqual(plants.matches[0][1].length, 2)
expectEqual(plants.matches[0][2].location, NSNotFound)
expectEqual(plants.replacing(unicode).text, "$ 🌱- $ 🌱A-A")
let zero = Experiment(pattern: "(?=a)", text: "aa", template: "!")
expectEqual(Reading.scan(zero).replacing(zero).text, "!a!a")
expect(Reading.scan(Experiment(pattern: "[")).error != nil, "invalid")
expectEqual(Reading.scan(Experiment()).count, 0)
expectEqual(Reading.scan(Experiment(pattern: "xyz", text: "abc")).count, 0)
expect(Reading.scan(Experiment(pattern: ".", text: String(repeating: "a", count: 2001))).error != nil, "large result")
let complex = Experiment(pattern: #"(?:ab|cd)(?<test>[a-z]{2,4}?)(\d+)\.\1(?=!)"#)
let tokens = Breakdown(complex)
expectEqual(tokens.names[1], "test")
expectEqual(tokens.rows.map(\.token), ["(?:","ab","|","cd",")","(?<test>","[a-z]","{2,4}?",")","(","\\d","+",")","\\.","\\1","(?=","!",")"])
var book = Notebook(draft: sample)
book.save(reading)
book.draft = dates
book.save(Reading.scan(dates))
book.draft = sample
book.save(reading)
book.draft = flags
let restored = try Notebook.decode(book.encoded())
expectEqual(restored, book)
expectEqual(restored.saved.count, 2)
expectEqual(restored.saved.first?.count, 4)
expectEqual(restored.saved.first?.item, sample)

let optional = Experiment(pattern: "(x)?y", text: "y xy", template: "$2")
expect(Reading.scan(optional).replacing(optional).error != nil, "unknown replacement")
let deletion = Experiment(pattern: "\\d+", text: "A12 B23")
expectEqual(Reading.scan(deletion).replacing(deletion).text,"A B")
let blank = Experiment(pattern: "^$", text: "", template: "start")
expectEqual(Reading.scan(blank).replacing(blank).text,"start")
let huge = Experiment(pattern: "(a+)",text: String(repeating:"a",count:10000), template: String(repeating:"$1",count:20))
expect(Reading.scan(huge).replacing(huge).error != nil,"bounded preview")
expect(Reading.scan(Experiment(pattern:"a", text:String(repeating:"x",count:24577))).error != nil,"oversized specimen")
expect(Reading.scan(Experiment(pattern:"(a+)+$", text:String(repeating:"a",count:34)+"!")).error != nil, "slow search stopped")
let options = Breakdown(Experiment(pattern:"(?s:.)(?m:^$)."))
expectEqual(options.rows[1].meaning,"One character, including a line break")
expectEqual(options.rows.last?.meaning,"One character except a line break")
for part in ["[","(","(?","\\","{","(?<id","(?x) # note\n(a)","[a-z&&[^bc]]","(?:a?)+?","(?:\\Q(abc)\\E)","(?<=x)y(?!z)"] {
    expectEqual(Breakdown(Experiment(pattern:part)).rows.map(\.token).joined(),part)
}
let lab = Lab(preview:nil)
lab.step(-1)
expectEqual(lab.selected,3)
lab.step(1)
expectEqual(lab.selected,0)
let emptyLab = Lab(preview:.empty)
expectEqual(emptyLab.last,nil)
expect(!emptyLab.canSave,"no empty saves")
let failedLab = Lab(preview:.failed)
expect(!failedLab.canSave,"storage error blocks writes")
var alternate = sample
alternate.flags = []
book.draft = alternate
book.save(Reading.scan(alternate))
expectEqual(book.saved.first?.count,1)
expectEqual(book.saved.count,3)
book.draft = Experiment(pattern:"[")
book.save(Reading.scan(book.draft))
expectEqual(book.saved.first?.item,alternate)
