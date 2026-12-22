import Foundation

expect(Ledge.lift > 0.15 && Ledge.lift < 0.35, "brief hover transition")
func linear(_ value: Double) -> Double {
    pow((value + 0.055)/1.055,2.4)
}
func luminance(_ rgb: [Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0) { $0 + linear($1.0/255)*$1.1 }
}
let brightest = [9.0,22,30].map { $0*Ledge.opacity + 255*(1-Ledge.opacity) }
for ink in [[239.0,245,246],[255,255,255]] {
    let ratio = (luminance(ink)+0.05)/(luminance(brightest)+0.05)
    print("Plate contrast over white",ratio)
    expect(ratio >= 4.5,"legible on white desktop")
}
for length in [120.0,360,1100,2400] {
    let group = CGRect(x:length-42,y:2,width:24,height:56)
    let slot = CGRect(x:group.maxX,y:3,width:18,height:29)
    let result = Ledge.shellRect(slot,[group])
    expect(result.map { slot.contains($0) && $0.width >= 10 } ?? false,"whole shell")
    expect(Ledge.shellRect(slot,[group,slot]) == nil,"skip occupied slot")
    for h in [42.0,50,64,84] {
        let tile = CGRect(x:8,y:4,width:length-65,height:h-8)
        let plate = Ledge.plate(tile,bottom:true,height:h)
        expect(abs(plate.maxY-Ledge.lip(h)) < 0.01,"plate meets shelf")
        expect(h-plate.maxY > 10,"exposed shelf")
        let side = CGRect(x:3,y:length-90,width:54,height:h)
        let upright = Ledge.plate(side,bottom:false,height:length)
        expect(side.maxY-upright.maxY >= 7 && upright.height > h*0.8,"side ledge and hover space")
    }
}
expect(Ledge.shellRect(CGRect(x:0,y:0,width:8,height:22),[]) == nil,"avoid specks")
