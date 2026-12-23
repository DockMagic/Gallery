import Foundation
expectEqual(Phrase("ni3 hao3")?.written,"nǐ hǎo")
expectEqual(Phrase("ni3hao3")?.spoken,"ní hǎo")
expectEqual(Phrase("wo3, ni3")?.spoken,"wǒ, nǐ")
expectEqual(Phrase("wo3 ni3 hao3")?.spoken,"wó ní hǎo")
expectEqual(Phrase("liu2 gui4")?.written,"liú guì")
expectEqual(Phrase("kou3")?.written,"kǒu")
expectEqual(Phrase("xue2 jiao4")?.written,"xué jiào")
expectEqual(Phrase("nv3 lü4")?.written,"nǚ lǜ")
expectEqual(Phrase("NV3 NI3")?.written,"NǙ NǏ")
expectEqual(Phrase("ma0 ma5")?.written,"ma ma")
expectEqual(Phrase("liu2")?.list.first?.target,2)
expectEqual(Phrase("shui3")?.list.first?.vowels,[2,3])
for invalid in ["","   ","abc3","ni","3","hao6","na33","😀1","ma"+String(repeating:"4",count:5000)] {
    expect(Phrase(invalid) == nil,"Reject malformed input")
}
expectEqual(Phrase(String(repeating:"ma1",count:256))?.list.count,256)
expect(Phrase(String(repeating:"ma1",count:257)) == nil,"Reject over limit")
for key in Syllable.valid {
    expect(Syllable(key,3) != nil,"Mark "+key)
}
do {
    var book = try Notebook.read(nil)
    expectEqual(book.latest,"")
    book.draft = "liu2"
    book.characters = "刘"
    let end = Date(timeIntervalSince1970:1709251199)
    book.mark(at:end)
    book.draft = "ni"
    book.mark(at:end.addingTimeInterval(1))
    expectEqual(book.latest,"liu2")
    let loaded = try Notebook.read(book.encode())
    expectEqual(loaded,book)
    expectEqual(loaded.savedAt,end)
    book.draft = "ni3"
    book.mark(at:end.addingTimeInterval(1))
    let march = try Notebook.read(book.encode())
    expectEqual(march.savedAt,end.addingTimeInterval(1))
    let legacy = try Notebook.read(#"{"draft":"hao3"}"#)
    expectEqual(legacy.latest,"hao3")
    expect((try? Notebook.read("{")) == nil,"Reject corruption")
    book.draft = ""
    book.mark()
    expectEqual(book.latest,"")
} catch { expect(false,"Storage round trip") }
