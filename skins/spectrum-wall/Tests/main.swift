expectEqual([0.0,0.50,0.51,0.75,0.76,1].map(Meter.band),[0,0,1,1,2,2])
expectEqual(Meter.ease(-1),0)
expectEqual(Meter.ease(0.325),0.5)
expectEqual(Meter.ease(0.7),1)
expectEqual(Meter.hill(0.5),1)
var worstDrop = 0.0
var worstStep = 0.0
var trailing = 0
var valid = true
for i in 0...50 {
    let x = Double(i)
    let u = x/100
    valid = valid && abs(Meter.hill(u)-Meter.hill(1-u)) < 1e-8
    var last = Meter.level(x,0)
    var high = Meter.peak(x,0)
    for j in 1...300 {
        let t = Double(j)/10
        let l = Meter.level(x,t)
        let p = Meter.peak(x,t)
        valid = valid && l >= 0 && p >= l && p <= 1
        if p-l > 0.12 { trailing += 1 }
        worstDrop = max(worstDrop,high-p)
        worstStep = max(worstStep,abs(l-last))
        last = l
        high = p
    }
}
print(worstDrop,worstStep,trailing)
expect(valid,"levels and hill symmetry")
expect(worstStep < 0.065,"smooth columns")
expect(worstDrop < 0.045 && trailing > 1000,"slow release")
