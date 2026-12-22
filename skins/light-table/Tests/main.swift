import SwiftUI
for i in 0...200 {
    let t = Double(i)/10
    let a = LightTableSkin.light(t)
    expect(a >= 0.119 && a <= 0.441, "Backlight range")
    expect(abs(a-LightTableSkin.light(t+20)) < 0.00001, "Twenty second cycle")
}
expect(LightTableSkin.light(5) > LightTableSkin.light(15)+0.31,"Breathing amplitude")
for side in [true,false] {
    for n in [1,6,20] {
        func frame(_ start:Int,_ across:Int,_ length:Int,_ width:Int) -> CGRect {
            side ? CGRect(x:across,y:start,width:width,height:length) : CGRect(x:start,y:across,width:length,height:width)
        }
        let end = 24+n*78
        let bar = frame(0,0,end+68,72)
        var objects = (0..<n).map { frame(24+$0*78,5,72,62) }
        objects += [frame(4,28,16,16),frame(end,12,1,48),frame(end+10,14,20,20),frame(end+10,38,20,20)]
        let gaps = LightTableSkin.gaps(bar,objects,side)
        expect(gaps.filter { min($0.width,$0.height)>=8 }.count >= 3,"Room for slides")
        for gap in gaps {
            expect(bar.contains(gap),"Inside frame")
            for object in objects {
                expect(gap.intersection(object).isEmpty,"Clear of widgets and controls")
            }
        }
    }
}
for gray in [0.16,0.30] {
    func lum(_ v:Double)->Double { pow((v+0.055)/1.055,2.4) }
    expect((lum(0.78)+0.05)/(lum(gray)+0.05) > 4.5,"Ink contrast on frosted plate")
}
