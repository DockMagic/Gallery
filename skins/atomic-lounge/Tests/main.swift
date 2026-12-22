import DockMagicKit
import SwiftUI

expect(abs(Room.phase(24,96) - .pi/2) < 0.00001,"quarter turn")
expectEqual(Room.phase(96,96),0)
for count in [1,6,24] {
    for edge in [DockEdge.bottom, .left, .right] {
        let bottom = edge == .bottom
        let tiles = (0..<count).map { i in
            bottom ? CGRect(x:8+i*178,y:4,width:172,height:40) : CGRect(x:3,y:18+i*76,width:50,height:72)
        }
        let end = tiles.last!
        let size = bottom ? CGSize(width:end.maxX+61,height:48) : CGSize(width:56,height:end.maxY+36)
        let line = bottom ? CGRect(x:end.maxX+9,y:8,width:1,height:32) : CGRect(x:11,y:end.maxY+5,width:34,height:1)
        let plus = bottom ? CGRect(x:end.maxX+27,y:4,width:19,height:18) : CGRect(x:10,y:end.maxY+12,width:16,height:16)
        let gear = plus.offsetBy(dx:bottom ? 0 : 19,dy:bottom ? 22 : 0)
        let pin: CGRect? = bottom ? nil : CGRect(x:22,y:3,width:12,height:12)
        var c = SkinContext(size:size,edge:edge,tiles:tiles,hoveredIndex:count-1)
        c.addButton = plus
        c.settingsButton = gear
        c.pinButton = pin
        c.separator = line
        let room = Room(c)
        expect(room.art.contains { $0.star } && room.art.contains { !$0.star },"both motifs")
        expect(room.rail >= 4 && room.foot >= 7 && room.margin >= 7,"wood and legs")
        expect(room.art.contains { $0.star && max($0.box.height,$0.box.width) >= 19 },"large star")
        expect(room.art.contains { !$0.star && max($0.box.height,$0.box.width) >= 19 },"large boomerang")
        for mark in room.art {
            expect(mark.box.maxY <= size.height-room.rail,"above walnut")
            expect(mark.box.height <= 3.81 * mark.box.width,"whole motif")
            expect(room.bounds.contains(mark.box) && !(c.occupied+[line]).contains { $0.intersects(mark.box) },"clearance")
        }
        expectEqual(room.tracks.count,2)
        for t in room.tracks {
            expectEqual(t.point(0),t.point(16))
            expect(t.path.boundingRect.contains(end),"wraps whole tile")
            expect(room.bounds.contains(t.path.boundingRect),"full orbit")
            expect(t.point(0) != t.point(4),"moving")
        }
    }
}
func luminance(_ rgb:[Double]) -> Double {
    let values: [Double] = rgb.map { v in
        if v <= 0.04045 { return v/12.92 }
        return pow((v+0.055)/1.055,2.4)
    }
    return values[0]*0.2126 + values[1]*0.7152 + values[2]*0.0722
}
let base = [0.045,0.34,0.33]
let cream = [1.0,0.94,0.79]
let bright = zip(base,[1.0,0.74,0.19]).map { $0*0.86+$1*0.14 }
let secondary = zip(bright,cream).map { $0*0.14+$1*0.86 }
let ratio = (luminance(secondary)+0.05)/(luminance(bright)+0.05)
print(ratio)
expect(ratio > 4.5,"secondary on pressed background")
