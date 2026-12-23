import Foundation
let people = Life.roster
expect(people.count == 80 && people.allSatisfy{$0.valid}, "80 complete biographies")
expect(Set(people.map(\.id)).count == 80, "distinct identifiers")
let ada = Life(id:"Ada Lovelace",name:"Ada Lovelace",birth:1815,death:1852,early:false,late:false)
let charles = Life(id:"Charles Dickens",name:"Charles Dickens",birth:1812,death:1870,early:false,late:false)
expect(people.contains(ada) && people.contains(charles),"Lovelace and Dickens dates")
let pair = Match(a:ada,b:charles)
expect(pair.value == "37 years" && pair.range == "1815 – 1852","contained lifetime")
expect(pair.ages(ada) == "0–37" && pair.ages(charles) == "3–40","year-based ages")
expect(Match(a:charles,b:ada).years == 37,"symmetric")
let ancient = Life(id:"Augustus",name:"Augustus",birth:-63,death:14,early:false,late:false)
let roman = Life(id:"Seneca the Younger",name:"Seneca the Younger",birth:-4,death:65,early:true,late:false)
expect(people.contains(ancient) && people.contains(roman),"Roman dates and estimate")
let cross = Match(a:ancient,b:roman)
expect(cross.value == "c. 17 years" && cross.ages(ancient) == "c. 59–76","4 BC through AD 14")
expect(Life.index(1)-Life.index(-1) == 1,"no year zero")
expect(Life.year(-4,true) == "c. 4 BC","circa prefix")
var draft = Draft(ancient)
draft.birth = "0"
expect(draft.person == nil,"zero rejected")
draft.birth = String(repeating:"9",count:400)
expect(draft.person == nil,"overflow rejected")
draft.birth = "9999"
draft.death = "9999"
expect(draft.person.map{$0.end-$0.start} == 19997,"largest span")
draft.birth = "3"
draft.diedBC = true
expect(draft.person == nil,"reversed BC dates")
draft.death = "1"
expect(draft.person?.dates == "3 BC – 1 BC","BC order")
draft.name = " \t "
expect(draft.person == nil,"blank name")
var custom = Life(id:"x",name:"Test",birth:1852,death:1910)
expect(Match(a:ada,b:custom).years == 0,"touching is ambiguous")
custom.birth = 1853
expect(Match(a:ada,b:custom).years == -1,"one year gap")
custom.birth = 1851
expect(Match(a:ada,b:custom).value == "1 year","singular")
var b = Book(first:ada.id,draft:Draft(custom))
b.save()
expect(b.match?.years == 1,"added to open slot")
custom.birth = 1840
b.draft = Draft(custom)
b.save()
expect(b.custom.count == 1 && b.match?.years == 12,"editing keeps selection")
b.draft = Draft(roman)
let restored = Book.read(b.encode())
expect(restored?.match == b.match && restored?.draft?.person == roman,"save and restore including unfinished draft")
b.remove("x")
expect(b.match == nil && b.custom.isEmpty && b.first == ada.id,"delete clears pair")
expect(Book.read("broken") == nil,"corrupt data protected")
expect(Book.read(nil)?.custom.isEmpty == true,"fresh start")
expect(Book.read(#"[{"id":"old","name":"Older","birth":-2,"death":2}]"#)?.custom.first?.birth == -2,"earlier list without approximate flags")
expect(Round.make([]) == nil,"empty quiz")
let round = Round.make(people)
expect(round?.valid == true && round?.pairs.count == 5,"five questions")
expect((0..<5).allSatisfy{abs(round?.question($0)?.years ?? 0) >= 2},"avoid borderline years")
let quiz = Round(pairs:[[ada.id,charles.id],[ada.id,ancient.id]],answers:[true,false])
expect(quiz.score == 2,"answer key")
expect(Life.shift(-1,1) == 1 && Life.shift(1,-1) == -1,"year controls skip zero both ways")
expect(Life.shift(9999,1) == 9999 && Life.shift(-9999,-1) == -9999,"year controls stop at bounds")
expect(people.first{$0.name == "Charlemagne"}?.dates == "c. 748 – 814","Charlemagne approximate birth")
let plato = Life(id:"Plato",name:"Plato",birth:-427,death:-347,early:true,late:true)
let gap = Match(a:ada,b:plato)
expect(gap.value == "c. 2161 years apart","347 BC to AD 1815 skips zero")
expect(Match(a:plato,b:ada).value == gap.value,"gap in either order")
let bars = GapLayout(gap,width:29,big:false)
expect(bars.first >= 8 && bars.second >= 8 && bars.gap >= 6,"visible gap on a narrow tile")
var finishRead: ((Result<String?,Error>) -> Void)?
let library = Library(reader:{ finishRead = $0 })
expect(library.loading && finishRead != nil,"startup requests storage")
library.change{$0.first = ada.id}
expect(library.book.first == nil && library.pending == nil && !library.writing,"block edits during startup")
finishRead?(.failure(CocoaError(.fileReadUnknown)))
expect(library.failed && !library.loading,"storage error enters retry state")
library.reload()
finishRead?(.success("broken"))
library.change{$0.first = ada.id}
expect(library.failed && library.book.first == nil && !library.writing && library.pending == nil,"bad JSON cannot be overwritten")
library.reload()
var savedBook = restored ?? Book()
savedBook.round = round
savedBook.round?.answers = [true]
finishRead?(.success(savedBook.encode()))
expect(!library.loading && !library.failed && library.book.match?.years == 12,"startup restores selection and added person")
expect(library.book.draft?.person == roman && library.book.round?.answers == [true],"startup restores draft and quiz")
let clean = Library(reader:{$0(.success(nil))})
expect(!clean.failed && !clean.loading && clean.book.custom.isEmpty,"absent storage starts empty")
expect(Book.read("") == nil,"an empty saved string is damaged data")
expect(people.first{$0.name == "Marco Polo"}?.dates == "c. 1254 – 1324","Marco Polo approximate birth")
let longNames = Library(true,example:"Long names").book.match
expect(longNames?.a.short == "Michelangelo" && longNames?.b.short == "Shakespeare","long chart names stay whole")
expect(ada.short == "Lovelace" && charles.short == "Dickens","compact chart uses surnames")
