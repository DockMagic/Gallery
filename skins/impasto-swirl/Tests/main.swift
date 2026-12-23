import SwiftUI

for side in [false,true] {
    for factor in 1...5 {
        let length = 36 * CGFloat(factor)
        let r = CGRect(x: 5,y: 5,width: side ? 36 : length,height: side ? length : 36)
        let idle = Slab(r,hot: false,down: false)
        let hover = Slab(r,hot: true,down: false)
        let pressed = Slab(r,hot: true,down: true)
        expect(hover.rect.contains(idle.rect), "Lip expands")
        expect(pressed.rect.width < idle.rect.width, "Press compresses")
        for slab in [idle,hover,pressed] {
            let path = slab.contour(0)
            expect(path.contains(CGPoint(x:r.midX,y:r.midY)), "Centre covered")
            expect(r.insetBy(dx:-2,dy:-2).contains(path.boundingRect), "Bounded lip")
        }
    }
}
for length: CGFloat in [80, 420, 1800] {
    expectEqual(glint(1,length)-glint(0,length),14,"Constant speed")
    expect(abs(glint(Double(length+96)/14+0.5,length)+41)<0.001,"Wrap offscreen")
}
func luminance(_ hex: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let v = Double((hex >> shift) & 255)/255
        return v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for ink in [0x102652,0x314564] {
    for face in [0xffe6af,0xe7be80] {
        let ratio = (luminance(face)+0.05)/(luminance(ink)+0.05)
        print(ratio)
        expect(ratio > 4.5,"Ink contrast")
    }
}
for size in [CGSize(width:96,height:42),CGSize(width:52,height:1750),CGSize(width:1800,height:50),CGSize(width:46,height:86)] {
    let outline = rim(size)
    expect(CGRect(origin:.zero,size:size).contains(outline.boundingRect),"Rim within canvas")
    expect(outline.contains(CGPoint(x:size.width/2,y:size.height/2)),"Solid ground")
}
let tile = CGRect(x:3,y:3,width:200,height:40)
let normal = Slab(tile,hot:false,down:false)
let lifted = Slab(tile,hot:true,down:false)
expect((3...4).contains(normal.lip),"Cream lip thickness")
expect(lifted.lip > normal.lip*1.5,"Visible swelling")
var first = PaintMix()
var second = PaintMix()
let samples = (0..<1000).map { _ in first.sample() }
expect(samples.allSatisfy { $0 >= 0 && $0 < 1 },"Palette bounds")
expect(samples == (0..<1000).map { _ in second.sample() },"Stable paint")
expect((3...4).contains(lifted.lip-normal.lip),"Hover adds 3–4 points of paint")
expect((3...4).contains(normal.rect.minX-lifted.rect.minX),"Hover expands outward")
let widths = (0..<500).map { _ in first.width() }
expect(widths.allSatisfy { (6...8).contains($0) },"Broad dabs")
for r in [CGRect(x:2,y:3,width:36,height:36),tile,CGRect(x:8,y:4,width:40,height:200)] {
    for hot in [true,false] {
        let slab = Slab(r,hot:hot,down:false)
        let face = slab.contour(slab.lip)
        let center = CGPoint(x:r.midX,y:r.midY)
        expect(face.contains(center),"Clear central field")
        expect(slab.contour(0).boundingRect.contains(face.boundingRect),"Face inside rim")
    }
}
