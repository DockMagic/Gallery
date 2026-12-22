import SwiftUI

let bar = CGRect(x:0, y:0, width:900, height:55)
let divider = CGRect(x:850, y:10, width:1, height:35)
let add = CGRect(x:865,y:3,width:20,height:20)
let gear = add.offsetBy(dx:0,dy:25)
let water = Lagoon.clearWater(bar, false, [add,gear,divider])
expect(water.maxX == 848, "keep divider and both buttons clear")
let pin = CGRect(x:20,y:3,width:15,height:15)
let end = CGRect(x:4,y:356,width:47,height:1)
let column = Lagoon.clearWater(CGRect(x:0,y:0,width:55,height:390),true,[end,pin])
expect(column.minY == 20 && column.maxY == 354, "swim between pin and divider")
for vertical in [false,true] {
    for length in [35.0,70,130,260,850,1680] {
        let frame = CGRect(x:0,y:0,width: vertical ? 55:length,height:vertical ? length:55)
        let route = Passage(frame,side:vertical)
        expect(route.crossing >= 24, "minimum crossing duration")
        var forward = false, back = false, continuous = true
        var last = route.position(0)
        for tick in 1...Int(16*route.crossing) {
            let current = route.position(Double(tick)/8)
            if current.heading == 1 { forward = true }
            if current.heading == -1 { back = true }
            if !frame.contains(current.head) || abs(current.heading-last.heading) > 0.05 ||
                hypot(last.head.x-current.head.x,last.head.y-current.head.y) > 5 { continuous = false }
            last = current
        }
        expect(forward && back && continuous,"smooth round trip")
    }
}
for p in [CGPoint(20,0),CGPoint(-4,2),CGPoint(0,-40),CGPoint(0,10),.zero] {
    let shift = Humpback.pupil(.zero, toward:p)
    expect(hypot(shift.x,shift.y) <= 2.851, "pupil stays inside eye")
    expect(p == .zero || shift.x*p.x+shift.y*p.y > 0,"eye follows target")
}
for i in 0..<3 {
    let a = Lagoon.wave(0,i)
    expect(Lagoon.wave(0.125,i)>a,"rings expand at 8 fps")
    expect(abs(Lagoon.wave(5.4,i)-a)<0.000001,"ring repeats")
    expect(abs(Lagoon.wave(1.8,i)-Lagoon.wave(0,(i+1)%3))<0.000001,"even spacing")
}

// Composite the lightest painted areas with the translucent plate in sRGB.
func contrast(_ rgb:Int, _ hover:Bool) -> Double {
    func channel(_ color: Int,_ shift: Int) -> Double { Double((color >> shift) & 255)/255 }
    func linear(_ shift:Int) -> Double {
        var x = mix(channel(rgb,shift),channel(0x010b26,shift),hover ? 0.52:0.435)
        if hover { x = mix(x,channel(0x00bcf9,shift),0.16) }
        return x < 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    return 1.05/(0.05+0.2126*linear(16)+0.7152*linear(8)+0.0722*linear(0))
}
for hover in [false,true] {
    let ratios = [0x54c6f4,0x86c6e2,0x8fcce4,0x96cee5,0x228edb,0x107598,0x084379,0x90d0e5,0x82cffa,0x72cfff].map { contrast($0,hover) }
    print("Minimum sample contrast",ratios.min() ?? 0)
    expect(ratios.allSatisfy { $0 >= 4.5 }, "white on whale and sea")
}
