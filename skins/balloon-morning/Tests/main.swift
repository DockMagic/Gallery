import SwiftUI
import DockMagicKit

var calendar = Calendar(identifier: .gregorian)
calendar.timeZone = TimeZone(secondsFromGMT: 7*3600)!
func tint(_ hour: Int, _ minute: Int = 0) -> Double {
    let date = calendar.date(from: DateComponents(year: 2026, month: 8, day: 12, hour: hour, minute: minute))!
    return Dawn.rose(at: date, calendar: calendar)
}
expectEqual(tint(0), 0)
expectEqual(tint(8), 0)
expectEqual(tint(16), 0)
expectEqual(tint(17, 30), 0.5)
expectEqual(tint(19), 1)
expectEqual(tint(21), 1)
expectEqual(tint(22, 30), 0.5)
expect(tint(23, 59) < 0.001, "No colour jump at midnight")

// Exercise realistic combinations of square tiles, wide tiles, controls and dividers.
func sampleSky(side: Bool, thickness s: CGFloat, lengths: [CGFloat]) -> Landscape {
    var cursor: CGFloat = side ? 17 : 6
    var tiles: [CGRect] = []
    for multiple in lengths {
        let length = s * multiple
        let tile = side ? CGRect(x: 2, y: cursor, width: s-4, height: length)
                        : CGRect(x: cursor, y: 4, width: length, height: s-8)
        tiles.append(tile)
        cursor += length + 4
    }
    let size = side ? CGSize(width: s, height: cursor+36) : CGSize(width: cursor+48, height: s)
    let end = side ? CGRect(x: 0, y: cursor, width: s, height: 36)
                   : CGRect(x: cursor, y: 0, width: 48, height: s)
    let controls = side ? [end, CGRect(x: s/2-6, y: 3, width: 12, height: 12)] : [end]
    let sky = Landscape(size: size, vertical: side, tiles: tiles, obstacles: controls)
    let tag = "side=\(side) size=\(s) count=\(tiles.count)"
    let disk = CGRect(x: sky.sun.x - sky.radius, y: sky.sun.y - sky.radius, width: sky.radius*2, height: sky.radius*2)
    expect(tiles.contains { $0.contains(disk) }, "Sun within sky " + tag)
    // In a 24pt column the 12pt pin leaves just 6pt on either side.
    // A square first row has no flight path until the next row.
    let blockedTop = side && s == 24 && lengths[0] <= 1
    let available = tiles.count - (blockedTop ? 1 : 0)
    expect(sky.balloons.count >= min(2, available), "Balloon count " + tag)
    if available == 0 {
        expect(sky.balloons.isEmpty && sky.nearest(to: tiles[0]) == nil, "Skip an obstructed gap")
        return sky
    }
    var contained = true
    var nearest = true
    for tile in tiles {
        guard let i = sky.nearest(to: tile) else { nearest = false; continue }
        let p = sky.balloons[i].center
        for b in sky.balloons {
            if hypot(b.center.x - tile.midX, b.center.y - tile.midY) < hypot(p.x - tile.midX, p.y - tile.midY) { nearest = false }
        }
    }
    for b in sky.balloons {
        for time in stride(from: 0.0, through: 42, by: 0.25) {
            for effect in [Response(), Response(rise: 1, fire: 1), Response(aside: -1), Response(aside: 1), Response(rise: 1, aside: -1, fire: 1), Response(rise: 1, aside: 1, fire: 1)] {
                let p = b.position(time: time, response: effect)
                // Include the burner halo even with a maximum sideways displacement.
                let body = CGRect(x: p.x - b.height * 0.36, y: p.y - b.height * 0.51,
                                  width: b.height * 0.72, height: b.height * 1.03)
                if !CGRect(origin: .zero, size: size).contains(body) || controls.contains(where: { $0.intersects(body) }) { contained = false }
                if side {
                    let band = min(16, 0.3 * s)
                    if tiles.contains(where: { $0.midY + band > body.minY && $0.midY - band < body.maxY }) { contained = false }
                } else if !tiles.contains(where: { $0.contains(body) }) { contained = false }
            }
        }
    }
    expect(nearest, "Nearest balloon " + tag)
    expect(contained, "No clipped balloons or contact with controls " + tag)
    return sky
}
for edge in [true, false] {
    for s: CGFloat in [24, 32, 48, 56, 76, 100] {
        for group: [CGFloat] in [[0.9], [2.6], [1,1], [1, 2.4, 0.9], [2.6,3.6,0.85,3.6,4.6,1], Array(repeating: 1, count: 18)] {
            _ = sampleSky(side: edge, thickness: s, lengths: group)
        }
    }
}
// Check the measured preview content independently of the layout formulas.
// Sweep the whole path, including the glow and sideways motion, for every focus.
func checkPreview(side: Bool, size: CGSize, tiles: [CGRect], content: [CGRect], controls: [CGRect]) {
    let sky = Landscape(size: size, vertical: side, tiles: tiles, obstacles: controls)
    let label = side ? "side" : "bottom"
    expect(sky.balloons.count >= 3, "Several balloons on " + label)
    guard let target = sky.nearest(to: tiles[1]) else { return }
    let orange = sky.balloons[target]
    expectEqual(orange.style, 2)
    expect(orange.lift >= 7, "Clear climb on " + label)
    print(label, "clock hover lift", orange.lift)
    for b in sky.balloons {
        let dx = b.drift + 0.36 * b.height, dy = 0.562 * b.height
        let path = CGRect(x: b.center.x - dx, y: b.center.y - dy - b.lift,
                          width: 2 * dx, height: 2 * dy + b.lift)
        expect(!(controls + content).contains { $0.intersects(path) }, "Clear flight on " + label + " " + String(describing: path))
        expect(Flight.flame.boundingRect.height * b.height / 100 >= 6, "Visible flame on " + label)
    }
}
checkPreview(side: true, size: CGSize(width: 56, height: 420),
    tiles: [(18,71),(93,51),(148,38),(190,77),(271,59),(334,50)].map {
        CGRect(x: 3, y: $0.0, width: 50, height: $0.1)
    },
    content: [(38,30),(103,30),(151,32),(215,27),(286,30),(346,26)].map {
        CGRect(x: 10, y: $0.0, width: 36, height: $0.1)
    },
    controls: [CGRect(x: 22,y: 3,width: 12,height: 12), CGRect(x: 0,y: 388,width: 56,height: 32)])
checkPreview(side: false, size: CGSize(width: 872, height: 48),
    tiles: [(8,122),(137,172),(315,40),(362,171),(539,222),(767,44)].map {
        CGRect(x: $0.0, y: 4, width: $0.1, height: 40)
    },
    content: [(12,44),(97,26),(141,44),(276,24),(319,32),(366,44),(501,27),(543,44),(727,31),(780,16)].map {
        CGRect(x: $0.0, y: 9, width: $0.1, height: 30)
    },
    controls: [CGRect(x: 819,y: 0,width: 53,height: 48)])

let fleet = sampleSky(side: false, thickness: 48, lengths: [2.6,3.6,0.85,3.6,4.6,1]).balloons
let near = fleet[1], far = fleet[2]
expect(near.height > far.height && near.speed > far.speed, "Perspective")
var wind = Breeze()
wind.redirect(fleet: fleet, from: nil, now: 0)
func state(_ index: Int, _ time: Double, _ active: Int? = 1) -> Response {
    wind.state(index, fleet: fleet, focus: active, now: time)
}
expect(state(1, 0.2).fire > 0.99 && state(1, 0.2).rise < 0.2, "Ignition before lift")
expectEqual(state(1, 1).rise, 1)
expectEqual(state(1, 3.2).rise, 0)
expect(state(0, 1).aside < 0 && state(3, 1).aside > 0, "Neighbors part")
let lift = state(1, 0.45).rise
wind.redirect(fleet: fleet, from: 1, now: 0.45)
expectEqual(state(1, 0.45, 0).rise, lift)
wind.redirect(fleet: fleet, from: 0, now: 1.5)
expectEqual(state(0, 3, nil).rise, 0)
expectEqual(state(0, 3, nil).fire, 0)
expectEqual(state(1, 3, nil).aside, 0)

func luminance(_ rgb: Int, glaze: Int = 0, opacity: Double = 0) -> Double {
    func linear(_ shift: Int) -> Double {
        let x = Double((rgb >> shift) & 255), y = Double((glaze >> shift) & 255)
        let v = (x + (y-x)*opacity)/255
        return v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return linear(16)*0.2126 + linear(8)*0.7152 + linear(0)*0.0722
}
var minimum = 100.0
for rgb in Flight.colors.map({$0.1}) + [0x575f91, 0x357390, 0xa86b4b, 0xef4107] {
    for (color, alpha) in [(0xfffcf4,0.39),(0xffe5a0,0.36)] {
        let light = luminance(rgb, glaze: color, opacity: alpha)
        for text in [0x102344,0x162946] {
            minimum = min(minimum, (light+0.05)/(luminance(text)+0.05))
        }
    }
}
print("Minimum tested contrast", minimum)
expect(minimum >= 4.5, "Navy on glazed colours")
