var checks = 0
func check(_ condition: Bool) {
    checks += 1
    expect(condition, "Register check #\(checks)")
}
for size in [8,16,32,64] {
    for signed in [false,true] {
        var w = Word(width:size,signed:signed)
        let mask = w.mask
        var values: [UInt64] = (0...255).map { UInt64($0) }
        values.append(contentsOf:[mask,mask/2,mask/2+1,mask-1])
        for x in values {
            w.raw = x
            check(Word.restore(w.saved) == w)
            for b in [2,8,10,16] { check(w.parse(w.string(b),b) == x) }
            var r = w
            r.shift(left:false)
            let value = Int64(bitPattern:x << (64-size)) >> (64-size)
            check(r.raw == (signed ? UInt64(bitPattern:value >> 1) & mask : x/2))
            r = w
            r.shift(left:true)
            check(r.raw == (x &* 2) & mask)
            r = w
            r.resize(64)
            check(r.raw == (signed ? UInt64(bitPattern:value) : x))
            r.resize(size)
            check(r == w)
        }
        for n in 0..<size { w.raw = 0; w.raw ^= 1 << n; check(w.bit(n) && w.raw.nonzeroBitCount == 1) }
    }
}
let s = Word(width:8,signed:true)
check(s.parse("-129",10) == nil && s.parse("128",10) == nil)
check(s.parse("0xff",16) == 255 && s.parse("0B1010 0101",2) == 165 && s.parse("0o377",8) == 255)
check(s.parse("2",2) == nil && s.parse("",10) == nil && s.parse("100",16) == nil)
check(Word.restore("bad") == Word() && Word.restore(Word(width:0).saved) == Word())
check(Word(width:64).parse("18446744073709551616",10) == nil)
print(checks,"checks completed")
