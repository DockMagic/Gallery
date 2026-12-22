import DockMagicKit
import SwiftUI

func luminance(_ hex: Int) -> Double {
    func channel(_ shift: Int) -> Double {
        let v = Double(hex >> shift & 255) / 255
        return v < 0.04045 ? v / 12.92 : pow((v + 0.055) / 1.055, 2.4)
    }
    return 0.2126 * channel(16) + 0.7152 * channel(8) + 0.0722 * channel(0)
}

for ink in [Paints.ink, Paints.caption] {
    for background in [Paints.shade, Paints.openShade, 0xf7cd73, 0xf5bf66, 0xe5f6e6] {
        let contrast = (luminance(background)+0.05)/(luminance(ink)+0.05)
        expect(contrast >= 4.5, "Contrast \(contrast) for \(ink) on \(background)")
    }
}

for length: CGFloat in [70, 400, 900, 2400] {
    let cycle = Sun.cycle(length)
    let start = Sun.position(0, length:length)
    expect(start < 0 && Sun.position(cycle/2,length:length) > length, "Sun reaches both ends")
    expect(abs(Sun.position(cycle,length:length)-start) < 0.01, "No jump at end of cycle")
    expect(abs(Sun.position(cycle/4,length:length)-length/2) < 0.01, "Light crosses center")
    var last = start
    for step in 1...Int(cycle*3) {
        let now = Sun.position(Double(step)/6,length:length)
        expect(now >= last && now-last < 9, "Smooth forward motion")
        last = now
    }
}
expect(Mist.opacity(0) == 0 && Mist.opacity(1) == 0, "Puff starts and ends clear")
expect(Mist.opacity(0.38) == 1 && Mist.opacity(0.85) < 0.3, "Single puff dissipates")

func sampleBar(_ edge: DockEdge, _ count: Int, _ breadth: CGFloat) -> SkinContext {
    let side = edge != .bottom
    let gap: CGFloat = side ? 3 : 6
    var pos: CGFloat = side ? 18 : 9
    var tiles: [CGRect] = []
    for i in 0..<count {
        let length = (breadth-8) * [1.0, side ? 1.55 : 4.3, 0.8][i%3]
        let tile = side ? CGRect(x:4,y:pos,width:breadth-8,height:length)
                        : CGRect(x:pos,y:5,width:length,height:breadth-10)
        tiles.append(tile)
        pos += length+gap
    }
    let size = side ? CGSize(width:breadth,height:pos+36) : CGSize(width:pos+55,height:breadth)
    var c = SkinContext(size:size,edge:edge,tiles:tiles)
    if side {
        c.pinButton = CGRect(x:breadth/2-6,y:3,width:12,height:12)
        c.separator = CGRect(x:10,y:pos+2,width:breadth-20,height:1)
        c.addButton = CGRect(x:breadth/2-18,y:pos+10,width:16,height:16)
        c.settingsButton = CGRect(x:breadth/2+2,y:pos+10,width:16,height:16)
    } else {
        c.separator = CGRect(x:pos+3,y:7,width:1,height:breadth-14)
        c.addButton = CGRect(x:pos+20,y:breadth/2-19,width:18,height:18)
        c.settingsButton = CGRect(x:pos+20,y:breadth/2+1,width:18,height:18)
    }
    return c
}

for edge: DockEdge in [.bottom,.left,.right] {
    for count in [1,2,6,18] {
        for breadth: CGFloat in [40,50,58,86] {
            let plan = HousePlan(sampleBar(edge,count,breadth))
            let plants = plan.garden()
            expect(!plants.isEmpty, "Plants present on \(edge) at \(breadth)")
            for plant in plants {
                expect(plan.bounds.contains(plant.box), "Whole plant inside bar")
                expect(!plan.clearOf.contains { $0.intersects(plant.box) }, "Clear of tiles and controls")
            }
            for i in plan.tiles.indices {
                let bay = plan.bay(i)
                expect(bay.contains(plan.tiles[i]), "Bay contains tile")
                expect(!plan.controls.contains { $0.intersects(bay.insetBy(dx:-1.55,dy:-1.55)) }, "Controls clear of iron")
                let closed = Pane(size:bay.size,lift:0)
                let open = Pane(size:bay.size,lift:1)
                expect(open.rail < closed.rail && open.corner > closed.corner, "Sash tilts")
                expect(open.rail > open.height*0.70 && open.width-2*open.corner > open.width*0.70, "Full hover pane")
                expect(open.rise <= open.rail, "Upright arch")
                expect(plan.glazing.contains(CGPoint(x:bay.midX,y:bay.midY)), "Light reaches this tile")
            }
        }
    }
}
