import SwiftUI

for side in [false,true] {
    for size: CGFloat in [12,20,32,38,40,44,48,52,64,80,120] {
        for ratio: CGFloat in [1,1.25,1.5,2,3,4,5] {
            for (w,h) in [(size*ratio,size),(size,size*ratio)] {
                var last: CGFloat = -1
                for step in -12...22 {
                    let m = ShellGeometry(height:h,width:w,lift:CGFloat(step)/20,side:side)
                    let u = m.unit
                    expect(m.start-m.rise-m.tilt > -5.6 && m.base+0.4*u < h+6,"Fits canvas")
                    expect(m.gap >= last,"Opening grows with lift")
                    last = m.gap
                    if step == 20 && size >= 38 {
                        expect((4...6).contains(m.rise),"Full lift")
                        expect(abs(m.tilt)<0.001,"Level at rest on hover")
                    }
                    if step == 10 { expect(m.tilt > 0,"Left leads") }
                    for t: CGFloat in [0.06,0.15,0.3,0.5,0.7,0.85,0.94] {
                        let x = t*w
                        let top = m.y(x,16,upper:true)
                        let foot = m.y(x,13,upper:true)
                        let cream = m.y(x,13)
                        let lower = m.y(x,8.5)
                        let lip = m.y(x,5.5)
                        expect(top > m.start-m.rise+11*u,"Room for top corners")
                        expect(top < foot && foot <= cream,"Upper foot and opening")
                        expect(cream < lower && lower < lip && lip < m.base,"Cream, lower foot and rounded shell")
                        expect(abs(m.base-lip-5.5*u)<0.001,"Lower shell retains depth at every phase")
                        if step > 0 { expect(cream > foot,"Space for strands") }
                        if step == 0 && h >= 72 && w >= 40 && h >= w && side {
                            expect(abs(m.base-lip-5.5)<0.001,"Full lower shell")
                            expect(abs(lower-cream-4.5)<0.001,"Vanilla depth")
                            expect(abs(foot-top-3)<0.001,"Full foot")
                        }
                    }
                }
            }
        }
    }
}
for step in -12...22 {
    let phase = CGFloat(step)/20
    for (w,h,side) in [(CGFloat(40),CGFloat(40),false),(CGFloat(45),CGFloat(40),false),(CGFloat(50),CGFloat(38),true),(CGFloat(52),CGFloat(40),true)] {
        let m = ShellGeometry(height:h,width:w,lift:phase,side:side)
        for offset in -15...15 {
            let x = CGFloat(offset)
            let edge = m.y(w/2+x,16.17,upper:true)-0.35*m.unit
            expect(edge > h/2+sqrt(225-x*x)+1.75,"Ring clears cap")
        }
    }
    let wide = ShellGeometry(height:40,width:170,lift:phase,side:false)
    for x in 4...166 {
        expect(wide.y(CGFloat(x),16.17,upper:true)-0.35 > 29,"Design review clears foot")
    }
}
