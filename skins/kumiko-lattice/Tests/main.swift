import SwiftUI

func distance(_ a: CGPoint, _ b: CGPoint) -> CGFloat {
    hypot(a.x - b.x, a.y - b.y)
}

for pitch: CGFloat in [14, 21, 24, 39] {
    for direction: CGFloat in [-1, 1] {
        let origin = CGPoint(x: -7, y: 4)
        let (b, tip, hub) = AsaGrid.triangle(origin, pitch, direction)
        for length in [distance(origin, b), distance(origin, tip), distance(b, tip)] {
            expect(abs(length - pitch) < 0.0001, "Equilateral main grid")
        }
        for point in [origin, tip, b] {
            expect(abs(distance(point, hub) - pitch / sqrt(3)) < 0.0001, "Equal infill pieces")
        }
    }
}

for length: CGFloat in [32, 45, 54, 65, 80, 110] {
    let u = max(0.78, (length + 12) / 77)
    for count in 1...5 {
        let size = CGSize(width: length * CGFloat(count), height: length)
        let window = Joinery(size: size, side: false, unit: u)
        let paper = window.face.offsetBy(dx: -4, dy: -4)
        expect(paper.height > length * 0.63, "Clear bottom paper height")
        expect(abs(paper.midX - size.width/2) < 0.001, "Centered paper")
        if count > 1 {
            expect(6.5 - paper.minX >= 3.2, "Wide tile end clearance")
            expect(paper.width >= size.width - 7, "Wide frame follows both ends")
        }
        let side = Joinery(size: CGSize(width: length + 6, height: size.width), side: true, unit: u)
        expect(side.face.width >= (length + 6) * 0.55, "Side opening scales")
        expect(side.face.height >= size.width * 0.65, "Side height follows tile")
        for item in [side, window] {
            let r = item.reach
            let pivot = CGPoint(x: r, y: 0)
            for step in 0...20 {
                let tip = Window.tip(reach: r, lift: CGFloat(step)/20)
                expect(abs(distance(pivot, tip) - r * sqrt(0.5)) < 0.001, "Rigid moving brace")
                expect(tip.x + tip.y <= r + 0.001 && tip.y >= -item.width-0.001, "Brace stays within corner")
            }
        }
    }
}
for i in 0..<4 {
    var last: CGFloat = 0
    for n in 0...100 {
        let level = Joinery.lift(CGFloat(n)/100, corner: i)
        expect(level >= last && level <= 1, "No backwards movement or overshoot")
        last = level
    }
    expect(abs(last - 1) < 0.0001, "Each corner opens fully")
    expect(Joinery.lift(0, corner: i) == 0, "Each corner closes")
}
let preview = (0..<4).map { Joinery.lift(0.61, corner: $0) }
print("Preview corner positions", preview)
expect(preview[0] == 1 && preview[1] == 1 && preview[2] > 0.3 && preview[2] < 0.7 && preview[3] == 0, "Stagger visible in preview")
