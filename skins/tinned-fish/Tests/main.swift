import Foundation

var positions = 0
var plain = CGFloat.infinity
var loopInset = CGFloat.infinity
var keyInset = CGFloat.infinity
var curlInset = CGFloat.infinity
for side in [false,true] {
    for d: CGFloat in [28,36,45,46.8158,54,65,71,90] {
        for i in 0...4 {
            let t = TinSize(w:side ? d : d*CGFloat(i+1), h:side ? d+16 : d, side:side, index:i)
            let s = t.keyScale
            expect(t.start >= 0 && t.joint > t.start + 3*s, "positive curl width")
            expect(t.joint + 20.1*t.handle <= t.w, "key inside far end")
            expect(t.angle(1)-t.angle(0) > .pi, "key turns over")
            expect(t.axis(0,0) > t.axis(1,0)+3, "travel")
            expect(t.lip - t.axis(1,0) - t.curl(1) > 2.8, "visible lacquer")
            if t.wide && !side {
                plain = min(plain, 5-t.box.minX-4.56*min(0.73,t.relief))
            }
            var safe = true
            let margin:CGFloat = side ? 4 : 6
            for j in 0...100 {
                let p = CGFloat(j)/100
                for press:CGFloat in [0,0.5,1] {
                    let a = t.angle(p)+press*1.14
                    let bow = (4.2*t.projection(a)+2)*t.handle
                    let y = t.axis(p,press)
                    let top = t.bowHeight(a)-bow
                    let stem = min(y,t.bowHeight(a))-2.5*t.handle
                    let roof = y-t.curl(p)-0.46
                    if min(roof,top,stem) < -margin || t.bowHeight(a)+bow+0.8*t.handle > 0.28*t.h {
                        safe = false
                    }
                    if side {
                        loopInset = min(loopInset,margin+top)
                        keyInset = min(keyInset,margin+min(stem,top))
                        curlInset = min(curlInset,margin+roof)
                    }
                    positions += 1
                }
            }
            expect(safe,"outer and inner limits, \(t)")
        }
    }
}
expect(plain >= 4,"wide tile end clearance")
expect(loopInset >= 5,"loop seated on metal")
expect(keyInset >= 2,"entire key clears the bar edge")
expect(curlInset >= 2,"side curl clears the bar edge")
for side in [false,true] {
    let t = TinSize(w:45,h:side ? 61 : 45,side:side,index:2)
    for p:CGFloat in [0.67,1] {
        let width = t.joint-t.start
        let flare = min(1.28*t.keyScale,width/10)*p
        let diameter = 2*(t.curl(p)+t.coilExtra(p))+flare
        let gold = t.lip-t.axis(p,0)-t.curl(p)
        print("45 pt, side",side,"phase",p,"spiral",diameter,"gold",gold)
        expect(diameter >= 7,"legible spiral")
        expect(gold >= 4,"open strip on compact tin")
    }
}
print(positions,"positions. Minimum plain lid",plain,"side loop",loopInset,"key",keyInset,"curl",curlInset)
