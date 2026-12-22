import SwiftUI

for length: CGFloat in [96, 210, 870, 1800] {
    for width: CGFloat in [36, 56, 96] {
        for edge in 0...2 {
            let size = edge == 0 ? CGSize(width:length,height:width) : CGSize(width:width,height:length)
            let r = Ribbon(size, vertical:edge != 0, reverse:edge == 1)
            expect(r.body.boundingRect.width <= size.width && r.body.boundingRect.height <= size.height, "fits")
            expect(!r.body.contains(.zero), "desktop visible")
            expect(r.body.contains(r.point(length/2,width/2)), "center covered")
            let light = r.point(length/2,r.inset)
            expect(edge == 0 ? light.y < 4 : (edge == 1 ? light.x > width-4 : light.x < 4), "inner edge")
            var previous: CGFloat = 0
            for frame in 0...69 {
                let t = Double(frame)/10
                let (u,a) = r.sweep(t)
                expect(u >= previous && u <= length, "forward sweep")
                expect(a >= 0 && a <= 0.54, "bounded light")
                expect(abs(a-r.sweep(t+7).1) < 0.00001, "seven second repeat")
                if frame >= 50 { expect(a < 0.001, "rest") }
                previous = u
            }
            expect(abs(r.sweep(2.5).0-length/2) < 0.001 && r.sweep(2.5).1 > 0.53, "brightest at center")
        }
    }
}

let tint = Ribbon(CGSize(width: 400,height: 60), vertical:false, reverse:false).silver.resolve(in: EnvironmentValues())
expect(tint.blue >= tint.green && tint.green > tint.red && tint.red > 0.8, "cool silver")
