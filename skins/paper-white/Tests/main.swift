import Foundation

func luminance(_ value: Double) -> Double {
    pow((value + 0.055) / 1.055, 2.4)
}
for ink in [PaperWhiteSkin.ink, PaperWhiteSkin.grey] {
    let contrast = (luminance(0.922 * 0.969) + 0.05) / (luminance(ink) + 0.05)
    print("Conservative paper contrast", contrast)
    expect(contrast >= 4.5, "Readable on darkest grain")
}
expect(PaperWhiteSkin.grain != nil, "Texture generated")
for (w,h) in [(16,16),(24,18),(172,40),(51,50),(48,320),(620,64)] {
    let r = CGRect(x: 3,y: 4,width: w,height: h)
    let up = PaperCard(rect: r, hovered: true, pressed: false)
    expect(up.unit > 0 && up.unit <= 1, "Bounded lift")
    expectEqual(up.depth, 1)
    expectEqual(PaperCard(rect: r, hovered: true, pressed: true).depth, 0.24)
    expectEqual(PaperCard(rect: r, hovered: false, pressed: false).depth, 0)
}
let d = PaperCard.damping
let overshoot = exp(-Double.pi * d / sqrt(1 - d*d))
let settling = 4 * PaperCard.response / (2 * Double.pi * d)
print("Spring overshoot and approximate settling seconds", overshoot, settling)
expect(overshoot > 0.01 && overshoot < 0.06 && settling < 0.45, "Small bounce and quick settling")
