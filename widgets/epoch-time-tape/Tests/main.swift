let utc = TimeZone(secondsFromGMT:0)!
let ny = TimeZone(identifier:"America/New_York")!
for (input,expected) in [(" 1700000000\n",1700000000000 as Int64),("1700000000123",1700000000123),("-0.001",-1),("-1.2",-1200),("0",0),("2147483648",2147483648000)] {
    expect(Record(raw:input).millis == expected, "Conversion check")
}
for input in ["","1e6","nan","-","1.2345","12.3.4","9223372036854775808","-9223372036854775808","253402300800000"] { expect(Record(raw:input).millis == nil, "Conversion check") }
for n in [Record.bounds,-1,0,1,123456789,Record.last] {
 expect(Record(raw:String(n),unit:.milliseconds).millis == n, "Conversion check")
 expect(Record(raw:Record.seconds(n),unit:.seconds).millis == n, "Conversion check")
}
expect(Record.stamp(-1,zone:utc) == "Dec 31, 1969  23:59:59.999", "Conversion check")
expect(Record.stamp(951782400000,zone:utc).contains("Feb 29, 2000"), "Conversion check")
expect(Record.stamp(1710053999000,zone:ny).contains("01:59:59"), "Conversion check")
expect(Record.stamp(1710054000000,zone:ny).contains("03:00:00"), "Conversion check")
let now = Date(timeIntervalSince1970:0)
expect(Record.relative(-259200000,now:now) == "3 days ago", "Conversion check")
expect(Record.relative(60000,now:now) == "in 1 minute", "Conversion check")
var r = Record(raw:"0123",unit:.milliseconds)
for n:Int64 in [1,2,3,4,2] {r.remember(n)}
expect(r.recent == [2,4,3], "Conversion check")
let saved = try JSONEncoder().encode(r)
let restored = try JSONDecoder().decode(Record.self,from:saved)
expect(r == restored && restored.millis == 123, "Conversion check")
for second in 0...4 {
    let shift = Punches.offset(tick: 1797984000 + second, pitch: 6)
    expect(shift == [0, -1.5, -3, -4.5, 0][second], "Tape advances and wraps within one pitch")
}
print("All checks passed")
