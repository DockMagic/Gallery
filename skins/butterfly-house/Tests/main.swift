import SwiftUI
import DockMagicKit

func scene(_ edge: DockEdge, _ width: Double, _ count: Int) -> SkinContext {
    let side = edge != .bottom
    let unit = width / 77
    func rect(_ a: Double, _ b: Double, _ length: Double, _ depth: Double) -> CGRect {
        let flat = CGRect(x: a*unit, y: b*unit, width: length*unit, height: depth*unit)
        return side ? CGRect(x: flat.minY, y: flat.minX, width: flat.height, height: flat.width) : flat
    }
    var a = side ? 24.0 : 12
    var frames = [CGRect]()
    for i in 0..<count {
        let length = side ? [68.0,98,52][i % 3] : [65.0,272,196][i % 3]
        frames.append(rect(a, side ? 3 : 6, length, side ? 71 : 65))
        a += length + (side ? 5 : 10)
    }
    let end = a + (side ? 4 : 5)
    let bar = rect(0,0,end + (side ? 43 : 80),77)
    var context = SkinContext(size: bar.size, edge: edge, tiles: frames, hoveredIndex: 0)
    context.addButton = side ? rect(end+10,15,21,21) : rect(end+26,6,30,30)
    context.settingsButton = side ? rect(end+10,42,21,21) : rect(end+26,41,30,30)
    context.pinButton = side ? rect(5,30,15,15) : nil
    context.separator = rect(end,16,1,45)
    return context
}

var samples = 0
for edge in [DockEdge.bottom, .left, .right] {
    for w in [36.0, 54, 77, 99] {
        for count in [1,2,3,6,8,14,20] {
            let c = scene(edge,w,count)
            let garden = Garden(c)
            let label = "\(edge), width \(w), \(count) tiles"
            expect(garden.spots.count >= 2, "Two or more complete butterflies on \(label)")
            expect(c.tiles.indices.allSatisfy { i in garden.spots.contains { $0.near(i) } }, "Hover response on \(label)")
            var contained = true, separated = true, clear = true
            var loops = true, landed = true, flaps = true
            for spot in garden.spots {
                var rises = 0, beats = 0
                var previous = 0.0, opening = false
                var minWing = 1.0, maxWing = 0.0
                let home = spot.pose(time: 0, elapsed: nil)
                let finish = spot.pose(time: 0, elapsed: Perch.duration)
                landed = landed && abs(home.point.x - finish.point.x) < 0.001
                    && abs(home.point.y - finish.point.y) < 0.001 && abs(home.spread - finish.spread) < 0.001
                var high = false
                for frame in 0...80 {
                    let time = Double(frame) / 80 * Perch.duration
                    let pose = spot.pose(time: time, elapsed: time)
                    let resting = spot.pose(time: time*2, elapsed: nil)
                    minWing = min(minWing, resting.spread)
                    maxWing = max(maxWing, resting.spread)
                    if pose.spread > previous && !opening { beats += 1 }
                    opening = pose.spread > previous
                    previous = pose.spread
                    let distance = garden.side ? pose.point.x - home.point.x : pose.point.y - home.point.y
                    let above = abs(distance) > abs(spot.reach) / 2
                    if above && !high { rises += 1 }
                    high = above
                    let dx = (14.5*pose.spread + 11*abs(sin(pose.angle))) * pose.scale
                    let dy = (11 + 14*pose.spread*abs(sin(pose.angle))) * pose.scale
                    let box = CGRect(x: pose.point.x-dx, y: pose.point.y-dy, width: dx*2, height: dy*2)
                    contained = contained && CGRect(origin: .zero, size: c.size).contains(box)
                    clear = clear && !garden.obstacles.contains { $0.intersects(box) }
                    if count == 2 {
                        let plane = garden.side ? pose.point.x : pose.point.y
                        separated = separated && abs(plane - w/2) >= (garden.side ? dx : dy)
                    }
                    samples += 1
                }
                loops = loops && rises == 2
                flaps = flaps && beats >= 7 && minWing < 0.65 && maxWing > 0.97
            }
            expect(contained, "Art inside \(label)")
            expect(clear, "No control or separator overlap on \(label)")
            expect(separated, "Separate flight paths on \(label)")
            expect(flaps, "Slow resting wings and faster flight on \(label)")
            expect(loops && landed, "Two loops and landing on \(label)")
        }
    }
}
print("Sampled \(samples) flight positions")

func luminance(_ color: Color) -> Double {
    let rgb = color.resolve(in: EnvironmentValues())
    return Double(rgb.linearRed)*0.2126 + Double(rgb.linearGreen)*0.7152 + Double(rgb.linearBlue)*0.0722
}
let sky = Wings.palette(1).0.resolve(in: EnvironmentValues())
let coral = Wings.palette(2).0.resolve(in: EnvironmentValues())
let lemon = Wings.palette(0).0.resolve(in: EnvironmentValues())
expect(lemon.red > 0.9 && lemon.green > 0.75 && lemon.blue < 0.3, "Lemon")
expect(sky.blue > sky.green && sky.green > sky.red, "Sky")
expect(coral.red > 0.95 && coral.blue < coral.green && coral.green < 0.6, "Coral")
expectEqual(Set((0..<20).map { Wings.palette($0).0 }).count, 20)
for ground in [Glass.ivory, Color(rgb: 0x74CBB4), Color(rgb: 0xFFF0BC), Color(rgb: 0xF9C162)] {
    for text in [Glass.ink, Glass.secondary] {
        let contrast = (luminance(ground) + 0.05) / (luminance(text) + 0.05)
        expect(contrast >= 4.5, "Dark teal on mint, cream and active glass")
        print("Contrast", contrast)
    }
}
