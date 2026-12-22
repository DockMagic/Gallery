import SwiftUI

expectEqual(InkBlackSkin.secondary, Color(.sRGB, white: 0.75, opacity: 1))
expectEqual(InkBlackSkin.vermilion, Color(.sRGB, red: 1, green: 64/255, blue: 28/255))
expectEqual(InkTrack.duration, 0.26)
let grey = pow((0.75 + 0.055) / 1.055, 2.4)
expect((grey + 0.05) / 0.05 > 11, "Secondary contrast")
for side in 0...2 {
    let vertical = side != 0
    for count in [0, 1, 6, 24] {
        for depth: CGFloat in [36, 64, 96] {
            func rect(_ a: CGFloat, _ span: CGFloat) -> CGRect {
                vertical ? CGRect(x: 0, y: a, width: depth, height: span)
                         : CGRect(x: a, y: 0, width: span, height: depth)
            }
            let lead: CGFloat = vertical ? 26 : 6
            let tiles = (0..<count).map { rect(lead + CGFloat($0) * 80, 74) }
            let tail = lead + CGFloat(count) * 80 + 10
            var controls = [rect(tail, 1), rect(tail + 8, 26), rect(tail + 36, 26)]
            if vertical { controls.append(rect(1, 20)) }
            let bar = rect(0, tail + 70)
            func track(_ i: Int?) -> InkTrack {
                InkTrack(size: bar.size, vertical: vertical, left: side == 1,
                         tiles: tiles, pin: vertical ? controls.last : nil,
                         trailing: Array(controls.prefix(3)), index: i)
            }
            let home = track(nil).point
            expectEqual(track(count).point, home)
            expectEqual(track(-1).point, home)
            var previous = home
            for i in -1..<count {
                let t = track(i)
                let r = t.diameter / 2
                let path = CGRect(origin: previous, size: .zero)
                    .union(CGRect(origin: t.point, size: .zero)).insetBy(dx: -r, dy: -r)
                expect(bar.contains(path), "Whole circle")
                expect(!controls.contains { path.intersects($0) }, "Clear path")
                expect(t.diameter >= 7 && t.diameter <= 10, "Dot size")
                if i >= 0 {
                    if vertical {
                        expectEqual(t.point.y, tiles[i].midY)
                        expect((t.point.x > depth / 2) == (side == 1), "Inner edge")
                    } else {
                        expectEqual(t.point.x, tiles[i].midX)
                        expect(t.point.y > depth / 2, "Below")
                    }
                    expect(t.point != home, "Leaves home")
                }
                previous = t.point
            }
            expectEqual(track(nil).point, home)
        }
    }
}
