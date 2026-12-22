import SwiftUI
for i in 0...100 {
    let t = CGFloat(i)/100
    let a = Crop.roll(t)
    expect(a >= 0 && a < 0.56, "bounded rotation")
    expect(4*a+8.8 < 11,"fruit and stem stay in frame")
    expect(Crop.turns(t) >= 1 && Crop.turns(t) < 2,"curl remains open")
}
expect(Crop.roll(0.5)>0.5 && Crop.roll(1)<0.13,"roll settles")
expect(Crop.turns(1)>Crop.turns(0)+0.8,"tightens")
for b: CGFloat in [24,32,44,50,58,90] {
    for gap: CGFloat in [14,20,48,96,800] {
        let k = Field.scale(b,44,gap)
        expect(10*k <= gap && 32*k <= b,"crop fits between controls")
        expect(35*min(k,b/39) <= b,"side curl fits")
    }
}
for n in 1...100 {
    for h in 0..<n {
        let i = min(h,max(0,n-2))
        expect(abs(Field.phase(i,n,h)) == 1,"nearest fruit rolls")
        expect(Field.phase(i,n,nil) == 0,"idle")
        if i%6 == 2 { expect(Field.phase(i-1,n,h) != 0,"pumpkin joins gourd") }
        if h > 0 { expect(Field.phase(i,n,h-1) != Field.phase(i,n,h),"motion on transition") }
    }
}
expect(Crop.roll(-0.5) < -0.5 && Crop.turns(-1) == Crop.turns(1),"reverse roll tightens")
func light(_ rgb:[Double]) -> Double {
    let v = rgb.map { pow(($0/255+0.055)/1.055,2.4) }
    return v[0]*0.2126+v[1]*0.7152+v[2]*0.0722
}
for base in [[53.0,15,33],[32.0,19,38]] {
    let a = base[0]==53 ? 0.675 : 0.665
    let bg = base.map { ($0*a+255*(1-a))*0.985+255*0.015 }
    let contrast = (light([255,235,200])+0.05)/(light(bg)+0.05)
    print(contrast)
    expect(contrast >= 4.5,"secondary cream over brightest scenery")
}
