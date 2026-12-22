import Foundation

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(secondsFromGMT: 19800)!
expectEqual(Daylight.hour(Date(timeIntervalSince1970: 0), calendar: calendar), 5.5)
expectEqual(Daylight.hour(Date(timeIntervalSince1970: 66600), calendar: calendar), 0.0)
expectEqual(Daylight(hour: 12).transit(moon: false).progress, 0.5)
expectEqual(Daylight(hour: 0).transit(moon: true).progress, 0.5)
expectEqual(Daylight(hour: 6).transit(moon: false).opacity, 1)
expectEqual(Daylight(hour: 18).transit(moon: false).opacity, 1)
expectEqual(Daylight(hour: 0).stars, 1)
expectEqual(Daylight(hour: 12).stars, 0)
let dawn = Daylight(hour: 6).colors[0]
let blue = Daylight(hour: 12).colors[0]
let sunset = Daylight(hour: 18).colors
expect(dawn.r > dawn.b && dawn.b > dawn.g, "Peach pink dawn")
expect(blue.b > blue.g && blue.g > blue.r, "Blue noon")
expect(sunset[0].b > sunset[0].r && sunset[2].r > sunset[2].b, "Purple and orange sunset")
for i in 3...5 {
    expect(Daylight(hour: 0).colors[i].g != Daylight(hour: 12).colors[i].g, "Hill shading changes")
}

func luminance(_ c: SkyTint) -> Double {
    func linear(_ x: Double) -> Double {
        x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
}

var lowest = 21.0
var last = Daylight(hour: 23 + 59.0 / 60)
for minute in 0..<1440 {
    let sky = Daylight(hour: Double(minute)/60)
    let sun = sky.transit(moon: false), moon = sky.transit(moon: true)
    expect(abs(sun.opacity + moon.opacity - 1) < 0.00001, "Continuous twilight")
    for lunar in [true, false] {
        let now = sky.transit(moon: lunar), previous = last.transit(moon: lunar)
        if now.opacity > 0 && previous.opacity > 0 {
            expect(now.progress > previous.progress && now.progress - previous.progress < 0.002, "Smooth transit")
        }
    }
    for (tint, prior) in zip(sky.colors, last.colors) {
        expect(max(abs(tint.r-prior.r), abs(tint.g-prior.g), abs(tint.b-prior.b)) < 0.04, "Smooth colour")
        let plate = tint.mixed(with: SkyTint(0x060e2b), by: sky.shade)
        lowest = min(lowest, (luminance(SkyTint(0xf0f6ff)) + 0.05) / (luminance(plate) + 0.05))
    }
    last = sky
}
print("Minimum secondary text contrast over base plates", lowest)
expect(lowest > 4.5, "Plate contrast")

for b in [26.0, 48, 56, 90, 118] {
    for length in [b*0.55, b, b*2, b*7, b*28] {
        for edge in 0...2 {
            let side = edge != 0
            let size = side ? CGSize(width: b, height: length+62) : CGSize(width: length+62, height: b)
            let tile = side ? CGRect(x: 2, y: 16, width: b-4, height: length)
                            : CGRect(x: 16, y: 2, width: length, height: b-4)
            let field = SkyField(size: size, side: side, right: edge == 2, tiles: [tile])
            let extent = field.extent
            var valid = true
            var previous = field.position(0)
            for minute in 1...1440 {
                let point = field.position(Double(minute)/1440)
                let along = side ? point.y : point.x
                let cross = side ? point.x : point.y
                valid = valid && along - extent >= field.start && along + extent <= field.end
                valid = valid && cross >= extent && cross <= b - extent
                valid = valid && (side ? point.y < previous.y : point.x > previous.x)
                previous = point
            }
            expect(valid, "Fits and travels across tile span at edge \(edge), breadth \(b), length \(length)")
            let start = field.position(0), mid = field.position(0.5)
            expect(side ? abs(start.x - mid.x) > b*0.4 : start.y - mid.y > b*0.2, "Arced path")
        }
    }
}
print("Checked 1440 local minutes and 75 edge and size combinations")

// Recreate narrow gaps, a single launcher, and longer rows with mixed tile widths.
for edge in 0...2 {
    let side = edge != 0
    for count in [1, 2, 6, 14] {
        let b = side ? 56.0 : 48.0
        var tiles: [CGRect] = []
        var offset = side ? 18.0 : 8.0
        let gap = side ? 3.0 : 6.0
        for i in 0..<count {
            let span = (side ? 40.0 : 44.0) + Double(i % 3) * (side ? 12.0 : 55.0)
            tiles.append(side ? CGRect(x: 3, y: offset, width: b-6, height: span) :
                CGRect(x: offset, y: 4, width: span, height: b-8))
            offset += span + gap
        }
        let controls = side ? [
            CGRect(x: 22, y: 3, width: 12, height: 12),
            CGRect(x: 11, y: offset+2, width: 34, height: 1),
            CGRect(x: 10, y: offset+10, width: 16, height: 16),
            CGRect(x: 30, y: offset+10, width: 16, height: 16)
        ] : [
            CGRect(x: offset+2, y: 9, width: 1, height: 30),
            CGRect(x: offset+20, y: 4, width: 19, height: 19),
            CGRect(x: offset+20, y: 25, width: 19, height: 19)
        ]
        let size = side ? CGSize(width: b, height: offset+33) : CGSize(width: offset+54, height: b)
        let field = SkyField(size: size, side: side, right: edge == 2, tiles: tiles)
        let night = NightSky(field, tiles: tiles, controls: controls)
        var clearStars = true, clearControls = true, protectedIcons = true, visible = 0
        for minute in 0...690 {
            guard let moon = night.moon(Double(minute) / 690) else {
                clearControls = false
                continue
            }
            let stars = night.stars(near: moon)
            clearStars = clearStars && stars.allSatisfy { star in
                !(tiles + controls).contains { $0.intersects(star.frame) }
            }
            clearControls = clearControls && CGRect(origin: .zero, size: size).contains(moon.frame)
                && !controls.contains { $0.intersects(moon.frame) }
            if night.visibility(of: moon) > 0 {
                let padding = count == 1 ? 0.0 : 7.1
                protectedIcons = protectedIcons && !tiles.contains {
                    $0.insetBy(dx: padding, dy: padding).intersects(moon.frame)
                }
            }
            if night.visibility(of: moon) > 0.75 { visible += 1 }
        }
        expect(clearStars, "Stars outside tiles and controls")
        expect(clearControls, "Crescent clear of divider and buttons")
        expect(protectedIcons, "Crescent obscured under icons")
        expect(visible > 620, "Moon visible in the gaps for most of its transit")
        expect(!night.stars(near: night.moon(0.5)).isEmpty, "Stars visible on every edge")
    }
}
