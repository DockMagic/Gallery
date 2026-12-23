import Foundation

let preview = Cartouche.phase(0, preview: true)
expect(preview == 0.5 && preview == Cartouche.phase(42, preview: true), "Preview holds the mid-turn pose")
let mid = Cartouche.phase(1.8, preview: false)
expect(mid == preview, "Live motion reaches the preview pose")

var count = 0
var shortestSlide = Double.infinity
var leastEndClearance = Double.infinity
for side in [false, true] {
    for size in [45.0, 46.816, 55, 64, 80] {
        for ratio in [1.0, 1.5, 2, 3, 4, 5] {
            for index in 0..<6 {
                let along = size * ratio
                let across = side ? size + 16 : size
                let f = CGRect(x: 0, y: 0, width: side ? across : along, height: side ? along : across)
                let p = Cartouche(f, side: side, index: index)
                expect(p.band >= 4 && p.band < 9, "Braid depth at Dock size")
                expect(p.roseCenter.x >= p.radius && p.roseCenter.x + p.radius < along / 2, "Separated round rosettes")
                let outerY = (across - p.height) / 2 + p.roseCenter.y - p.radius
                expect(outerY >= -1.7, "Rosette clears toothed edge")
                let innerY = outerY + 2 * p.radius
                if !side && ratio >= 1.5 {
                    // Wide sample text is inset 5.5 points, beginning about one quarter down.
                    let clearance = 5.5 - p.faceInset - 0.6
                    leastEndClearance = min(leastEndClearance, clearance)
                    expect(clearance > 3.5 && innerY + 0.45 < size * 0.26, "Wide text clears hover envelope")
                }
                expect(p.height - 2 * (p.band + 0.6) > size * 0.68, "Clear face with hover stroke")
                let radians = p.angle(mid) - p.angle(0)
                expect(radians > 0.8 && radians < 0.83, "Visible rosette rotation")
                let travel = mid * 2 * Double.pi
                let forward = p.strand(0, travel: 0) - p.strand(0, travel: travel)
                let backward = p.strand(2, travel: 0) - p.strand(2, travel: travel)
                let slide = forward * p.run / (2 * Double.pi * p.cycles)
                shortestSlide = min(slide, shortestSlide)
                expect(slide >= 5 && backward < -1.9, "Opposing braid travel")
                count += 1
            }
        }
    }
}
print(count, "plate geometries. Minimum slide", shortestSlide, "minimum end gap", leastEndClearance)
for length in [85.0, 550, 2000] {
    for breadth in [56.0, 77, 100] {
        let paper = Paper(length: length, breadth: breadth)
        let rect = paper.waves(moving: true).boundingRect
        expect(rect.minX <= -16 && rect.maxX >= length + 16 && rect.minY < 0 && rect.maxY > breadth, "No uncovered edge during drift")
    }
}
for step in 0...300 {
    let t = Double(step) / 6
    let offset = Paper.drift(t)
    expect(abs(offset) <= 16 && abs(Paper.drift(t + 1.0/6) - offset) < 0.34, "Slow and bounded wave drift")
}
expect(Paper.drift(12.5) - Paper.drift(37.5) > 31.9, "Full sweep")
