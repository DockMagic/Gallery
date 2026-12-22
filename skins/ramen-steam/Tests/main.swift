import Foundation
for side in [false,true] {
    for count in [1,6,32] {
        func rect(_ x:Double,_ y:Double,_ w:Double,_ h:Double)->CGRect {
            side ? CGRect(x:y,y:x,width:h,height:w) : CGRect(x:x,y:y,width:w,height:h)
        }
        let end = Double(count)*54
        let area = rect(4,4,end+54,40)
        var used = (0..<count).map {rect(5+Double($0)*54,3,50,42)}
        used += [rect(end+6,5,1,38),rect(end+23,4,19,19),rect(end+23,25,19,19)]
        let gaps = spaces(area,used)
        expect(gaps.contains{min($0.width,$0.height)>=15},"egg fits")
        expect(gaps.allSatisfy{r in area.contains(r) && !used.contains{r.intersection($0).width > 0 && r.intersection($0).height > 0}},"clear of controls and tiles")
    }
}
for d in [2.4,5.6] {
    for i in 0...900 {
        let t = Double(i)/9
        let f = cycle(t,d)
        expect(f>=0 && f<1,"phase in bounds")
        let delta = abs(f-cycle(t+d,d))
        expect(min(delta,1-delta)<0.00001,"loops smoothly")
        let y = 27+2.5*sin(t*2.6)
        expect(y>=24.5 && y<=29.5,"tips remain near ripple")
    }
}
func luminance(_ rgb:[Double])->Double {
    let c = rgb.map { pow(($0/255+0.055)/1.055,2.4) }
    return c[0]*0.2126+c[1]*0.7152+c[2]*0.0722
}
let worst = [104.0,31,6].map{$0*0.79+255*0.21}
for text in [[255.0,246,217],[255.0,229,183]] {
    let ratio = (luminance(text)+0.05)/(luminance(worst)+0.05)
    print(ratio)
    expect(ratio>4.5,"cream over hover plate")
}
