import SwiftUI
expectEqual(Inlay.reflection(0), 0)
expectEqual(Inlay.reflection(3.5), 0.5)
expectEqual(Inlay.reflection(26), 0)
expect(Inlay.reflection(7) == nil && Inlay.reflection(25.99) == nil, "Quiet interval")
for side in [true,false] {
    for length in [32.0, 170, 1200] {
        let a = CGRect(x:0,y:0,width:side ? 50 : length,height:side ? length : 40)
        for gap in [2.0,4,6,12] {
            let b = a.offsetBy(dx:side ? 0 : length+gap,dy:side ? length+gap : 0)
            let d = Inlay.diamond(a,b,side:side)
            expect((d != nil) == (gap >= 4), "Skip narrow gaps")
            if let d {
                expect(!a.intersects(d) && !b.intersects(d), "Clear of both tiles")
                expect(min(d.width,d.height) >= 4, "Visible")
            }
        }
    }
}
func luminance(_ rgb: Int) -> Double {
    let color = wood(rgb).resolve(in: EnvironmentValues())
    return 0.2126 * Double(color.linearRed) + 0.7152 * Double(color.linearGreen) + 0.0722 * Double(color.linearBlue)
}
for ink in [0xfff4da, 0xf6dcba] {
    for base in [0x64311d, 0x522515, 0x784027] {
        expect((luminance(ink)+0.05)/(luminance(base)+0.05) >= 4.5, "Cream on walnut")
    }
}
