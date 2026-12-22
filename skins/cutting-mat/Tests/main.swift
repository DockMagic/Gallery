import Foundation

for (t, target) in [(0.0,0.0),(6,0.5),(12,1),(18,0.5),(24,0)] {
    expect(abs(Measure.shine(t)-target) < 0.00001, "24 second sheen")
}
for length: CGFloat in [100,180,420,872,1400,2400] {
    for depth: CGFloat in [36,48,56,72,92] {
        let pitch = Measure.stops(depth,12)[1]
        let columns = Measure.stops(length,pitch)
        let start = columns[1]
        let step = start*5
        expectEqual(columns.last!, length)
        for i in columns.indices {
            expect(abs(columns[i]-CGFloat(i)*start)<0.00001, "uniform grid")
        }
        let divider = CGRect(x:length-50,y:0,width:2,height:1)
        for gap in stride(from:CGFloat(5),to:length,by:5) {
            if let x = Measure.knifeCenter(gap,start,step,length,[divider]) {
                expect(x>=20 && x<=length-20,"whole knife")
                expect(x+20<=divider.minX || x-20>=divider.maxX,"clear of divider")
                expect(abs((x-start).remainder(dividingBy:step))>=25.99,"clear of labels")
            }
        }
    }
}
expectEqual(Measure.knifeCenter(310,12,60,872,[]),282)
expectEqual(Measure.knifeCenter(145,12,60,420,[]),162)
let gaps = Measure.gaps([CGRect(x:24,y:0,width:30,height:1),CGRect(x:0,y:0,width:20,height:1)],length:56)
expectEqual(gaps.count,1)
expectEqual(gaps[0].midX,22)
