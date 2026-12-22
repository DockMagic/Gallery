import SwiftUI
import AppKit

for length: CGFloat in [70, 180, 420, 870, 1900] {
    for depth: CGFloat in [32, 56, 88] {
        let n = Aura.count(length, depth)
        expect(n >= 3, "all hues")
        for i in 0..<n {
            func shape(_ t: Double) -> CGRect {
                Aura.patch(i, time: t, length: length, depth: depth, count: n)
            }
            let period = Double(18 + i % 3 * 2)
            let sizes = (0...120).map { shape(period * Double($0)/120) }
            expect(abs(shape(0).width - shape(period).width) < 0.001, "repeat")
            let widths = sizes.map { $0.width }
            expect(widths.max()! > widths.min()! * 1.3, "breathing")
            expect(sizes.allSatisfy { $0.midX > 0 && $0.midX < length && $0.midY > 0 && $0.midY < depth && $0.height > depth && $0.width > length/CGFloat(n) }, "full coverage")
        }
    }
}
func luminance(_ color: Color) -> Double {
    let c = NSColor(color).usingColorSpace(.sRGB)!
    func linear(_ v: CGFloat) -> Double { pow((v + 0.055)/1.055, 2.4) }
    return 0.2126*linear(c.redComponent) + 0.7152*linear(c.greenComponent) + 0.0722*linear(c.blueComponent)
}
for text in [PastelAuraSkin.ink, PastelAuraSkin.muted] {
    let ratios = (Aura.tints + [.white, Color(red: 1, green: 0.59, blue: 0.51)]).map { (luminance($0)+0.05)/(luminance(text)+0.05) }
    print(ratios)
    expect(ratios.min()! >= 4.5, "contrast")
}
