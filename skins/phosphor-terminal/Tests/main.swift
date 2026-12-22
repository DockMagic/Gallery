import SwiftUI
import AppKit

expect(CRT.blink(0) && !CRT.blink(0.875) && CRT.blink(1.5), "cursor duty cycle")
expect(CRT.sweep(0) == 0 && CRT.sweep(2) == 0.5 && CRT.sweep(4) == nil && CRT.sweep(9) == 0, "sweep and pause")
expect(CRT.typed(-1) == 0 && CRT.typed(0.45) == 0.5 && CRT.typed(2) == 1, "selection steps")
for count in [1, 6, 35] {
    for side in [false, true] {
        let length = CGFloat(count*48)
        let size = side ? CGSize(width: 56, height: length+20) : CGSize(width: length+40, height: 48)
        var blocks = (0..<count).map { i in
            let a = CGFloat(i*48)
            return side ? CGRect(x: 3,y: a+20,width: 50,height: 44) : CGRect(x: a+3,y: 4,width: 42,height: 40)
        }
        blocks.append(side ? CGRect(x: 20,y: 1,width: 16,height: 16) : CGRect(x: length+20,y: 3,width: 16,height: 42))
        if let gap = CRT.gap(size: size, blocked: blocks, rows: [side ? 9 : 24]) {
            expect(CGRect(origin: .zero,size: size).contains(gap) && !blocks.contains { $0.intersects(gap) }, "clear prompt")
        } else { expect(false,"missing prompt") }
    }
}
let small = CGSize(width: 20,height: 20)
expect(CRT.gap(size: small,blocked: [CGRect(origin:.zero,size:small)],rows:[10]) == nil,"omit if full")

func channels(_ color: Color) -> [Double] {
    let rgb = NSColor(color).usingColorSpace(.sRGB)!
    return [rgb.redComponent, rgb.greenComponent, rgb.blueComponent]
}
func luminance(_ rgb: [Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0) { sum, pair in
        let v = pair.0
        return sum + pair.1 * (v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4))
    }
}
for alpha in [0.0,0.09,0.16,0.11] {
    let tint = 1 - (1-alpha)*(1-0.056)*(1-0.052)
    let bg = zip(channels(CRT.center),channels(CRT.green)).map { $0*(1-tint)+$1*tint }
    for color in [CRT.mint, CRT.secondary] {
        let ratio = (luminance(channels(color))+0.05)/(luminance(bg)+0.05)
        print(ratio)
        expect(ratio >= 4.5,"text contrast at peak glow")
    }
}
