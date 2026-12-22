import Foundation

expectEqual(Segment.duration, 0.16)
for vertical in [true, false] {
    for length in [16, 36, 80, 220] {
        let button = length == 16
        let cross = button ? 16 : 42
        let rect = CGRect(x: 4, y: 4, width: vertical ? cross : length, height: vertical ? length : cross)
        func state(_ hover: Bool, _ press: Bool = false) -> Segment {
            Segment(rect: rect, vertical: vertical, button: button, hovered: hover, pressed: press)
        }
        let rest = state(false), hot = state(true), down = state(true, true)
        expectEqual(hot.lift, 1.5)
        expectEqual(rest.lift, 0)
        expectEqual(down.lift, 0)
        expectEqual(rest.plate, hot.plate)
        expect(hot.plate.width >= rect.width - 1 && hot.plate.height >= rect.height - 1, "full plate")
        expect(hot.shade - rest.shade > 0.15 && down.shade < hot.shade, "distinct states")
        let gray = hot.shade * 0.96 + 0.04
        let luminance = pow((gray + 0.055) / 1.055, 2.4)
        expect(1.05 / (luminance + 0.05) > 4.5, "white text on hover over white wallpaper")
        for count in [2, 30] {
            let step = CGFloat(length + 4)
            for index in 1..<count {
                let prior = step * CGFloat(index - 1)
                let next = prior + step
                let end = (vertical ? rest.plate.maxY : rest.plate.maxX) + prior
                let start = (vertical ? hot.plate.minY - hot.lift : hot.plate.minX) + next
                expect(start - end >= 3, "visible gap during lift")
            }
        }
    }
}
