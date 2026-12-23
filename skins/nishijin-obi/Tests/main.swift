import Foundation

let left = Loom(size: CGSize(width: 77, height: 576), turn: 1)
let right = Loom(size: CGSize(width: 77, height: 576), turn: -1)
let sample = CGRect(x: 3, y: 24, width: 71, height: 98)
expectEqual(left.aligned(sample), CGRect(x:24,y:3,width:98,height:71), "Left knot faces right")
expectEqual(right.aligned(sample), CGRect(x:454,y:3,width:98,height:71), "Right knot faces left")
let bottom = Loom(size: CGSize(width: 1388, height: 77), turn: 0)
expectEqual(bottom.aligned(sample), sample, "Bottom is unchanged")
expect(left.weave.pitch > bottom.weave.pitch, "Scale the weave up on the side")

var cases = 0
for turn in [-1, 0, 1] {
    for depth: CGFloat in [42, 57, 69, 77, 96, 120] {
        for length: CGFloat in [360, 1388, 3200] {
            let size = turn == 0 ? CGSize(width: length, height: depth) : CGSize(width: depth, height: length)
            let loom = Loom(size: size, turn: turn)
            let pattern = loom.weave
            let last = pattern.first + CGFloat(pattern.steps) * pattern.radius * 1.5
            expect(abs(depth-last-pattern.first) < 0.001, "Opposite hems have equal spacing")
            expect(loom.shinePosition(0) < -depth, "Glint starts off the cloth")
            let period = min(34, (length + 4 * depth) / 24)
            expect(abs(loom.shinePosition(period/2)-length/2) < 0.01, "Glint covers the full length")
            expect(loom.shinePosition(period-0.01) > length+depth, "Glint exits before wrapping")
            for multiple in 1...5 {
                let w = (depth - (turn == 0 ? 12 : 22)) * CGFloat(multiple)
                let tile = CGRect(x: 8, y: 6, width: w, height: depth - 12)
                let cut = PanelCut(loom: loom, tile: tile)
                expect(cut.braid + cut.outer < w * 0.17, "Cord stays on the ends")
                expect(2*19.2*cut.knotScale < w, "Knot fits within both ends")
                expect(7.85*0.91*cut.knotScale < cut.top*0.57, "Top edge clears knot")
                expect(cut.top*0.57+7.85*cut.knotScale < cut.top+3.5*cut.u, "Knot clears silk")
                expect(cut.top+5.6*cut.u < depth/4, "Plain centre occupies over half the depth")
                expect(cut.knot(0) == 0 && cut.knot(1) == 1, "Complete knot at rest on hover")
                expect(cut.travel(0) == 0 && cut.travel(0.61) == 1, "Cord reaches centre first")
                for i in 0...20 {
                    let t = CGFloat(i) / 20
                    expect(cut.travel(t) >= cut.knot(t), "The knot follows the cord")
                }
                cases += 1
            }
        }
    }
}
print("Verified \(cases) panel configurations")
