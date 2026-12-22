import SwiftUI

expect(Ledger.duration >= 0.25 && Ledger.duration <= 0.4, "single calm pass")
for length: CGFloat in [45, 96, 422, 872, 2400] {
    for gap: CGFloat in [0, 4, 8, 17] {
        let occupied = CGRect(x: gap, y: 0, width: length - 2 * gap, height: 40)
        expectEqual(Ledger.binding(length, ranges: [occupied]), min(gap, 13))
    }
}
for size in [CGSize(width: 52, height: 48), CGSize(width: 172, height: 40),
             CGSize(width: 28, height: 96), CGSize(width: 320, height: 28)] {
    let r = CGRect(origin: .zero, size: size)
    expect(Marker(progress: 0).path(in: r).isEmpty, "no idle mark")
    for step in 1...32 {
        let t = CGFloat(step) / 32
        let p = Marker(progress: t).path(in: r)
        expect(r.contains(p.boundingRect), "stays inside tile")
        expect(abs(p.boundingRect.width - size.width * t) < 0.01, "moves across tile")
        expect(p.contains(CGPoint(x: size.width * t / 2, y: r.midY)), "solid pass")
        expect(p.boundingRect.height > size.height * 0.9, "broad nib")
    }
}
func luminance(_ color: Color) -> Double {
    let c = color.resolve(in: EnvironmentValues())
    return 0.2126 * Double(c.linearRed) + 0.7152 * Double(c.linearGreen) + 0.0722 * Double(c.linearBlue)
}
for fg in [Ledger.ink, Ledger.secondary] {
    for bg in [Ledger.yellow, Color(red: 0.83, green: 0.81, blue: 0.68)] {
        let ratio = (luminance(bg) + 0.05) / (luminance(fg) + 0.05)
        print(ratio)
        expect(ratio >= 4.5, "ink contrast")
    }
}
