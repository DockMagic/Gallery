import SwiftUI
func area(_ path: Path) -> Double {
    var pts: [CGPoint] = []
    path.forEach { el in
        switch el { case .move(let p), .line(let p): pts.append(p)
        default: break }
    }
    var total = 0.0
    for i in pts.indices {
        let a = pts[i], b = pts[(i + 1) % pts.count]
        total += a.x * b.y - b.x * a.y
    }
    return total / 2
}
var sizes = [(Int, Int, Bool)]()
for span in [28, 40, 45, 55, 65, 80, 96] {
    for factor in 1...5 {
        sizes.append((span * factor, span, false))
        sizes.append((span, span * factor, true))
    }
}
sizes += [(24, 28, false), (34, 40, false), (36, 26, true), (56, 40, true), (71, 53, true), (71, 98, true), (71, 107, true), (63, 65, false), (353, 65, false), (273, 65, false), (196, 65, false)]
var pieces = 0, worst = 1.0
for (i, (w, h, side)) in sizes.enumerated() {
    let tile = CGRect(x: 2.3, y: 0, width: CGFloat(w), height: CGFloat(h))
    let f = ShellFrame(tile: tile, side: side, endRoom: 2.3)
    let cuts = f.pieces(seed: i % 6)
    pieces += cuts.count
    // Measure both outlines at the same coordinate precision as the cuts.
    var outer = Path()
    outer.addLines(f.corners(f.rim, f.cut))
    var inner = Path()
    inner.addLines(f.corners(f.face, f.innerCut))
    let ringArea = area(outer) - area(inner)
    let areas = cuts.map { area($0.path) }
    expect(areas.allSatisfy{$0 > 0}, "positive area")
    expect(abs(areas.reduce(0, +) - ringArea) < 0.00001, "full ring coverage")
    expect(f.face.width > 0.52 * tile.width && f.face.height > 0.52 * tile.height, "face retained")
    if !side && Double(w) > 1.38 * Double(h) {
        expect(abs(tile.minX + 2 - f.face.minX) < 0.001, "leading margin")
        expect(abs(f.face.maxX + 2 - tile.maxX) < 0.001, "trailing margin")
    }
    expect(cuts.allSatisfy{ !$0.path.contains(CGPoint(x: f.face.midX, y: f.face.midY)) }, "black center")
    expect(cuts.map{$0.position} == cuts.map{$0.position}.sorted(), "clockwise")
    for piece in cuts {
        let peaks = (0..<64).map{ piece.wave(Sliver.phase(at: Double($0) / 10)) }
        worst = min(worst, peaks.max() ?? 0)
    }
}
expect(worst > 0.995, "crest reaches every piece")
expectEqual(Sliver.phase(at: 3.2), 0.5)
expectEqual(Sliver.phase(at: 6.4), 0)
for idx in 0..<100 {
    let t = Double(idx) / 100.0
    let a = Lustre.tint(t), b = Lustre.tint(t + 1)
    expect(abs(a.r - b.r) + abs(a.g - b.g) + abs(a.b - b.b)<1e-6, "seamless palette")
}
print(sizes.count, "frames", pieces, "slivers, minimum peak", worst)

// Verify actual bar geometry independently of the generation order.
func barLengths(_ cuts: [Sliver]) -> [Int] {
    var lengths = [Int]()
    var run = 0
    for cut in cuts {
        let bounds = cut.path.boundingRect
        if abs(area(cut.path) - bounds.width * bounds.height) < 0.0001 {
            run += 1
        } else if run > 0 {
            lengths.append(run)
            run = 0
        }
    }
    return lengths
}

for (w, h, side) in [(45,45,false), (225,45,false), (273,65,false), (71,53,true), (71,107,true)] {
    let frame = ShellFrame(tile: CGRect(x: 0, y: 0, width: w, height: h), side: side, endRoom: 2.3)
    let cuts = frame.pieces(seed: 1)
    let runs = barLengths(cuts)
    expect(!runs.isEmpty && runs.allSatisfy { (3...4).contains($0) }, "three or four rectangular bars")
    expect(cuts.allSatisfy { piece in
        piece.wave(piece.position) == 1 && piece.wave(piece.position + 0.12) > 0 &&
        piece.wave(piece.position - 0.12) > 0 && piece.wave(piece.position + 0.126) == 0 &&
        piece.wave(piece.position - 0.126) == 0
    }, "quarter-turn crest across the closing joint")
}

func sameColour(_ a: ShellLight, _ b: ShellLight) -> Bool {
    let diff = a.hue - b.hue
    return abs(diff - diff.rounded()) < 1e-7 &&
        abs(a.activity - b.activity) < 1e-7 && abs(a.crest - b.crest) < 1e-7
}

for side in [false, true] {
    let tiles: [CGRect] = (0..<6).map { i in
        let p = CGFloat(i * 56)
        return CGRect(x: side ? 0 : p, y: side ? p : 0, width: 45, height: 45)
    }
    var near = 1.0, far = 0.0
    for index in tiles.indices {
        let frame = ShellFrame(tile: CGRect(origin: .zero, size: tiles[index].size), side: side, endRoom: 0)
        let cuts = frame.pieces(seed: index)
        let first = Ripple().redirected(to: 0, now: 1, index: index, pieces: cuts, tiles: tiles, room: 0)
        let next = first.redirected(to: 3, now: 1.3, index: index, pieces: cuts, tiles: tiles, room: 0)
        let low = first.delays.min() ?? 1
        let high = first.delays.max() ?? 0
        if index > 0 { expect(low > far, "farther tiles turn later") }
        near = min(near, low)
        far = max(far, high)
        expect(high > low, "individual slivers stagger")
        for (i, piece) in cuts.enumerated() {
            let before = first.light(piece, at: i, index: index, elapsed: 0.3)
            let held = next.light(piece, at: i, index: index, elapsed: next.delays[i])
            expect(sameColour(before, held), "second move preserves current colour until the wave arrives")
            let settled = next.light(piece, at: i, index: index, elapsed: 0.6)
            let later = next.light(piece, at: i, index: index, elapsed: 1.4)
            expectEqual(settled.activity, index == 3 ? 1.0 : 0.0)
            expect(sameColour(settled, later) == (index != 3), "only the hovered plate keeps moving")
        }
    }
    expect(near < 0.04 && far > 0.33 && far + Ripple.fade <= 0.6, "ripple timing")
}
