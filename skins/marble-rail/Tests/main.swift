import Foundation

func fixture(side: Bool, breadth b: CGFloat, count: Int) -> RailPlan {
    let margin: CGFloat = side ? 3 : 6
    let gap: CGFloat = side ? 6 : 10
    var u: CGFloat = side ? 24 : 12
    var row = [CGRect]()
    for i in 0..<count {
        let extent = (b-2*margin)*[1.4,1,1,1.6,1.2,1,2.4][i%7]
        row.append(side ? CGRect(x:margin,y:u,width:b-6,height:extent) :
                    CGRect(x:u,y:margin,width:extent,height:b-12))
        u += extent+gap
    }
    let fence = u + (side ? 1 : 4)
    if side {
        let button = min(22,(b-19)/2)
        let inset = (b-button*2-5)/2
        return RailPlan(CGSize(width:b,height:fence+12+button+9),side:true,tiles:row,
                        buttons:[inset,inset+button+5].map{ CGRect(x:$0,y:fence+12,width:button,height:button) },
                        pin:CGRect(x:b/2-8.5,y:4,width:17,height:17),
                        divider:CGRect(x:b*0.2,y:fence,width:b*0.6,height:1))
    }
    let button = (b-17)/2
    return RailPlan(CGSize(width:fence+28+button+24,height:b),side:false,tiles:row,
                    buttons:[6,11+button].map{ CGRect(x:fence+28,y:$0,width:button,height:button) },pin:nil,
                    divider:CGRect(x:fence,y:b*0.2,width:1,height:b*0.6))
}

func fits(_ p: CGPoint, _ r: CGFloat, _ plan: RailPlan) -> Bool {
    let circleBox = CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)
    if !CGRect(origin:.zero,size:plan.size).contains(circleBox) { return false }
    for box in plan.blocks where box.intersects(circleBox) {
        let closest = CGPoint(x:max(box.minX,min(p.x,box.maxX)),y:max(box.minY,min(p.y,box.maxY)))
        if p.distance(closest) < r { return false }
    }
    return r > 0
}

for side in [false,true] {
    for b: CGFloat in [44,55,77,96] {
        for count in [1,2,6,17] {
            let plan = fixture(side:side,breadth:b,count:count)
            let label = "\(side) \(b) \(count)"
            var minRadius: CGFloat = 100
            var clear = true
            for route in [plan.run] + plan.tiles.indices.map({plan.loop($0)}) {
                for d in stride(from:0.0,through:route.length,by:0.7) {
                    let p = route.at(d)
                    let r = plan.clearance(p)
                    minRadius = min(minRadius,r)
                    if !fits(p,r,plan) { clear = false }
                }
            }
            expect(clear && minRadius > 0.6, "Clear track \(label) minimum \(minRadius)")
            expect(plan.head.y < plan.foot.y && plan.foot.x == plan.head.x,"Vertical lift")
            let cycle = (plan.pitch+plan.run.length)/plan.speed
            var rising = true, fitsEnd = true, intact = true
            var closest = 100.0
            for j in 0...320 {
                let t = cycle*Double(j)/320
                let balls = (0...plan.count).map{ plan.location($0,t) }
                for (i,ball) in balls.enumerated() {
                    let r = ball.lifting ? plan.clearance(ball.p,limit:plan.liftWidth*0.39) : plan.rollingRadius(ball.p)
                    for other in balls.dropFirst(i+1) {
                        let r2 = other.lifting ? plan.clearance(other.p,limit:plan.liftWidth*0.39) : plan.rollingRadius(other.p)
                        closest = min(closest,ball.p.distance(other.p)-r-r2)
                    }
                }
                if balls.filter({$0.lifting}).count != 1 { rising = false }
                for m in balls where m.lifting {
                    if !fits(m.p,plan.clearance(m.p,limit:plan.liftWidth*0.39),plan) { fitsEnd = false }
                    let seat = CGRect(x:m.p.x-plan.liftWidth*0.43,y:m.p.y,width:plan.liftWidth*0.86,height:plan.liftWidth*0.4)
                    if plan.blocks.contains(where:{$0.intersects(seat)}) { intact = false }
                }
                for i in plan.rack.indices {
                    let m = plan.stock(i,t)
                    if !fits(m.p,m.r,plan) { fitsEnd = false }
                }
            }
            expect(closest > 0,"Spacing \(label) minimum edge to edge \(closest)")
            expect(fitsEnd && intact,"Lift, rack and controls \(label)")
            expect(rising,"Exactly one lift passenger")
            let transition = plan.pitch*0.61/plan.speed
            expect(plan.location(0,transition-0.001).p.distance(plan.location(0,transition+0.001).p) < 0.1,"Transfer to rails")
            expect(plan.location(0,0).p.distance(plan.location(0,cycle).p) < 0.001,"Closed circuit")
            for i in plan.tiles.indices {
                let loop = plan.loop(i)
                let pivot = plan.point(plan.stops[plan.switchStop(i)],plan.breadth*0.16)
                expect(fits(pivot,plan.clearance(pivot,limit:6)*0.90,plan),"Switch pivot stays clear")
                expect(loop.at(0) == loop.at(loop.length),"Loop back to flap")
                let rect = loop.path.boundingRect
                expect(rect.contains(plan.tiles[i]),"Loop surrounds whole tile")
                expect(plan.tiles.filter{rect.intersects($0)}.count == 1,"Only one tile")
            }
        }
    }
}
let clock = SwitchClock()
expect(clock.age(40,1) == 0 && clock.age(43,1) == 3 && clock.age(44,2) == 0,"Hover starts and switches")
for length in [162.0,320,698,1000] {
    let start = SwitchPhase(age:0,length:length)
    let launched = SwitchPhase(age:0.5,length:length)
    let finish = SwitchPhase(age:14,length:length)
    expect(start.open < launched.open && launched.open == 1,"Flap opens")
    expect(start.distance == 0 && launched.distance > 0 && abs(finish.distance-length)<0.01,"One lap")
    expect(SwitchPhase(age:80,length:length).distance == finish.distance,"Comes to rest")
}
func luminance(_ hex: Int) -> Double {
    func component(_ shift: Int) -> Double {
        let n = (hex >> shift) & 255
        let s = Double(n)/255.0
        return s <= 0.04045 ? s/12.92 : pow((s+0.055)/1.055,2.4)
    }
    return 0.2126*component(16)+0.7152*component(8)+0.0722*component(0)
}
for wood in [0xFFE4B2,0xE2AC65,0x78DECD,0x8DE6D5] {
    for text in [0x25190F,0x523621] {
        let contrast = (luminance(wood)+0.05)/(luminance(text)+0.05)
        expect(contrast >= 4.5,"Contrast \(contrast)")
    }
}
