import Foundation

func luminance(_ rgb: Ink) -> Double {
    func linear(_ v: Double) -> Double {
        v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055, 2.4)
    }
    return linear(rgb.r)*0.2126 + linear(rgb.g)*0.7152 + linear(rgb.b)*0.0722
}
func contrast(_ a: Ink, _ b: Ink) -> Double {
    (luminance(a)+0.05)/(luminance(b)+0.05)
}
let secondary = Ink(0xe3eef4)
for hour in [0.0,6.5,12.0,18.5] {
    let colors = Daylight.at(hour)
    for tone in [colors.zenith, colors.horizon, colors.water, colors.deep] + House.walls {
        expect(contrast(secondary, tone.mix(Ink(0x071426),0.64)) >= 4.5, "control on shaded scenery")
    }
}
for i in 0..<10 {
    let house = House(x: 0, width: 20, index: i, active: false, lit: false)
    expect(contrast(secondary, house.wall.mix(Ink(0x071426),0.38)) >= 4.5, "label on facade")
}
expectEqual(Daylight.at(12).lamps, 0)
expectEqual(Daylight.at(17.5).lamps, 0)
expectEqual(Daylight.at(23).lamps, 1)
expectEqual(Daylight.at(5).lamps, 1)
expect(Daylight.at(18).lamps > 0 && Daylight.at(18).lamps < 1, "lamps fade up")
expectEqual(luminance(Daylight.at(0).water), luminance(Daylight.at(24).water))
expect(luminance(Daylight.at(12).water) > luminance(Daylight.at(2).water), "lighter canal by day")
expect(luminance(Daylight.at(12).zenith) > luminance(Daylight.at(2).zenith), "lighter sky by day")
var last = Daylight.at(0)
for minute in 1...1440 {
    let light = Daylight.at(Double(minute)/60)
    expect(abs(light.lamps - last.lamps) < 0.023, "smooth lamps")
    expect(abs(light.water.r - last.water.r) < 0.01, "smooth water")
    expect(abs(light.zenith.b - last.zenith.b) < 0.01, "smooth sky")
    last = light
}
print("Clock and colors checked")

func layout(side: Bool, thickness: CGFloat, count: Int) {
    var tiles = [CGRect]()
    var buttons = [CGRect]()
    var p: CGFloat = 8
    if side {
        buttons.append(CGRect(x: thickness/2-6, y: 3, width: 12, height: 12))
        p = 18
    }
    for i in 0..<count {
        let length = (thickness-8) * (side ? [1.3,1,0.83][i%3] : [1,2.1,3.2,4.3][i%4])
        tiles.append(side ? CGRect(x: 3,y: p,width: thickness-6,height: length)
                          : CGRect(x: p,y: 4,width: length,height: thickness-8))
        p += length + (side ? 4 : 6)
    }
    buttons.append(side ? CGRect(x: 5,y: p,width: thickness-10,height: 1)
                        : CGRect(x: p,y: 5,width: 1,height: thickness-10))
    for d in [1.0, 17.0] {
        buttons.append(side ? CGRect(x: d,y: p+5,width: 14,height: 14)
                            : CGRect(x: p+5,y: d,width: 14,height: 14))
    }
    let size = side ? CGSize(width: thickness,height: p+25) : CGSize(width: p+25,height: thickness)
    for focus in Set([0,count/2,count-1]) {
        let runs = Reach.plan(size: size, side: side, tiles: tiles, controls: buttons, focus: focus)
        let ends = Reach.scenery(size: size, side: side, streets: runs)
        let frames = (runs + ends).map { $0.rect }.sorted { side ? $0.minY < $1.minY : $0.minX < $1.minX }
        var cursor: CGFloat = 0
        for frame in frames {
            expect(abs((side ? frame.minY : frame.minX) - cursor) < 0.001, "continuous scenery")
            cursor = side ? frame.maxY : frame.maxX
        }
        expect(abs(cursor - (side ? size.height : size.width)) < 0.001, "reaches far edge")
        if let tail = ends.last {
            expect(!tail.houses.isEmpty, "low houses behind controls")
            expect(tail.houses.allSatisfy { $0.distant && !$0.active && $0.width >= 9 }, "whole distant gables")
            expect(tail.lamps.isEmpty && tail.passage(2,row:0,rows:1) == nil, "no lamp or boat on buttons")
            expect(tail.water > 5 && tail.houses.last!.mid + tail.houses.last!.width/2 >= tail.rect.maxX-0.001, "canal and houses fill end")
            if !side, let first = runs.first { expectEqual(first.quay,tail.quay) }
        } else { expect(false,"missing end scene") }
        if count == 0 { continue }
        expectEqual(runs.count, side ? count : 1)
        let lamps = runs.flatMap { $0.lamps }
        expect(!lamps.isEmpty && lamps.count <= 7, "a few street lamps")
        let all = runs.flatMap { $0.houses }
        expectEqual(all.filter { $0.lit }.count, 1)
        let active = all.filter { $0.active }
        expect(active.reduce(0.0) { $0 + $1.width } >= tiles[focus].width*0.76, "full hover")
        for street in runs {
            expect(!buttons.contains { $0.intersects(street.rect) }, "control clearance")
            expect(!street.houses.isEmpty, "street present")
            for h in street.houses {
                expect(h.width >= 9 && h.x >= street.rect.minX-0.001 && h.x+h.width <= street.rect.maxX+0.001, "whole house")
                expect(h.apex(street.rect) > street.rect.minY && h.apex(street.rect)+h.heightOfRoof(street.rect) < street.quay, "upright")
                expect(abs(street.wobble(0,4,h)-street.wobble(1,4,h)) > 0.00001, "water moves")
            }
            for x in street.lamps {
                expect(street.lampWidth >= 7 && street.lampWidth * 37/14 < street.quay-street.rect.minY, "lamp scale and height")
                expect(x >= street.rect.minX + street.lampWidth/2 && x <= street.rect.maxX - street.lampWidth/2, "whole lamp")
            }
        }
    }
}
for size in [36.0,48.0,66.0,86.0] {
    for count in [0,1,2,6,22] {
        layout(side:false, thickness:size, count:count)
        layout(side:true, thickness:size, count:count)
    }
}
print("Geometry checked for 40 sizes and lengths")

for width in [36.0,58.0,96.0,820.0,1800.0] {
    let street = Reach(rect: CGRect(x: 2,y: 12,width: width,height: 46))
    var visible = 0
    var prev: Double?
    var entries = 0
    for i in 0..<1600 {
        let t = Double(i)/8
        if let boat = street.passage(t,row: 0,rows: 1) {
            visible += 1
            expect(boat.x-12*boat.scale >= street.rect.minX && boat.x+12*boat.scale <= street.rect.maxX, "whole hull")
            expect(5.1*boat.scale+0.42 < street.water*0.48, "boat fits canal")
            expect((0...1).contains(boat.opacity), "fade")
            if let x = prev { expect(boat.x > x, "glide") } else { entries += 1 }
            prev = boat.x
        } else { prev = nil }
    }
    expect(visible > 0 && visible < 800 && entries >= 2, "occasional crossing")
}
let sideStreet = Reach(rect: CGRect(x:0,y:0,width:56,height:54))
expect(sideStreet.passage(3, row:0,rows:3) != nil, "first canal")
expect(sideStreet.passage(67, row:1,rows:3) != nil, "next canal")
expect(sideStreet.passage(67, row:0,rows:3) == nil, "one boat")
print("Glide, fading, cadence and side rotation checked")
