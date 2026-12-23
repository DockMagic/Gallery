import Foundation
let r = Recipe.example
expect(Recipe().factor == nil,"blank")
expect(abs((r.factor ?? 0) - 432/(100*Double.pi)) < 1e-10,"area direction")
expect(Tin(kind:.square,a:"8",inches:true).area == Tin(kind:.square,a:"20.32").area,"conversion")
expect(Tin(kind:.rectangle,a:"10").area == nil,"missing width")
for x in ["0","-1","nan","1e500","1001","abc"] { expect(Tin(a:x).invalid,"bad dimension "+x) }
expect(Tin(a:"0,1").size != nil,"decimal comma and minimum")
expect(Tin(a:"1000").size != nil,"maximum")
expectEqual(Recipe.scale("1/2 cup",3),"1 1/2 cup")
expectEqual(Recipe.scale("1 1/2 cups",2),"3 cups")
expectEqual(Recipe.scale("1½ cups",2),"3 cups")
expectEqual(Recipe.scale("  • ⅔ cup",3),"  • 2 cup")
expectEqual(Recipe.scale("2 large eggs",1.31),"2.5 large eggs")
expectEqual(Recipe.scale("1 egg",1.25),"1.5 egg")
expectEqual(Recipe.scale("25g egg whites",1.31),"33g egg whites")
expectEqual(Recipe.scale(".5 kg",2),"1 kg")
expectEqual(Recipe.scale("1,200 g",2),"2400 g")
expectEqual(Recipe.scale("salt to taste",3),"salt to taste")
expect(Recipe.scale("1/0 tsp",2).hasPrefix("Check"),"zero denominator")
expect(Recipe.scale(String(repeating:"9",count:5000),2).hasPrefix("Check"),"huge")
var draft = r
draft.lines = ""
expect(draft.output.contains("appear"),"empty")
draft.lines = String(repeating:"x",count:60001)
expect((try? draft.serialized()) == nil,"long paste")
draft = r
for t in ["2024-02-29T23:59:59Z","2024-03-01T00:00:00Z","2027-01-01T00:00:00Z"] {
    draft.edited = ISO8601DateFormatter().date(from:t)
    let restored = try? Recipe.read(draft.serialized())
    expect(draft.edited != nil && restored == draft && restored?.output == r.output,"restore "+t)
}
let old = #"{"recipe":{"kind":"Square","a":"12","b":"","inches":false},"mine":{"kind":"Round","a":"14","b":"","inches":false},"lines":"1 egg"}"#
expect((try? Recipe.read(old))?.lines == "1 egg","legacy")
expect((try? Recipe.read("{")) == nil,"corrupt")
let scaleFactor = r.factor ?? 0
expectEqual(Recipe.scale("2-3 tbsp milk",scaleFactor),"2 3/4-4 1/4 tbsp milk")
expectEqual(Recipe.scale("2 to 3 tbsp milk",scaleFactor),"2 3/4 to 4 1/4 tbsp milk")
expectEqual(Recipe.scale("½–1 1/2 cups",2),"1–3 cups")
expectEqual(Recipe.scale("1/2 to 3/4 cup",2),"1 to 1 1/2 cup")
expectEqual(Recipe.scale("1-1/2 cups",2),"3 cups")
expectEqual(Recipe.scale("2 - 3 eggs",1.3),"2.5 - 4 eggs")
expectEqual(Recipe.scale("200 g flour",scaleFactor),"275 g flour")
expectEqual(Recipe.scale("½ tsp",scaleFactor),"3/4 tsp")
expectEqual(Recipe.scale("1 1/2 cups",scaleFactor),"2 cups")
expectEqual(Recipe.scale("4mL",1.34),"5.4mL")
expectEqual(Recipe.scale("10 ml",1.15),"12 ml")
expectEqual(Recipe.scale("1/8 teaspoon",1),"1/8 teaspoon")
expectEqual(Recipe.scale("2 to 1/0 cups",2),"Check amount · 2 to 1/0 cups")
expectEqual(Recipe.scale("2-3 g",1.33),"2.7-4 g")
expectEqual(Recipe.scale("1/3 cup",1),"1/3 cup")
expectEqual(Recipe.scale("1 1/8 cups",1),"1 1/8 cups")
