import SwiftUI

func sampleField(_ side: Bool, _ breadth: CGFloat, _ count: Int) -> (Meadow,[CGRect]) {
    let b = breadth
    var start: CGFloat = side ? 18 : 8
    var slots: [CGRect] = []
    for i in 0..<count {
        let length = b * [0.88,1.6,2.4,1.1][i%4]
        let slot = side ? CGRect(x:2,y:start,width:b-4,height:length)
                        : CGRect(x:start,y:4,width:length,height:b-8)
        slots.append(slot)
        start += length + (side ? 3 : 6)
    }
    let divider = side ? CGRect(x:5,y:start+2,width:b-10,height:1)
                       : CGRect(x:start+2,y:5,width:1,height:b-10)
    let pin = side ? CGRect(x:b/2-6,y:2,width:12,height:12) : nil
    let button = min(18,0.38*b)
    let add = side ? CGRect(x:b/2-button-2,y:start+9,width:button,height:button)
                   : CGRect(x:start+19,y:1,width:button,height:button)
    let gear = add.offsetBy(dx:side ? button+4 : 0,dy:side ? 0 : button+2)
    let size = side ? CGSize(width:b,height:gear.maxY+6) : CGSize(width:gear.maxX+12,height:b)
    return (Meadow(size:size,side:side,tiles:slots,pin:pin,divider:divider,add:add,settings:gear),slots)
}

var cases = 0
for side in [true,false] {
    for b: CGFloat in [32,36,40,48,55,64,84] {
        for count in [1,2,3,6,12,24] {
            let (scene,slots) = sampleField(side,b,count)
            cases += 1
            let bounds = CGRect(origin:.zero,size:scene.size)
            let label = "side \(side), width \(b), \(count) tiles"
            expect((1...5).contains(scene.flowers.count),"Flower count at \(label)")
            expect(scene.moon != nil,"Crescent at \(label)")
            if let m = scene.moon {
                expect(bounds.contains(m) && !scene.controls.contains(where:{$0.intersects(m)}),"Clear moon, \(label)")
            }
            for (i,f) in scene.flowers.enumerated() {
                let rx = f.radius*1.13 + 0.5
                let ry = f.radius*1.04 + 0.5
                let box = CGRect(x:f.center.x-rx,y:f.center.y-ry,width:2*rx,height:2*ry)
                expect(bounds.contains(box),"Whole head during sway, \(label)")
                expect(!scene.controls.contains(where:{$0.intersects(box)}),"Clear controls, \(label)")
                expect(f.root.y > f.center.y,"Upright stem")
                expect(slots.contains(where:{scene.nearest(to:$0) == i}),"Reachable flower, \(label)")
            }
        }
    }
}
print("Checked \(cases) layouts")
expectEqual(SeedFlight(age:0).travel,0)
expectEqual(SeedFlight(age:1).opacity,1)
expectEqual(SeedFlight(age:6.4).opacity,0)
expectEqual(SeedFlight(age:3.6).growth,0)
expect(abs(SeedFlight(age:6).growth-0.5)<0.0001,"Half regrown")
expectEqual(SeedFlight(age:8.4).growth,1)
var last = SeedFlight(age:0)
for i in 1...100 {
    let next = SeedFlight(age:Double(i)/10)
    expect(next.travel >= last.travel && next.growth >= last.growth,"Continuous forward progress")
    expect((0...1).contains(next.opacity),"Valid alpha")
    last = next
}
for side in [false,true] {
    let origin = CGPoint(x:side ? 15 : 120,y:side ? 120 : 20)
    let flight = SeedFlight(age:2.1)
    let cloud = (0..<8).map{flight.location(from:origin,radius:12,index:$0,side:side,phase:0)}
    for (i,p) in cloud.enumerated() {
        expect(hypot(p.x-origin.x,p.y-origin.y)>7,"Seed left core")
        for q in cloud.prefix(i) {
            expect(hypot(p.x-q.x,p.y-q.y)>9,"Separated seeds")
        }
    }
}

func luminance(_ rgb:Int) -> Double {
    let c = Color.dusk(rgb).resolve(in:EnvironmentValues())
    return 0.2126*Double(c.linearRed)+0.7152*Double(c.linearGreen)+0.0722*Double(c.linearBlue)
}
for (ink,alpha) in [(0x061F42,0.48),(0x0D3259,0.53),(0x071934,0.68)] {
    let bg = 0xE5B6BC
    let l = (0...2).reduce(0.0) { total,k in
        let v = Double((ink>>(k*8)) & 255)
        let w = Double((bg>>(k*8)) & 255)
        let channel = (v*alpha+w*(1-alpha))/255
        return total + [0.0722,0.7152,0.2126][k]*pow((channel+0.055)/1.055,2.4)
    }
    let contrast = (luminance(0xFFFFFF)+0.05)/(l+0.05)
    print("White over plated horizon \(contrast)")
    expect(contrast>=4.5,"Readable white on brightest sky stop")
}
