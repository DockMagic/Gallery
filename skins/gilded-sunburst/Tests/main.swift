import SwiftUI
for l: CGFloat in [80, 160, 850, 2400] {
    let radius = min(110, l*0.24)
    expectEqual(sweep(0,l,radius), -radius)
    expect(abs(sweep(1.8,l,radius)! - l/2) < 0.001,"center")
    expect(sweep(3.6,l,radius) == nil,"rest")
    expectEqual(sweep(6.5,l,radius), -radius)
    for size in [CGSize(width:l,height:40),CGSize(width:52,height:l)] {
        let r = CGRect(origin:.zero,size:size)
        let p = steps(r,6)
        expectEqual(p.boundingRect,r)
        expect(p.contains(CGPoint(x:r.midX,y:r.midY)),"black center")
        for x in [1,r.width-1] {
            for y in [1,r.height-1] { expect(!p.contains(CGPoint(x:x,y:y)),"notch") }
        }
    }
}
let colors = GildedSunburstSkin().colors
for color in [colors.text, colors.secondaryText] {
    let rgb = color!.resolve(in: EnvironmentValues())
    let y = 0.2126*rgb.linearRed + 0.7152*rgb.linearGreen + 0.0722*rgb.linearBlue
    print((y+0.05)/0.05)
    expect(y > 0.175,"contrast")
}
expectEqual(colors.hover,Color.clear)
expectEqual(colors.pressed,Color.clear)

for bottom in [true, false] {
    for width: CGFloat in [32, 52, 172, 260] {
        let tile = CGRect(x:4, y:4, width:width, height:40)
        let a = frameRect(tile, bottom:bottom)
        let b = frameRect(tile.offsetBy(dx:bottom ? width+6 : 0, dy:bottom ? 0 : 43), bottom:bottom)
        let gap = gapFan(a,b,bottom:bottom)
        expect(!gap.intersects(a) && !gap.intersects(b),"ornament clears both frames")
        expect(gap.width > 6 && gap.height > 4,"room for distinct rays")
        let above: CGFloat = bottom ? 0 : a.maxY
        var previous: CGFloat = 0
        for amount: CGFloat in [0,0.2,0.5,0.8,1] {
            let box = crownRect(b,above:above,amount:amount,small:false)
            expect(box.minY > above && box.maxY <= b.minY+1.701,"rays stay above black interior")
            expect(abs(box.midX-b.midX) < 0.001 && box.width >= previous,"symmetric opening")
            previous = box.width
        }
        expect(previous > b.width*0.95,"wide crown")
    }
}
