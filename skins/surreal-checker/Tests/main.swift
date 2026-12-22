import SwiftUI

func check(_ scene: Landscape) {
    let occupied = scene.plates + scene.controls
    for (tile, plate) in zip(scene.tiles, scene.plates) {
        expect(tile.contains(plate) && plate.height >= tile.height * 0.69, "Text backing")
        expect(plate.width >= tile.width * 0.76, "Readable width")
    }
    if scene.side && scene.tiles.count > 1 {
        expect(scene.terraces.count == scene.tiles.count-1, "Missing checker floor")
        for (i, band) in scene.terraces.enumerated() {
            let kind: Relic.Kind = i.isMultiple(of: 2) ? .orb : .arch
            expect(scene.objects.contains { $0.kind == kind && band.contains($0.gap) }, "Empty side gap")
        }
    }
    let pieces = scene.objects
    expect(pieces.contains { $0.kind == .arch }, "Missing arch at \(scene.size)")
    expect(pieces.contains { $0.kind == .orb }, "Missing sphere at \(scene.size)")
    if !scene.side || scene.size.width >= 76 {
        expect(pieces.contains { $0.kind == .gate }, "Missing doorway at \(scene.size)")
    }
    var frames: [CGRect] = []
    for item in pieces {
        let frame = CGRect(x: item.x - item.width / 2, y: item.foot - item.height,
                           width: item.width, height: item.height)
        expect(scene.bounds.contains(item.gap), "Offscreen gap")
        expect(item.gap.insetBy(dx: -0.001, dy: -0.001).contains(frame), "Clipped object")
        expect(!occupied.contains(where: { item.gap.intersects($0) }), "Occupied gap")
        expect(item.width >= (item.kind == .orb ? 8 : 9), "Undersized")
        expect(frame.minX >= item.gap.minX + 1.99 && frame.maxX <= item.gap.maxX - 1.99, "Horizontal clearance")
        expect(frame.minY >= item.gap.minY + 1.49, "Top clearance")
        expect(!scene.tiles.contains { tile in
            frame.intersects(tile.insetBy(dx: scene.side ? 0 : 3, dy: scene.side ? 7 : 0))
        }, "Overlapping text area")
        expect(!frames.contains(where: { frame.intersects($0) }), "Overlapping decorations")
        frames.append(frame)
        let travel = (0...96).map { item.reach(DreamLight(hour: Double($0)/4)) }
        expect(travel.allSatisfy { v in
            abs(v.x) + item.width * 0.26 <= item.gap.width / 2 &&
            v.y > 0 && item.foot + v.y <= item.gap.maxY + 0.001
        }, "Shadow exceeds gap")
        expect(travel[24].x > travel[72].x && travel[24].y == travel[72].y, "Shadow must turn")
        expect(travel[24].y > travel[48].y * 1.35, "Shadow must stretch")
        if item.kind == .orb {
            let offsets = (0...130).map { item.bob(Double($0)/10) }
            expect(abs(offsets.first! - offsets.last!) < 1e-8, "13-second loop")
            expect(offsets.min()! >= 0 && offsets.max()! + 1 < item.height / item.width, "Ball clipped")
            expect(offsets.max()! - offsets.min()! > 0.41, "Ball is still")
        }
    }
}

for count in [1, 2, 6, 24] {
    for height in [34.0, 55, 65, 88] {
        var x = 12.0
        var tiles: [CGRect] = []
        for i in 0..<count {
            let width = height * (i % 2 == 0 ? 0.86 : 3.5)
            tiles.append(CGRect(x:x,y:6,width:width,height:height))
            x += width + 10
        }
        let controls = [CGRect(x:x+4,y:10,width:1,height:height-8),
                        CGRect(x:x+32,y:6,width:30,height:height/2-2),
                        CGRect(x:x+32,y:height/2+8,width:30,height:height/2-2)]
        check(Landscape(size:CGSize(width:x+86,height:height+12),side:false,tiles:tiles,controls:controls))
    }
    for w in [48.0, 60, 77, 92] {
        let tiles = (0..<count).map { CGRect(x:3,y:24 + Double($0)*74,width:w-6,height:69) }
        let y = tiles.last!.maxY
        let controls = [CGRect(x:w/2-8,y:4,width:16,height:16),CGRect(x:15,y:y+7,width:w-30,height:1),
                        CGRect(x:w/2-24,y:y+18,width:22,height:22),
                        CGRect(x:w/2+2,y:y+18,width:22,height:22)]
        check(Landscape(size:CGSize(width:w,height:y+49),side:true,tiles:tiles,controls:controls))
    }
}
// Mixed tile heights, including the short gauge between two taller tiles.
var cursor = 24.0
var sampleTiles: [CGRect] = []
for h in [98.0,68,53,107,82,69] {
    sampleTiles.append(CGRect(x: 3, y: cursor, width: 71, height: h))
    cursor += h + 5
}
check(Landscape(size: CGSize(width:77,height:cursor+44), side:true, tiles:sampleTiles,
                controls:[CGRect(x:30,y:4,width:16,height:16),
                          CGRect(x:15,y:cursor+2,width:47,height:1),
                          CGRect(x:14,y:cursor+13,width:22,height:22),
                          CGRect(x:41,y:cursor+13,width:22,height:22)]))
for kind in [Relic.Kind.arch, .orb, .gate] {
    expect(Relic(kind, CGRect(x:0,y:0,width:10,height:72), depth:0.7) == nil, "Reject narrow sliver")
    expect(Relic(kind, CGRect(x:0,y:0,width:60,height:10), depth:0.7) == nil, "Reject short sliver")
}
for rows in [3,4,5,6,8,13,17,22] {
    let depths = (0...rows).map { Landscape.depth($0, rows: rows) }
    let distances = zip(depths.dropFirst(),depths).map(-)
    expect(abs(depths.last! - 1) < 0.00001 && depths.first! == 0, "Projection bounds")
    expect(distances.first! > 0 && distances == distances.sorted(), "Floor perspective")
}

let local = Calendar.current.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 9, minute: 30))!
expect(abs(DreamLight(date: local).direction - DreamLight(hour: 9.5).direction) < 1e-8, "Local minutes")
expect(abs(DreamLight(hour: 24).direction - DreamLight(hour: 0).direction) < 1e-8, "Midnight continuity")

func luminance(_ color: Color) -> Double {
    let c = color.resolve(in: EnvironmentValues())
    return Double(0.2126 * c.linearRed + 0.7152 * c.linearGreen + 0.0722 * c.linearBlue)
}
for text in [Color.white, ink(0xE1D6F5)] {
    let surfaces = [0x251546,0x180E33,0x21102E,0x542D58,0x6A3550,0x5C304F,0x644065]
    let minimum = surfaces.map { (luminance(text)+0.05)/(luminance(ink($0))+0.05) }.min()!
    print("Minimum solid fill contrast", minimum)
    expect(minimum > 4.5, "Text contrast")
}
