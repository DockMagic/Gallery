import SwiftUI

func sampleRack(_ side: Bool, _ w: CGFloat, _ count: Int, _ hover: Int?) -> (Rack,CGRect) {
    var pos: CGFloat = side ? 24 : 12
    var tiles: [CGRect] = []
    for i in 0..<count {
        let span = [0.78,1.7,3.3][i%3]*w
        let tile = side ? CGRect(x:3,y:pos,width:w-6,height:span)
                        : CGRect(x:pos,y:6,width:span,height:w-12)
        tiles.append(tile)
        pos += span + (side ? 6 : 10)
    }
    let pin = side ? CGRect(x:w/2-8,y:4,width:16,height:16) : nil
    let divider = side ? CGRect(x:4,y:pos+1,width:w-8,height:1)
                       : CGRect(x:pos+4,y:8,width:1,height:w-16)
    let k = side ? min(22,(w-10)/2) : min(30,(w-6)/2)
    let add = side ? CGRect(x:w/2-k-2.5,y:pos+12,width:k,height:k)
                   : CGRect(x:pos+32,y:w/2-k-2,width:k,height:k)
    let gear = side ? add.offsetBy(dx:k+5,dy:0) : add.offsetBy(dx:0,dy:k+4)
    let size = side ? CGSize(width:w,height:add.maxY+9) : CGSize(width:gear.maxX+24,height:w)
    return (Rack(size:size,side:side,tiles:tiles,add:add,gear:gear,pin:pin,divider:divider,active:hover),divider)
}

var issues = Set<String>()
var frames = 0
for side in [false,true] {
    for w: CGFloat in [40,44,55,60,64,77,100] {
        for count in [1,2,6,19] {
            for index in [-1,0,count/2,count-1] {
                let (rack,divider) = sampleRack(side,w,count,index < 0 ? nil : index)
                let occupied = rack.tiles + rack.buttons + [divider]
                let info = "side \(side), width \(w)"
                if rack.scope == nil { issues.insert("missing scope \(info)") }
                let hardware = rack.knobs + rack.screws + rack.jacks + rack.banks.flatMap { $0 } + [rack.scope].compactMap { $0 }
                for (i,disk) in hardware.enumerated() {
                    if !rack.bounds.contains(disk.rect) || occupied.contains(where: { $0.intersects(disk.rect) }) {
                        issues.insert("obstructed hardware \(info) \(disk.rect.size)")
                    }
                    for other in hardware.dropFirst(i+1) {
                        if hypot(disk.p.x-other.p.x,disk.p.y-other.p.y) < (disk.d+other.d)*0.5 {
                            issues.insert("collision \(info) \(disk.d) vs \(other.d)")
                        }
                    }
                }
                let active = rack.leads.filter { $0.live }
                expectEqual(active.count,index < 0 ? 0 : 1)
                if let lead = active.first {
                    expect(lead.tint == Signal.live,"lit patch")
                    expect(rack.start(lead.a.rect) < rack.start(rack.tiles[index]),"starts before tile")
                    expect(rack.end(lead.b.rect) > rack.end(rack.tiles[index]),"ends after tile")
                }
                for lead in rack.leads {
                    expect(lead.cord(at:0) != lead.cord(at:1),"cable sways")
                    for step in 0..<12 {
                        let cable = lead.seating(Signal.seating(Double(step)/10))
                        if !rack.bounds.contains(cable.b.rect) || occupied.contains(where: { $0.intersects(cable.b.rect) }) {
                            issues.insert("plug \(info)")
                        }
                        let path = cable.cord(at:Double(step)*0.55)
                        let stroke = path.strokedPath(StrokeStyle(lineWidth:lead.gauge*(lead.live ? 1.19 : 1.15)))
                        frames += 1
                        if !rack.bounds.contains(stroke.cgPath.boundingBoxOfPath) { issues.insert("outside \(info)") }
                        for region in occupied where region.intersects(stroke.boundingRect) {
                            if !stroke.intersection(Path(region)).cgPath.isEmpty {
                                issues.insert("crossing \(info), live \(lead.live), \(region.size)")
                            }
                        }
                    }
                }
            }
        }
    }
}
for i in 0...64 {
    let t = Double(i)/8
    let pulses = Lead.pulses(t)
    expect(pulses.count >= 2 && pulses.allSatisfy { $0.lowerBound >= 0 && $0.upperBound <= 1 },"bounded pulses")
    for x in -18...18 {
        expect(abs(Signal.wave(Double(x)/36,t)) < 0.27,"wave inside bezel")
    }
    for k in 0..<3 { expect((0...1).contains(Signal.lamp(t,1,k)),"LED brightness") }
}
expect(Signal.seating(0) == 0 && Signal.seating(0.2) == 0.75 && Signal.seating(0.4) == 1,"plug settles")
expect(Lead.pulses(0.1) != Lead.pulses(0.225),"pulses move at 8 fps")
expect(Signal.wave(0,0) != Signal.wave(0,1),"scope moves")
expect(Signal.lamp(0,0,0) == 1 && Signal.lamp(1/1.55,0,1) > 0.99,"steps advance")
print("Checked \(frames) cable frames", issues.sorted())
expect(issues.isEmpty,"geometry clear")
