import Foundation
import SwiftUI

expectEqual(Current.duration(heating: true), 0.5)
expectEqual(Current.duration(heating: false), 1.65)
var lowest = 1.0
var highest = 0.0
var largestStep = 0.0
for i in 0..<24 {
    var previous = Current.shimmer(0, i)
    for tick in 1...720 {
        let value = Current.shimmer(Double(tick) / 6, i)
        lowest = min(lowest, value)
        highest = max(highest, value)
        largestStep = max(largestStep, abs(value - previous))
        previous = value
    }
}
expect(lowest > 0 && highest < 0.11, "Filaments stay on and faint")
expect(highest - lowest > 0.06 && largestStep < 0.031, "Gentle variation at six frames per second")
expect(Current.shimmer(3, 0) != Current.shimmer(3, 1), "Independent phases")
print("Filament opacity", lowest, highest, "maximum step", largestStep)

func luminance(_ color: Color) -> Double {
    let rgb = color.resolve(in: EnvironmentValues())
    return 0.2126 * Double(rgb.linearRed) + 0.7152 * Double(rgb.linearGreen) + 0.0722 * Double(rgb.linearBlue)
}
let palette = GlowTubesSkin().colors
for label in [palette.text, palette.secondaryText] {
    let light = luminance(label ?? .black)
    for surface in [0x180e0d, 0x311508, 0x65463a] {
        let ratio = (light + 0.05) / (luminance(ink(surface)) + 0.05)
        print("Contrast", ratio)
        expect(ratio >= 4.5, "Readable label on smoked glass")
    }
}

var count = 0
for side in [false, true] {
    for thickness: CGFloat in [28, 40, 55, 65, 71, 100] {
        for length in [1, 2, 6, 24] {
            var tiles = [CGRect]()
            var offset: CGFloat = side ? 26 : 12
            for i in 0..<length {
                let span = side ? thickness * [0.76, 1, 1.4][i % 3] : thickness * [0.86, 1.9, 2.94, 5.42][i % 4]
                tiles.append(side ? CGRect(x:3, y:offset, width:thickness, height:span)
                             : CGRect(x:offset, y:6, width:span, height:thickness))
                offset += span + (side ? 6 : 10)
            }
            let size = side ? CGSize(width:thickness+6, height:offset+40) : CGSize(width:offset+55, height:thickness+12)
            let divider = side ? CGRect(x:4, y:offset-5, width:thickness-2, height:1)
                               : CGRect(x:offset-9, y:8, width:1, height:thickness-4)
            var stops = [divider]
            if side { stops.append(CGRect(x:thickness/2-6, y:7, width:18, height:18)) }
            var last: CGRect?
            for tile in tiles {
                let tube = Tube(tile:tile, side:side, size:size, obstacles:stops)
                let frame = tube.box
                let arch = tube.coil.boundingRect
                expect(CGRect(origin:.zero,size:size).contains(frame), "Whole tube inside bar")
                expect(frame.contains(tile), "Tube surrounds tile")
                expect(frame.insetBy(dx:-0.001,dy:-0.001).contains(tube.socket), "Brass foot fits")
                expect(arch.maxY < tube.socket.minY && arch.midY < tile.midY, "Upright coil ends above socket")
                expect(arch.width > tile.width * 0.7 && arch.height > tile.height * 0.65, "Generous hover")
                expect(tube.screen.contains(CGPoint(x:tile.midX,y:tile.midY)), "Dark centre")
                expect(tube.mesh.boundingRect.width >= arch.width * 0.9, "Wires cross the dome")
                expect(!stops.contains { frame.insetBy(dx:-0.4,dy:-0.4).intersects($0) }, "Controls clear")
                if let last { expect(!last.intersects(frame), "Adjacent tubes stay separate") }
                last = frame
                count += 1
            }
        }
    }
}
print("Tube geometries", count)
