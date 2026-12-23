import Foundation

let standard = Recipe(stock:"100",target:"25",volume:"10")
expect(standard.evaluation.mix?.first == "2.5 mL", "standard.evaluation.mix?.first == '2.5 mL'")
expect(standard.evaluation.mix?.second == "7.5 mL", "standard.evaluation.mix?.second == '7.5 mL'")
expect(Recipe().evaluation.mix == nil, "Recipe().evaluation.mix == nil")
for bad in ["0","-1","NaN","∞","1.2.3","1e999","2 mg","1e13","1e-13",String(repeating:"9",count:10000)] {
    expect(Recipe.number(bad) == nil, "Recipe.number(bad) == nil")
}
expect(Recipe.number("0,5") == 0.5, "Recipe.number('0,5') == 0.5")
expect(Recipe.number("1e-12") != nil, "Recipe.number('1e-12') != nil")
var r = Recipe(stock:"1",target:"1000",volume:"1",from:"M",unit:"L")
expect(r.evaluation.mix?.water == 0, "r.evaluation.mix?.water == 0")
r.target = "1001"
expect(r.evaluation.mix == nil && r.evaluation.note.contains("stronger"), "r.evaluation.mix == nil && r.evaluation.note.contains('stronger')")
r = Recipe(stock:"1",target:"1",volume:"1",to:"µM")
expect(r.evaluation.mix?.stock == 1 && !r.evaluation.note.contains("serial"), "r.evaluation.mix?.stock == 1 && !r.evaluation.note.contains('seri")
r.unit = "µL"
expect(r.evaluation.mix?.stock == 0.001 && r.line.contains("two-step"), "r.evaluation.mix?.stock == 0.001 && r.line.contains('two-step')")
r = Recipe(stock:"10",target:"50",volume:"2",from:"mg/mL")
expect(r.evaluation.mix == nil, "r.evaluation.mix == nil")
r.weight = "100"
expect(r.evaluation.mix?.stock == 1000, "r.evaluation.mix?.stock == 1000")
r = Recipe(stock:"100",target:"5",volume:"2",to:"mg/mL",weight:"100")
expect(r.evaluation.mix?.stock == 1000, "r.evaluation.mix?.stock == 1000")
r.from = "mg/mL"
r.weight = nil
expect(r.evaluation.mix?.stock == 100, "r.evaluation.mix?.stock == 100")
var book = Book()
book.save()
expect(book.saved.isEmpty, "book.saved.isEmpty")
let midnight = Date(timeIntervalSince1970:1709251200)
book.edit(standard,now:midnight.addingTimeInterval(-1))
book.save()
book.save()
expect(book.saved.count == 1, "book.saved.count == 1")
book.edit(Recipe(),now:midnight)
expect(book.last == standard && book.updated == midnight.addingTimeInterval(-1), "book.last == standard && book.updated == midnight.addingTimeInter")
book.edit(r,now:midnight)
book.save()
let restored = try Book.read(book.encoded())
expect(restored.saved == [r,standard] && restored.updated == midnight && restored.draft == r, "restored.saved == [r,standard] && restored.updated == midnight &&")
let old = try Book.read(#"[{"stock":"10","target":"1","volume":"5","from":"M","to":"M","unit":"L"}]"#)
expect(old.last?.evaluation.mix?.first == "500 mL", "old.last?.evaluation.mix?.first == '500 mL'")
expect((try? Book.read("{")) == nil, "(try? Book.read('{')) == nil")
print("Dilution, unit, limits, warnings, rollover and persistence checks passed.")
