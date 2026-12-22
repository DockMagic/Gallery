import SwiftUI

// The measured axes must stay in screen coordinates even on the side Docks.
for edge in 0...2 {
    let d = Dimension(tile: CGRect(x: 8, y: 2, width: 105.9, height: 53.4),
                      side: edge != 0, left: edge == 1)
    expectEqual(d.width, "106")
    expectEqual(d.height, "53")
}
func phase(_ fraction: Double) -> StrokePhase { StrokePhase(seconds: fraction * 13, offset: 0) }
expect(phase(0).progress == 0 && phase(0).strength == 0, "invisible at reset")
expect(phase(0.2).progress < phase(0.4).progress, "sketches progressively")
expect(phase(0.52).progress == 1 && phase(0.52).strength == 1, "holds finished line")
expect(phase(0.81).strength > phase(0.95).strength, "fades out")
expect(phase(1).strength == 0, "seamless reset")
var smooth = true
for sample in 0...104 {
    let t = Double(sample)/8
    var drawing = false
    for i in 0..<3 {
        let offset = 0.37 * Double(i) + 0.16
        let now = StrokePhase(seconds: t, offset: offset)
        let next = StrokePhase(seconds: t+13, offset: offset)
        if abs(now.strength - next.strength) > 0.00001 { smooth = false }
        drawing = drawing || (now.progress < 1 && now.strength > 0)
    }
    if !drawing { smooth = false }
}
expect(smooth, "staggered strokes, always drawing at 8 fps")

var cases = 0
var fit = true
for side in [true,false] {
    for depth: CGFloat in [24, 34, 46, 54, 74, 98] {
        for count in [1,2,3,4,6,12,20] {
            for widths: [CGFloat] in [[0.72], [1], [2.4,1,3.5,1.6], [1,1.8,0.9,1.4,1.2,1.2]] {
                var tiles = [CGRect]()
                var pos: CGFloat = 20
                for i in 0..<count {
                    let length = max(21, depth*widths[i % widths.count])
                    tiles.append(side ? CGRect(x:1, y:pos, width:depth, height:length)
                                      : CGRect(x:pos, y:1, width:length, height:depth))
                    pos += length + 4
                }
                let r = tiles.reduce(CGRect.null) { $0.union($1) }
                let layout = Arrangement(field:r, side:side, tiles:tiles)
                let safe = r.insetBy(dx:-0.001,dy:-0.001)
                let shapes = layout.circles + [layout.facade].compactMap { $0 }
                let bounds = side
                    ? CGRect(x: 0, y: 0, width: depth+2, height: pos+50)
                    : CGRect(x: 0, y: 0, width: pos+85, height: depth+2)
                let mid = depth/2+1
                let controls = side ? [
                    CGRect(x: mid-8, y: 1, width: 16, height: 16),
                    CGRect(x: mid-14, y: pos+3, width: 28, height: 1),
                    CGRect(x: mid-25, y: pos+10, width: 22, height: 22),
                    CGRect(x: mid+3, y: pos+10, width: 22, height: 22)
                ] : [
                    CGRect(x: pos+5, y: 8, width: 1, height: depth-14),
                    CGRect(x: pos+32, y: mid-32, width: 30, height: 30),
                    CGRect(x: pos+32, y: mid+2, width: 30, height: 30)
                ]
                let occupied = tiles + controls
                let tools = Margins(bounds: bounds, side: side, occupied: occupied)
                let instruments = [tools.protractor, tools.square].compactMap { $0 }
                let clear = instruments.allSatisfy { tool in
                    let box = tool.footprint
                    return bounds.contains(box) && min(box.width, box.height) >= 8 &&
                        !occupied.contains { $0.insetBy(dx: -1.9, dy: -1.9).intersects(box) }
                }
                let separate = instruments.count < 2 ||
                    !instruments[0].footprint.intersects(instruments[1].footprint)
                let upright = !side || instruments.allSatisfy { abs($0.angle) < 0.1 }
                if !clear || !separate || !upright || !shapes.allSatisfy({ safe.contains($0) })
                    || (depth >= 54 && instruments.count < 2) {
                    if fit { print("Failed",bounds,controls,instruments) }
                    fit = false
                }
                cases += 1
            }
        }
    }
}
print(cases, "arrangements")
expect(fit, "tools clear of tiles, one another, controls and divider on short and long Docks")

let strip = CGRect(x: 0, y: 0, width: 300, height: 55)
let packed = Margins(bounds: strip, side: false, occupied: [strip])
expect(packed.protractor == nil && packed.square == nil, "no space means no tools")
let gap = Margins(bounds: strip, side: false, occupied: [
    CGRect(x: 0, y: 0, width: 100, height: 55),
    CGRect(x: 200, y: 0, width: 100, height: 55)
])
let open = CGRect(x: 100, y: 0, width: 100, height: 55)
expect(gap.protractor.map { open.contains($0.footprint) } == true &&
       gap.square.map { open.contains($0.footprint) } == true, "both tools fit in an empty stretch")
expect(Ink.sketchOpacity * (1-Ink.plateOpacity) <= 0.1, "single pencil strokes stay faint even at peak")
expect(Ink.plateOpacity < 0.65, "grid shows through translucent tile plates")

func rgb(_ c: Color) -> [Double] {
    let v = c.resolve(in: EnvironmentValues())
    return [Double(v.red), Double(v.green), Double(v.blue)]
}
func mix(_ bg: [Double], _ fg: Color, _ opacity: Double) -> [Double] {
    zip(bg,rgb(fg)).map { $0*(1-opacity) + $1*opacity }
}
func lum(_ c: [Double]) -> Double {
    let linear = c.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return linear[0]*0.2126 + linear[1]*0.7152 + linear[2]*0.0722
}
// Worst case of a completely solid graphite stroke beneath a tile.
let plate = mix(rgb(Ink.carbon), Ink.milk, Ink.plateOpacity)
for background in [plate, mix(mix(plate, Ink.amber, 0.28), Ink.amber, 0.22)] {
    for foreground in [Ink.carbon, Ink.pencil] {
        let contrast = (lum(background)+0.05)/(lum(rgb(foreground))+0.05)
        print("Contrast",contrast)
        expect(contrast >= 4.5, "graphite over the darkest drawing")
    }
}
