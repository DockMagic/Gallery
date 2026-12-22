func check(_ value: Bool, line: Int = #line) { expect(value,"Line \(line)") }
var r = Record(Data("abc".utf8))
check(r.hashes == ["900150983cd24fb0d6963f7d28e17f72","a9993e364706816aba3e25717850c26c9cd0d89d","ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"])
for i in 0..<3 {
 r.compare(" "+r.hashes[i].uppercased()+"\n")
 check(r.index == i && r.matched == true)
 check(Record.read(r.encoded) == r)
 r.compare(String(repeating:"0",count:r.hashes[i].count))
 check(r.index == i && r.matched == false && Record.read(r.encoded) == r)
}
for invalid in ["", " \n", "abc",String(repeating:"g",count:32),String(repeating:"１",count:40)] {r.compare(invalid); check(r.matched == nil)}
check(Record.read("{}") == nil)
check(Record(Data(),file:true).hashes[0]=="d41d8cd98f00b204e9800998ecf8427e")
check(Record(Data("é".utf8)).bytes==2)
check(Record(Data([0,255]),file:true).hashes == Record(Data([0,255])).hashes)

