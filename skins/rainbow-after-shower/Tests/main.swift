import SwiftUI

for count in [1,2,3,6,24] {
    for side in [true,false] {
        let tiles = (0..<count).map { i in
            CGRect(x:side ? 0 : i*84,y:side ? i*84 : 0,width:side ? 52 : 80,height:side ? 80 : 42)
        }
        let area = tiles.reduce(CGRect.null) { $0.union($1) }
        let slots = Sky.cloudSlots(tiles,side:side)
        expect(!slots.isEmpty && slots.count <= 3,"Sparse clouds")
        for slot in slots {
            expect(slot.midX-slot.width*0.62 >= area.minX && slot.midX+slot.width*0.62 <= area.maxX,"Horizontal fit through drift")
            expect(slot.midY-slot.width*0.30 >= area.minY && slot.midY+slot.width*0.22 <= area.maxY,"Vertical fit")
        }
    }
}
for i in 0..<3 {
    let period = 2 * Double.pi / (0.072 + Double(i)*0.012)
    expect(abs(Sky.drift(period,i)-Sky.drift(0,i)) < 0.0001, "Smooth loop")
    expect(abs(Sky.drift(period/2,i)-Sky.drift(0,i)) > 0.1 || abs(Sky.drift(period/4,i)) > 0.9, "Moving")
    for tick in 0...600 {
        let t = Double(tick)/6
        let offset = Sky.drift(t,i)*0.12
        expect(abs(offset)+0.68/2 < 0.5, "Cloud fits")
        expect(abs(offset-Sky.drift(t+1/6,i)*0.12) < 0.002, "Gentle step")
    }
}
for width in [32,50,120,820,2400] {
    let rect = CGRect(x:0,y:0,width:width,height:40)
    expect(Sky.foot(rect,true,1) < Sky.foot(rect,false,0), "Separate bows")
    expect(Sky.foot(rect,false,1) < min(32,rect.width/2), "Feet in end tiles")
}
func linear(_ v: Double) -> Double {
    if v < 0.04045 { return v/12.92 }
    return pow((v+0.055)/1.055,2.4)
}
func light(_ rgb: [Double]) -> Double {
    0.2126*linear(rgb[0]) + 0.7152*linear(rgb[1]) + 0.0722*linear(rgb[2])
}
for rgb in Sky.bands {
    let channels: [Int] = [rgb >> 16, (rgb >> 8) & 255, rgb & 255]
    let wash: [Double] = channels.map { v in Sky.hoverWash + (1-Sky.hoverWash) * Double(v) / 255.0 }
    for ink in [[0.035,0.15,0.29],[0.045,0.17,0.32]] {
        expect((light(wash)+0.05)/(light(ink)+0.05) >= 4.5, "Rainbow contrast")
    }
}
