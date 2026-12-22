import SwiftUI
for start in [0.0, 8, 80000] {
    expect(Lab.scan(start) == 0, "starts at edge")
    expect(Lab.scan(start + 4) == nil && Lab.scan(start + 7.99) == nil, "rests")
    for length: CGFloat in [64, 192, 1800, 3600] {
        for frame in 0..<48 {
            let offset = length * (Lab.scan(start + Double(frame)/12) ?? -1)
            expect(abs(offset - length * CGFloat(frame)/48) < 0.001, "constant speed")
        }
    }
}
for vertical in [true, false] {
    for gap: CGFloat in [0, 2, 4, 6, 12, 18] {
        for length: CGFloat in [20, 48, 240] {
            let tile = CGRect(x: gap, y: gap, width: vertical ? 48 : length, height: vertical ? length : 48)
            let size = CGSize(width: tile.maxX + gap, height: tile.maxY + gap)
            let caliper = Caliper(tile: tile, size: size, occupied: [tile], vertical: vertical)
            let closed = caliper.path(open: 0).boundingRect
            let opened = caliper.path(open: 1).boundingRect
            expect(CGRect(origin: .zero, size: size).contains(opened), "within Dock")
            let travel = vertical ? closed.minY - opened.minY : closed.minX - opened.minX
            expect(gap >= 11 ? travel == 8 : travel <= gap, "gap limited")
            for phase in [0.0, 0.5, 1.0] {
                let jaws = caliper.path(open: phase)
                let safe = tile.insetBy(dx: 4.1, dy: 4.1)
                let overlap = jaws.intersection(Path(safe)).cgPath.boundingBoxOfPath
                expect(!jaws.intersection(Path(tile)).cgPath.boundingBoxOfPath.isEmpty || phase > 0, "closed jaw touches pad")
                expect(overlap.isEmpty, "clear text")
            }
        }
    }
}
let center = CGRect(x: 50, y: 0, width: 40, height: 40)
let neighbors = [center.offsetBy(dx: -45, dy: 0), center.offsetBy(dx: 46, dy: 0)]
let arms = Caliper(tile: center, size: CGSize(width: 150, height: 40), occupied: neighbors, vertical: false)
expect(arms.before == 5 && arms.after == 6, "neighbor clearance")
func channels(_ color: Color) -> [Double] {
    let rgb = color.resolve(in: EnvironmentValues())
    return [Double(rgb.red), Double(rgb.green), Double(rgb.blue)]
}
func luminance(_ rgb: [Double]) -> Double {
    zip(rgb, [0.2126,0.7152,0.0722]).reduce(0.0) { sum, pair in
        sum + pair.1 * pow((pair.0 + 0.055)/1.055, 2.4)
    }
}
let background = channels(Lab.teal).map { 1 - (1 - $0) * (1 - 0.965 * (1 - Lab.scanOpacity) * 0.88) }
for color in [Lab.ink, Lab.slate] {
    let ratio = (luminance(background)+0.05)/(luminance(channels(color))+0.05)
    print(ratio)
    expect(ratio >= 4.5, "pressed under scan")
}
