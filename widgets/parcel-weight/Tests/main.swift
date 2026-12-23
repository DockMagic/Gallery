import Foundation

let sampleJSON = #"{"name":"express","version":"5.3.0","license":"MIT","dependencies":{"foo":"1","bar":"2"},"devDependencies":{"test":"*"},"dist":{"fileCount":10,"unpackedSize":76638},"deprecated":"Use another release"}"#
let monthEnd = Date(timeIntervalSince1970:1709251199)
let a = Parcel.read(Data(sampleJSON.utf8),now:monthEnd)
expect(a?.size == "76.6 kB","decimal")
expect(a?.dependencies == 2,"direct only")
expect(a?.files == 10 && a?.licence == "MIT","metadata")
expect(a?.note == "Use another release","deprecation")
expect(Parcel.read(Data("{}".utf8)) == nil,"missing")
expect(Parcel.read(Data("bad".utf8)) == nil,"malformed")
let odd = Parcel.read(Data(#"{"name":"x","version":"1","dist":{"fileCount":true,"unpackedSize":-5}}"#.utf8))
expect(odd?.size == "Unknown" && odd?.files == nil,"invalid numbers")
expect(Parcel.size(Int.max) == "9.22 EB","large")
expect(Parcel.size(1000) == "1 kB","exact")
expect(Parcel.size(999) == "999 B","boundary")
expect(Parcel.size(0) == "0 B","empty file")
expect(Parcel.url(" @tools/test ") == "https://registry.npmjs.org/@tools%2Ftest/latest","scope")
expect(Parcel.url(String(repeating:"a",count:214)) != nil,"limit")
expect(Parcel.url(String(repeating:"a",count:215)) == nil,"over limit")
expect(["","../foo","x?y","@a/../b","x@1","foo bar","https://example.com"].allSatisfy { Parcel.url($0) == nil },"bad names")
var ledger = Ledger()
expect(ledger.tip == 0 && ledger.last == nil,"empty")
if let a {
    ledger.put(a)
    expect(ledger.tip < 0 && ledger.targetRight,"first")
    ledger.put(a)
    expect(ledger.tip == 0 && ledger.recent.count == 1,"tie")
    for i in 1...8 {
        ledger.put(Parcel(name:"pkg-\(i)",version:"1",bytes:i,files:nil,dependencies:0,licence:"MIT",note:nil,date:monthEnd.addingTimeInterval(Double(i))))
    }
    expect(ledger.tip > 0 && ledger.recent.count == 6,"right heavy and bounded")
    ledger.draft = "@tool/new"
    let copy = Ledger.restore(ledger.encode() ?? "")
    expect(copy?.recent == ledger.recent && copy?.draft == ledger.draft && copy?.left == ledger.left && copy?.right == ledger.right,"roundtrip")
    expect(copy?.last?.date == Date(timeIntervalSince1970:1709251207),"leap day midnight")
    if let old = try? JSONEncoder().encode([a]) {
        expect(Ledger.restore(String(decoding:old,as:UTF8.self))?.left == a,"old history")
    }
}
expect(Ledger.restore("bad") == nil,"damaged save")
