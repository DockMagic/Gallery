import DockMagicKit
import SwiftUI

let colors = OpRippleSkin().colors
expectEqual(colors.text, Color.black, "Primary ink")
expectEqual(colors.secondaryText, Color.black, "Secondary ink")
expectEqual(colors.separator, Color.black, "Divider")
expectEqual(colors.hover, Color.clear, "No rectangular hover fill")
expectEqual(colors.pressed, Color.clear, "No rectangular press fill")
expectEqual(colors.selected, Color.clear, "Keep the white face")
let cycle = RippleLayout.period / RippleLayout.speed
let step = RippleLayout.drift(1.0 / 6)
expect(step > 0 && step < 0.1, "Subpixel creep per frame")
expect(abs(RippleLayout.drift(cycle - 1.0 / 6) + step - RippleLayout.period) < 1e-9, "Loop boundary")
expect(abs(RippleLayout.drift(11 + cycle) - RippleLayout.drift(11)) < 1e-9, "Drift period")

for edge in [DockEdge.bottom, .left, .right] {
    let side = edge != .bottom
    for count in [0, 1, 2, 18] {
        for breadth: CGFloat in [48, 77, 110] {
            let gap: CGFloat = side ? 5 : 10
            let margin: CGFloat = side ? 3 : 6
            var start: CGFloat = side ? 24 : 12
            func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
                side ? CGRect(x:y, y:x, width:h, height:w) : CGRect(x:x, y:y, width:w, height:h)
            }
            var tiles = [CGRect]()
            for i in 0..<count {
                let width: CGFloat = [38, 71, 250][i % 3]
                tiles.append(box(start, margin, width, breadth - margin * 2))
                start += width + gap
            }
            let size = box(0, 0, start + 65, breadth).size
            var c = SkinContext(size: size, edge: edge, tiles: tiles)
            c.separator = box(start + 2, 8, 1, breadth - 16)
            c.addButton = box(start + 12, 3, 18, 18)
            c.settingsButton = box(start + 12, breadth - 21, 18, 18)
            if side { c.pinButton = box(4, breadth/2 - 8, 16, 16) }
            let layout = RippleLayout(c)
            expectEqual(layout.tiles.count, count, "Tile count")
            let checks = layout.checkerboard()
            let full = CGRect(origin: .zero, size: size).insetBy(dx:-0.01, dy:-0.01)
            expect(!checks.ink.isEmpty, "Checkers even on a controls-only Dock")
            expect(full.contains(checks.ink.boundingRect), "Entire checkerboard in bounds")
            expectEqual(layout.gaps.first?.0.maxX, 0, "Checks start at leading edge")
            expectEqual(layout.gaps.last?.1.minX, layout.length, "Checks continue past divider")
            let ink = checks.ink.boundingRect
            expect(abs(ink.minX) < 0.001 && abs(ink.minY) < 0.001 &&
                   abs(ink.maxX-size.width) < 0.001 && abs(ink.maxY-size.height) < 0.001,
                   "Pattern reaches all four edges")
            let corner = RippleLayout.cornerRadius
            var onCurve = true
            for i in 0...14 {
                for x in [CGFloat(i), layout.length-CGFloat(i)] {
                    for y in [CGFloat(0), breadth] {
                        let pt = layout.roundedPoint(x,y)
                        let dx = corner - min(pt.x, size.width-pt.x)
                        let dy = corner - min(pt.y, size.height-pt.y)
                        if abs(hypot(dx,dy)-corner) > 0.001 { onCurve = false }
                    }
                }
            }
            expect(onCurve, "Corners follow the shell arc")
            var contained = true
            for (a,b) in layout.gaps {
                for i in 0...12 {
                    for j in -16...16 {
                        let p = layout.gridPoint(a,b,u:Double(i)/12,v:Double(j)/16)
                        let dx = max(0, corner - min(p.x, size.width-p.x))
                        let dy = max(0, corner - min(p.y, size.height-p.y))
                        if hypot(dx,dy) > corner + 0.001 { contained = false }
                    }
                }
            }
            expect(contained, "All warped grid samples inside rounded edge")
            for frame in [c.pinButton, c.addButton, c.settingsButton].compactMap({$0}) {
                let disc = RippleLayout.disc(frame)
                expectEqual(disc.boundingRect.width, disc.boundingRect.height, "Circular control backing")
                expect(disc.boundingRect.contains(frame), "Disc spans full button diameter")
                expect(disc.contains(CGPoint(x:frame.midX, y:frame.midY)), "Solid white behind glyph")
            }
            if let s = c.separator {
                let cutout = RippleLayout.divider(s)
                expect(cutout.contains(s.origin) && cutout.contains(CGPoint(x:s.maxX,y:s.maxY)),
                       "White clearance around the entire divider")
            }
            for i in 0..<min(3, count) {
                let r = layout.tiles[i], tile = tiles[i]
                let radius = layout.radius(r)
                expect(r.width - 2 * radius >= 14, "Room for stripes even on narrow tiles")
                let lens = RippleLens(radius: radius, lift: 1, side: side)
                let plate = layout.faces[i]
                if side {
                    expect(plate.minX >= tile.minX + 2 && plate.maxX <= tile.maxX - 2,
                           "Continuous margins on both sides")
                } else {
                    expectEqual(plate, tile, "Bottom text area unchanged")
                }
                let bounds = lens.outerPath(plate).cgPath.boundingBoxOfPath
                expect(full.contains(bounds), "Hover fits bar")
                expect(bounds.contains(plate), "Hover wraps all four sides")
                let face = lens.whiteFace(plate)
                let inner = tile.insetBy(dx:8,dy:8)
                for x in [inner.minX, inner.maxX] {
                    for y in [inner.minY, inner.maxY] {
                        expect(face.contains(CGPoint(x:x,y:y)), "All text corners on white at full hover")
                    }
                }
                for lift: CGFloat in [0, 0.5, 1] {
                    let half = r.width / 2
                    let bend = RippleLayout.deflection(half/2,half:half,depth:1,lift:lift)
                    let opposite = RippleLayout.deflection(-half/2,half:half,depth:1,lift:lift)
                    expect(bend == -opposite && (lift == 0 ? bend == 0 : bend > 0), "Outward refraction")
                    let bands = RippleFringe(rect:r,layout:layout,phase:0,lift:lift).bands()
                    let wrapped = RippleFringe(rect:r,layout:layout,phase:RippleLayout.period,lift:lift).bands()
                    var continuous = true
                    for x in 0..<Int(r.width) {
                        let p = layout.point(CGFloat(x)+0.32, 1.5)
                        if bands.contains(p) != wrapped.contains(p) { continuous = false }
                    }
                    expect(continuous, "Stripes meet on loop")
                }
            }
        }
    }
}
