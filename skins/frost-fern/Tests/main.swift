import SwiftUI

let restart = 96.0
let start = FreezeCycle(restart)
expect(start.progress == 0 && start.opacity == 1, "No seasonal growth at restart")
for s in 0...204 {
    let a = FreezeCycle(restart + Double(s))
    let b = FreezeCycle(restart + Double(s) + 204)
    expect(a.progress == b.progress && a.opacity == b.opacity, "Seam repeats exactly")
    if s < 180 {
        expect(a.progress == Double(s)/180 && a.opacity == 1, "Three minutes of growth")
    } else if s < 204 {
        let next = FreezeCycle(restart + Double(s) + 0.999)
        expect(a.progress == 1 && a.opacity > next.opacity, "Fade after full growth")
    }
}
expect(FreezeCycle(288).opacity == 0.5, "Half fade at twelve seconds")

func verify(size: CGSize, side: Bool, tiles: [CGRect], controls: [CGRect]) {
    let pattern = FrostPattern(size: size, side: side, tiles: tiles, controls: controls)
    let pane = CGRect(origin: .zero, size: size)
    for (edge, bank) in pattern.banks.enumerated() {
        expect(!bank.isEmpty, "Active ferns on both edges of \(size)")
        for f in bank {
            expect(f.growth(at: start) == 0 && f.growth(at: FreezeCycle(276)) == 1, "Frond grows to completion")
            let root = f.needles[0].base
            let depth = side ? size.width : size.height
            let pos = side ? root.x : root.y
            expect((edge == 0 ? pos : depth-pos) < 2.5, "Root at glass edge in \(size)")
            let half = f.growth(at: FreezeCycle(restart + 180*(f.delay + 0.5*f.duration)))
            expect(abs(half-0.5) < 0.00001, "Frond partially open")
        }
    }
    let ferns = pattern.banks.flatMap { $0 } + pattern.corners + pattern.leadingFans
    for f in ferns {
        let box = f.full.boundingRect
        expect(pane.contains(box), "Whole frond inside \(size)")
        expect(max(box.width, box.height) >= 9, "Visible span")
        expect(!controls.contains { $0.intersects(box) }, "Control clearance at \(box) in \(size)")
        expect(f.needles.allSatisfy { $0.birth >= 0 && $0.duration > 0 && $0.birth + $0.duration <= 1.0001 }, "Every branch completes")
    }
    for tile in tiles { checkThaw(tile.size, side) }
}

func checkThaw(_ tile: CGSize, _ side: Bool) {
    let size = Thaw.extent(tile, side: side)
    let corner = hypot(tile.width/size.width, tile.height/size.height)
    expect(corner < 0.80, "Both text ends and all corners in melt for \(tile)")
    let end = side ? tile.height/size.height : tile.width/size.width
    expect((1-end)/2 >= 0.20, "No more than slight taper at tile edges")
}
checkThaw(CGSize(width: 245, height: 55), false)
checkThaw(CGSize(width: 71, height: 164), true)

for side in [false, true] {
    let size = side ? CGSize(width: 77, height: 550) : CGSize(width: 1190, height: 67)
    let pattern = FrostPattern(size: size, side: side, tiles: [], controls: [])
    let fronds = pattern.banks.flatMap { $0 }
    var previous: CGFloat = 0
    for elapsed in [0.0, 25, 75, 120, 160, 180] {
        var total: CGFloat = 0
        for f in fronds {
            var path = Path()
            f.append(to: &path, cycle: FreezeCycle(restart + elapsed))
            if elapsed == 0 { expect(path.isEmpty, "No instant sprigs") }
            if !path.isEmpty {
                let box = path.boundingRect
                total += hypot(box.width, box.height)
                if elapsed == 180 {
                    expect(abs(box.width-f.full.boundingRect.width) < 0.001, "Tip reaches final position")
                }
            }
        }
        if elapsed > 0 { expect(total > previous, "Drawn fronds lengthen") }
        print(side ? "Side" : "Bottom", elapsed, "seconds, mean drawn span", total/CGFloat(fronds.count))
        previous = total
    }
}

for depth: CGFloat in [34, 45, 67, 77, 108] {
    for n in [1, 3, 16] {
        let length = depth * (CGFloat(n)*1.14 + 1.42)
        let tiles = (0..<n).map { i in
            CGRect(x: (0.18 + 1.14*CGFloat(i))*depth, y: 0.09*depth, width: 0.79*depth, height: 0.82*depth)
        }
        let buttons = [CGRect(x: length-depth, y: 0.2*depth, width: 1, height: 0.6*depth),
                       CGRect(x: length-0.7*depth, y: 0.07*depth, width: 0.4*depth, height: 0.4*depth),
                       CGRect(x: length-0.7*depth, y: 0.53*depth, width: 0.4*depth, height: 0.4*depth)]
        verify(size: CGSize(width: length,height: depth), side: false, tiles: tiles, controls: buttons)
        let vertical = (0..<n).map { i in
            CGRect(x: depth*0.04, y: (0.35 + 1.14*CGFloat(i))*depth, width: depth*0.92, height: depth*1.08)
        }
        let sideControls = [CGRect(x: 0.4*depth, y: 3, width: 0.2*depth, height: 0.2*depth),
                            CGRect(x: depth*0.2, y: length-depth, width: depth*0.6, height: 1),
                            CGRect(x: 0.18*depth, y: length-depth*0.86, width: 0.28*depth, height: 0.28*depth),
                            CGRect(x: 0.54*depth, y: length-depth*0.86, width: 0.28*depth, height: 0.28*depth)]
        verify(size: CGSize(width: depth,height: length), side: true, tiles: vertical, controls: sideControls)
    }
}
print("Checked growth, fade and 30 layouts")

func whiteContrast(_ color: Color) -> Float {
    let c = color.resolve(in: EnvironmentValues())
    let luma = 0.2126*c.linearRed + 0.7152*c.linearGreen + 0.0722*c.linearBlue
    return 1.05 / (0.05 + luma)
}
for gradient in [FrostFernSkinBackground.glass, Thaw.warmth] {
    let minimum = gradient.map(whiteContrast).min() ?? 0
    expect(minimum >= 4.5, "White text on glass and thaw fills")
    print("Minimum white contrast across gradient stops", minimum)
}
