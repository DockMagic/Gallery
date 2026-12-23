import SwiftUI

for side in [false, true] {
    for short in [36.0, 45.0, 60.0, 90.0] {
        let unit = Sky.unit(short + (side ? 6 : 9))
        for multiple in 1...5 {
            let length = CGFloat(multiple)*short
            let r = CGRect(x: 0, y: 0, width: side ? short : length, height: side ? length : short)
            for shift in [-2.3, 0, 2.3] {
                let shape = Sky.cloud(r, unit, side, shift)
                expect(r.insetBy(dx: -3, dy: -3).contains(shape.boundingRect), "bounded scallops")
                expect(shape.contains(CGPoint(x: r.midX, y: r.midY)), "solid centre")
            }
            let pitch = length / CGFloat(Sky.count(length, unit))
            expect(abs(pitch/unit - 13) < 3, "consistent ripple spacing")
        }
    }
}
