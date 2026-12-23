import Foundation
let base=days.date(from:DateComponents(year:2024,month:4,day:25)) ?? Date()
func attempt(_ w:String,_ r:String)->Attempt?{Attempt.parse(w,r,lift:.bench,date:base)}
expect(attempt("100","1")?.estimate==100,"single is exact")
expect(attempt("120","5")?.estimate==140,"120 plus five lots of four")
expect(attempt("90","12")?.estimate==126,"twelve rep example")
expect(attempt("90","12")?.reliable==true,"inclusive cutoff")
expect(attempt("90","13")?.reliable==false,"flag thirteen")
expect(attempt("92,25","3")?.weight==92.25,"decimal comma")
expect(attempt("1.500","2")==nil,"reject ambiguous thousands")
expect(attempt("NaN","5")==nil,"invalid weight")
expect(attempt("0","3")==nil,"zero")
expect(attempt("9999","9999") != nil,"upper limits")
expect(attempt("10000","1")==nil,"large weight")
expect(attempt("20",String(repeating:"9",count:300))==nil,"overflow")
expect(attempt("20","2.5")==nil,"whole reps")
expect(attempt("20","-1")==nil,"negative reps")
expect(Attempt.parse("20","1",lift:.bench,date:shift(Date(),1))==nil,"future day")
expect(stamp(shift(base,-56))=="Feb 29, 2024","leap day eight weeks back")
expect(stamp(shift(base,-55))=="Mar 1, 2024","month rollover")
var book=Book()
expect(book.best==nil && book.change(base)==nil,"empty")
book.weight="90";book.reps="1";book.day=shift(base,-56)
let initial=book.save()
expect(initial,"first record")
book.weight="120";book.reps="5";book.day=shift(base,-55)
let second=book.save()
expect(second && book.change(base)==50,"baseline includes cutoff but excludes next day")
expect(book.change(shift(base,-1))==nil,"missing baseline")
expect((12...19).map{book.load($0*5)} == [84,91,98,105,112,119,126,133],"140 kg percentage table")
book.weight="300";book.reps="13"
let flagged=book.save()
expect(!flagged && book.best==140 && book.history.count==3,"unreliable preserved outside records")
let saved=book.encoded() ?? ""
expect(Book.read(saved)?.best==140,"restore best")
expect(Book.read(saved)?.history.count==3,"restore all rows")
expect(Book.read("[]")?.sets.isEmpty==true,"old array")
expect(Book.read("broken")==nil,"protect corrupted log")
book.editing=book.sets.first?.id;book.weight="150";book.reps="1"
let edited=book.save()
expect(edited && book.best==150 && book.sets.count==3,"edit in place")
book.lift = .deadlift
expect(book.best==nil,"separate lifts")
expect(kg(112.5)=="113 kg","whole kilo rounding")
var form=Book()
expect(form.inputError==nil,"empty form stays quiet")
form.reps="5"
expect(form.inputError==nil,"missing weight is not invalid")
form.weight="90.123"
expect(form.inputError?.hasPrefix("Weight")==true,"weight precision error")
form.reps="0"
expect(form.inputError?.contains("weight")==true && form.inputError?.contains("reps")==true,"both fields invalid")
form.weight="90,25"
expect(form.inputError?.hasPrefix("Reps")==true,"identify remaining reps error")
form.reps="13"
expect(form.inputError==nil && form.candidate?.reliable==false,"unreliable is not invalid")
