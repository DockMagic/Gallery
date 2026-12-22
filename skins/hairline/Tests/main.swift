typealias H = HairlineGeometry
for length: CGFloat in [250, 880, 1800, 4200] {
    for cycle in [0.0, 30.0, 60.0] {
        expectEqual(H.progress(cycle, perimeter: length), 0)
        var previous = -1.0
        var idle = false
        for frame in 0..<720 {
            if let t = H.progress(cycle + Double(frame)/24, perimeter: length) {
                expect(!idle && t > previous && t < 1, "single forward pass")
                previous = t
            } else { idle = true }
        }
        expect(previous > 0.99 && idle, "complete lap and rest")
    }
}
for width in [32.0, 60, 240, 480] {
    for height in [32.0, 60, 170] {
        for side in [true, false] {
            let path = H.underline(CGSize(width: width, height: height), side: side)
            let bounds = path.boundingRect
            expect(abs(bounds.midX - width/2) < 0.01 && bounds.width >= width * 0.8, "wide and centered")
            expect(bounds.maxY == height + 1, "below tile")
            expect(bounds.height == 0, "straight on every edge")
            let middle = path.trimmedPath(from: 0.49, to: 0.51).boundingRect
            expect(abs(middle.midX - width/2) < 1, "grows from center")
        }
    }
}
let background = 1-H.scrim
let contrast = (pow((0.95+0.05*background+0.055)/1.055,2.4)+0.05)/(pow((background+0.055)/1.055,2.4)+0.05)
print("Secondary text over the central scrim on white wallpaper", contrast)
expect(contrast >= 4.5, "text contrast")
