import Foundation
import SwiftUI
expectEqual(Score.hop(-0.1),0)
expectEqual(Score.hop(0.69),0)
expect(abs(Score.hop(0.34)-1) < 0.0001,"Hop peaks halfway")
for i in 0..<90 {
    for tick in 0..<600 {
        let t = Double(tick)/8
        let d = Score.drift(t,i)
        expect(abs(d) <= 1 && abs(d-Score.drift(t+0.125,i)) < 0.012,"Bounded smooth drift")
    }
}
let button = CGRect(x:42,y:5,width:18,height:18)
expect(!Score.clear(CGRect(x:36,y:1,width:8,height:10),[button]),"Exclude button")
expect(Score.clear(CGRect(x:23,y:0,width:15,height:11),[button]),"Keep whole phrase")
for height: CGFloat in [32, 40, 48, 56, 80, 420] {
    for y in [7.5, height-7.5, 9, height-12, height/2] {
        let rules = Score.staffLines(y)
        expectEqual(rules.count,5)
        expect(rules.first! >= 1 && rules.last!+0.8 <= height-1,"Staff inside paper")
        for (a,b) in zip(rules,rules.dropFirst()) {
            expect(b-a >= 3 && a == floor(a),"Distinct aligned ink lines")
        }
        for width: CGFloat in [32,48,56,88,140,400,872,2032] {
            for side in [false,true] {
                let n = side ? 2 : max(1,Int(width/34))
                let inset: CGFloat = side ? (width >= 48 ? 12 : 0) : 3
                let step = (width-inset-(side ? 0 : 3))/CGFloat(n)
                for i in 0..<n {
                    for d: CGFloat in [-1,1] {
                        let jump: CGFloat = side ? 3 : (y == 7.5 ? 0.65 : 2.2)
                        let (center,z) = Score.placement(start:inset+step*CGFloat(i),width:step,
                            y:y,desired:side ? 1.02 : 0.94,drift:d,hop:jump,height:height)
                        expect(center.x-11*z >= 0.99 && center.x+11*z <= width-0.99,"Whole note heads and flags")
                        expect(center.y-(6.2+jump)*z >= 0.99 && center.y+6.2*z <= height-0.99,"Full hop and stem clearance")
                    }
                }
            }
        }
    }
}
let skin = SheetScoreSkin()
expectEqual(skin.name,"Sheet Score")
expectEqual(skin.colors.text,Color.black)
expectEqual(skin.colors.secondaryText,Color.black)
