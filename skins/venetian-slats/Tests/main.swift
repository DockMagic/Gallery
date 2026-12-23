import Foundation

for depth: CGFloat in [28, 36, 48, 56, 70, 96, 120] {
    let grid = SlatGrid(depth: depth)
    expect(abs(grid.seam(0)+grid.seam(grid.count)-depth) < 0.001, "symmetric margins")
    expect(grid.gap(0) > 0 && grid.gap(1) > 3*grid.gap(0), "visible change on hover")
    expect(grid.gap(1.2) > grid.gap(1) && grid.gap(1.2) < grid.pitch, "press preserves slat")
    for factor in 1...5 {
        let r = CGRect(x: 12, y: 3, width: depth*CGFloat(factor), height: depth-6)
        let ends = SlatGrid.tapes(r)
        expect(ends.count == 2 && ends[0] > r.minX && ends[1] < r.maxX, "two tapes inside tile")
        expect(abs(ends[0]+ends[1]-2*r.midX)<0.001 && ends[1]-ends[0] > 0.75*r.width, "anchored to ends")
    }
}
let samples = (0...192).map { SlatGrid.sway(Double($0)/8) }
expect(samples.allSatisfy { abs($0)<0.8 }, "subpoint motion")
expect(samples.contains { $0 > 0.4 } && samples.contains { $0 < -0.4 }, "both directions")
expect(samples.dropFirst(48).allSatisfy { $0 == 0 }, "still between sways")
func luminance(_ hex: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let v = Double((hex >> shift) & 255)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055, 2.4)
    }
    return 0.2126*channel(16)+0.7152*channel(8)+0.0722*channel(0)
}
for text in [0xfff6e5, 0xe9d8c3] {
    let contrast = (luminance(text)+0.05)/(luminance(0x393a3c)+0.05)
    print(contrast)
    expect(contrast > 4.5, "text on lightest matte face")
}
