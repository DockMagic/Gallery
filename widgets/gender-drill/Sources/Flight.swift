import SwiftUI

// Coordinates are fractions of the distance from the hook to the rim.
struct Flight {
    var x:CGFloat = 0
    var y:CGFloat = 0
    var width:CGFloat = 1
    var height:CGFloat = 1
    var tilt:CGFloat = 0
    var give:CGFloat = 0
    static func duration(hit:Bool) -> Double { hit ? 0.75 : 1.08 }
    init(_ time:CGFloat, target:Int, hit:Bool, small:Bool) {
        let side = CGFloat(target-1)
        let sign:CGFloat = target == 0 ? -1:1
        let scale:CGFloat = small ? 0.26:0.35
        func progress(_ start:CGFloat,_ end:CGFloat) -> CGFloat {
            min(1,max(0,(time-start)/(end-start)))
        }
        func pulse(_ start:CGFloat,_ end:CGFloat) -> CGFloat {
            let t = progress(start,end)
            return 4*t*(1-t)
        }
        let t = progress(0,0.35)
        x = side*t
        y = t*t
        width = 1-(1-scale)*t
        height = width
        tilt = sign*5*t
        guard time >= 0.35 else {return}
        if hit {
            let drop = progress(0.35,0.51)
            y += 0.38*drop - 0.13*pulse(0.51,0.67) + 0.02*pulse(0.67,0.75)
            tilt *= 1-drop
            give = 0.13*pulse(0.43,0.61) + 0.04*pulse(0.61,0.75)
        } else {
            let squash = pulse(0.35,0.49)
            let back = progress(0.44,0.82)
            let spring = pulse(0.44,0.82)
            let bounce = pulse(0.82,0.98)
            let settle = pulse(0.98,1.08)
            x = side*(1-back) + sign*(side == 0 ? 0.38:-0.12)*spring
            y = 1-back - 0.58*spring - 0.13*bounce - 0.045*settle
            // The tile's hook sits at the very top. Rebound down from it.
            if small { y += 0.43*bounce + 0.16*settle }
            width = scale+(1-scale)*back*back + scale*0.14*squash
            height = width*(1-0.56*squash)
            tilt = sign*(5*(1-back)+15*squash-16*spring+5*bounce-2*settle)
        }
    }
}
