import SwiftUI

expectEqual((0..<16).filter(Relief.major), [0,5,10,15])
var error = 0.0
var step = 0.0
for (i, loop) in Relief.loops.enumerated() {
    for point in loop {
        let z = cos(.pi*point.x)+cos(.pi*point.y)
        error = max(error, abs(z - (2-(Double(i)+0.62)/4)))
        for frame in 0..<445 {
            let t = Double(frame)*Relief.speed/6
            let p = Relief.warp(point.x,point.y,t)
            let q = Relief.warp(point.x,point.y,t+Relief.speed/6)
            step = max(step,hypot((p.x-q.x)*120,(p.y-q.y)*62))
        }
    }
}
expect(error < 0.00001,"Contour elevation")
expect(step > 0.1 && step < 1,"Subpoint motion at 6 fps")
print("Peak step", step)
for w in [32.0,50,180,340] {
    for h in [32.0,50,180,340] {
        let r = CGRect(x: 0,y: 0,width: w,height: h)
        for inset in [0.0,2.35,4.7] {
            let curve = Relief.ridge(r.insetBy(dx: inset,dy: inset))
            expect(curve.contains(CGPoint(x:w/2,y:h/2)), "Encloses center")
            expect(r.insetBy(dx:-1,dy:-1).contains(curve.boundingRect),"Within margin")
        }
    }
}
func luminance(_ color: Color) -> Double {
    let c = color.resolve(in: EnvironmentValues())
    return Double(c.linearRed)*0.2126 + Double(c.linearGreen)*0.7152 + Double(c.linearBlue)*0.0722
}
let background = Color(red: 0.463, green: 0.2272, blue: 0.1526)
let text = Color(red: 0.94, green: 0.81, blue: 0.72)
let contrast = (luminance(text)+0.05)/(luminance(background)+0.05)
print("Secondary contrast",contrast)
expect(contrast > 4.5,"Secondary text contrast")
