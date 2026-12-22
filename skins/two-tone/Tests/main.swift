import SwiftUI
import AppKit

func luminance(_ color: Color) -> CGFloat {
    let rgb = NSColor(color).usingColorSpace(.sRGB)!
    func linear(_ x: CGFloat) -> CGFloat { pow((x + 0.055) / 1.055, 2.4) }
    return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
}
for surface in [SplitToneSkin.bone, SplitToneSkin.clay] {
    for ink in [Color(white: 0.15), Color(white: 0.235)] {
        let contrast = (luminance(surface)+0.05)/(luminance(ink)+0.05)
        print(contrast)
        expect(contrast >= 4.5, "label contrast")
    }
}
expect(SplitToneSkin.riseTime < SplitToneSkin.fallTime && SplitToneSkin.riseTime > 0.1 && SplitToneSkin.fallTime < 0.3, "short rise, softer return")
for edge in 0...2 {
    let vertical = edge != 0
    for depth: CGFloat in [32, 40, 48, 56, 64, 96] {
        for length: CGFloat in [100, 1600] {
            let size = vertical ? CGSize(width: depth, height: length) : CGSize(width: length, height: depth)
            let axis = SplitAxis(size: size, vertical: vertical, left: edge == 1)
            let rect = CGRect(origin: .zero, size: size)
            let tile = vertical ? rect.insetBy(dx: 3, dy: 25) : rect.insetBy(dx: 25, dy: 3)
            let lift = axis.rise(pressed: false)
            expect(lift >= 3 && lift <= 4 && axis.rise(pressed: true) == lift + 1, "lift range")
            expect(axis.band <= 5 && axis.band <= depth * 0.12, "narrow resting strip")
            let limit = min(10, (depth * 0.22).rounded())
            expect(axis.band + axis.rise(pressed: true) <= limit, "pressed edge clears content")
            var step = ClayStep(axis: axis, tile: tile, rise: 0)
            for progress: CGFloat in [0, 0.25, 0.5, 1, 0.5, 0] {
                step.animatableData = progress * lift
                let path = step.path(in: rect)
                if progress == 0 {
                    expect(path.isEmpty, "fully retracted")
                    continue
                }
                let bounds = path.boundingRect
                expect(rect.contains(bounds), "inside Dock")
                expect(vertical ? bounds.minY == tile.minY && bounds.maxY == tile.maxY : bounds.minX == tile.minX && bounds.maxX == tile.maxX, "tile span")
                let height = edge == 0 ? depth - bounds.minY : (edge == 1 ? bounds.maxX : depth - bounds.minX)
                expect(abs(height - axis.band - progress * lift) < 0.001, "inward motion")
            }
        }
    }
}
