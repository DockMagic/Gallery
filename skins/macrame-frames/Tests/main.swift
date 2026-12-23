import Foundation

let angles = (0...400).map { i -> CGFloat in
    let a = Tension.pulling(CGFloat(i)/100)
    return a.angle(1,pressed:false)
}
print("Tassel angles (deg)",(angles.min() ?? 0)*180 / .pi, (angles.max() ?? 0)*180 / .pi)
expect((angles.max() ?? 0)-(angles.min() ?? 0) > 0.96,"persists through a visible return arc")
expectEqual(Tension.pulling(4).swing, 0,"damped to rest")
expectEqual(Tension.pulling(4).progress, 1,"holds the cinch at rest")
let sample = Tension.preview
expect(sample.swing > 0.65 && sample.tight(0) == 1 && sample.tight(1) < 0.5,"mid-effect preview")

var minSpacing = CGFloat.infinity
var minFree = CGFloat.infinity
var cases = 0
for orientation in 0..<3 {
    let vertical = orientation != 0
    let right = orientation == 2
    for depth: CGFloat in [36,44,48,56,67.815789,68,76,88] {
        let rail = Rail(side:vertical,right:right,depth:depth,length:950)
        let s = rail.scale
        for width: CGFloat in [32,39,45,46.816,51,60,72,79,90,135,172,225,320] where width >= 26*s {
            let rect = CGRect(x:8,y:2,width:width,height:depth-4)
            let physical = vertical ? CGRect(x:2,y:8,width:depth-4,height:width) : rect
            expectEqual(rail.local(physical),rect,"map to rod axis")
            for seed in 0..<6 {
                let f = FramePlan(rail,rect,seed)
                let n = f.count
                for lower in [false,true] {
                    for step in 0...24 {
                        let a = Tension.pulling(CGFloat(step)*0.1)
                        let pressed = step == 24
                        var last: CGFloat?
                        var lastPull: CGFloat?
                        for i in 0..<n {
                            let amount: CGFloat = pressed ? 1.13 : a.pull(at:i,count:n,lower:lower)
                            let p = f.center(i,lower:lower,pull:amount)
                            if let last, let lastPull {
                                let distance = (p.x-last)/s
                                minSpacing = min(minSpacing,distance)
                                minFree = min(minFree,distance-6.4*(2-0.31*(lastPull+amount)))
                                expect(lower ? lastPull <= amount : lastPull >= amount,"wave follows the perimeter")
                            }
                            last = p.x
                            lastPull = amount
                            expect(p.x > -f.margin+7*s && p.x < width+f.margin-7*s,"room for corner knots")
                            expect(p.y >= 5*s && p.y <= depth-5*s,"room for cotton and shading")
                            if lower && (i == 0 || i == n-1) {
                                let angle = a.angle(amount,pressed:pressed)
                                for strand in -2...2 {
                                    let dx = 8.3*CGFloat(strand)*0.22
                                    let dy = 7.85-1.3*abs(CGFloat(strand)/4)-0.4*variation(strand)
                                    let tip = abs(dx*sin(angle))+cos(angle)*dy+8.3*0.14+0.42
                                    expect(tip < 10.05,"fringe tip and shadow inside the bar")
                                }
                            }
                        }
                        cases += 1
                    }
                }
            }
        }
    }
}
print(cases,"rows, minimum spacing and gap in scaled points",minSpacing,minFree)
expect(minFree > 0, "knots clear each other through cinch and press")

func luminance(_ hex: Int) -> Double {
    let linear = [16,8,0].map { shift -> Double in
        let v = Double((hex >> shift) & 255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*linear[0]+0.7152*linear[1]+0.0722*linear[2]
}
for ink in [0x341C11,0x5D3825] {
    let ratio = (luminance(0xD7AC7D)+0.05)/(luminance(ink)+0.05)
    print("Contrast against shaded linen",ratio)
    expect(ratio>=4.5,"readable at darkest edge of linen")
}
