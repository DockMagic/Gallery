import SwiftUI

for side in [32.0, 40, 52, 72] {
    for factor in 1...5 {
        let long = side * Double(factor)
        for size in [CGSize(width:side,height:long), CGSize(width:long,height:side)] {
            let radius = Coat.radius(CGRect(origin:.zero,size:size))
            expect(radius > 0 && radius < side/2, "Corners fit")
            expect(abs(radius - side*0.39) < 0.001, "No stretching")
        }
    }
}
for tick in -5...150 {
    let m = Response(Double(tick)/100)
    expect((0...1).contains(m.swell), "Bounded growth")
    expect(abs(m.swing) <= 1, "Bounded angle")
    if tick <= 0 || tick >= 140 {
        expect(abs(m.swing)+m.swell < 0.00001, "Settled")
    } else if tick < 70 {
        expect(m.swing > 0, "Outward arc")
    } else if tick > 70 {
        expect(m.swing < 0, "Return arc")
    }
}
expect(Response(0.7).swell > 0.999, "Peak at midpoint")
for shape in Coat.shapes {
    expect(shape.contains(.zero), "Closed spot surrounds centre")
}
