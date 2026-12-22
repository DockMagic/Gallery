import SwiftUI
for i in 0..<60 {
    let period = Double(9 + i % 5)
    for j in 0..<80 {
        let t = Double(j) / 6
        let a = Club.wobble(t, i)
        expect(abs(a) <= 1, "bounded wobble")
        expect(abs(a - Club.wobble(t + period, i)) < 1e-10, "smooth loop")
        expect(abs(a - Club.wobble(t + 1/6, i)) < 0.12, "small frame steps")
    }
}
for length in [32, 80, 300, 1200] {
    for side in [true, false] {
        let r = CGRect(x: 4, y: 5, width: side ? 90 : length, height: side ? length : 50)
        let lift = Club.lift(r, active: true, down: false, small: false)
        expect(lift >= 2 && lift <= 2.5 && r.minY > lift, "hover stays in bounds")
        expectEqual(Club.lift(r, active: false, down: false, small: false), 0)
        expectEqual(Club.lift(r, active: true, down: true, small: false), 0)
        expectEqual(Club.lift(r, active: true, down: false, small: true), 1)
    }
}
expectEqual(Club.lift(.zero, active: true, down: false, small: false), 0)
let mint = Club.mint.resolve(in: EnvironmentValues())
let coral = Club.coral.resolve(in: EnvironmentValues())
let lemon = Club.lemon.resolve(in: EnvironmentValues())
let cobalt = Club.cobalt.resolve(in: EnvironmentValues())
expect(mint.green > mint.blue && mint.blue > mint.red, "mint")
expect(coral.red > 0.95 && coral.green < 0.35, "coral")
expect(lemon.green > 0.8 && lemon.blue < 0.1, "lemon")
expect(cobalt.blue > 0.9 && cobalt.red < 0.1, "cobalt")

for width: CGFloat in [44, 64, 96, 128] {
    for count in [1, 6, 24] {
        for gap: CGFloat in [1, 3, 4, 6, 10] {
            let size = CGSize(width: width, height: CGFloat(90 + 64 * count))
            let tiles = (0..<count).map { n in
                CGRect(x: gap, y: CGFloat(34 + n*64), width: width-2*gap, height: 58)
            }
            let pin = CGRect(x: width/2-10, y: 6, width: 20, height: 20)
            let controls = [CGRect(x: width/2-20, y: size.height-36, width: 40, height: 24)]
            let accents = Club.sideAccents(size, tiles: tiles, pin: pin, buttons: controls, separator: nil)
            expect(accents.count <= 2*count+2, "sparse layout")
            if width >= 96 { expect(accents.count >= 2, "use open pockets") }
            for a in accents {
                expect(CGRect(origin: .zero, size: size).contains(a.box), "full motion inside Dock")
                for r in tiles + controls + [pin] {
                    expect(!a.box.intersects(r), "motion clear of occupied frames")
                }
                if a.kind >= 7 {
                    expect(!tiles.contains { Club.touchesPlate(a.box, tile: $0) }, "clear of lifted plates and shadows")
                    expect(a.box.maxY < controls[0].minY, "no settings decoration")
                }
                if gap < 3 && a.kind >= 11 {
                    expect(a.box.maxY <= 34 || a.box.minY >= size.height-56, "skip narrow tile edges")
                }
            }
        }
    }
}
let row = (0..<6).map { CGRect(x: 4, y: 32+76*$0, width: 88, height: 70) }
let marks = Club.sideAccents(CGSize(width: 96, height: 540), tiles: row, pin: nil, buttons: [], separator: nil)
print(marks.map { $0.kind })
for k in [7,8,9,10,11,12] {
    expect(marks.contains { $0.kind == k }, "side pattern includes \(k)")
}
