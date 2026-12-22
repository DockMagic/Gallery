import SwiftUI

let target = CGRect(x: 175,y: 175,width: 90,height: 90)
let transition = Current(target: target, began: 1)
expect(transition.active(at: 1).isEmpty, "Starts unsplit")
expect(abs((transition.active(at: 1.825).first?.1 ?? 0) - 0.5) < 0.001, "Halfway through the turn")
let split = transition.active(at: 3)
expect(split.count == 1 && split[0].1 == 1, "Fully divided")
let leaving = Current(weights: split, target: nil, began: 5)
expect(leaving.active(at: 6.7).isEmpty, "Returns to the original course")
let next = Current(weights: transition.active(at: 1.7), target: .zero, began: 1.7)
expect(next.active(at: 1.7).first?.1 == transition.active(at: 1.7).first?.1, "No jump between tiles")

for side in [false,true] {
    let ocean = Lagoon(size:side ? CGSize(width:77,height:670) : CGSize(width:670,height:77),
                       side:side,pin:nil,obstacles:[])
    for lane in [-1.0,1.0] {
        func at(_ p: Double,_ active: Bool) -> CGFloat {
            ocean.channel(p,lane:lane,phase:0,currents: active ? split : [])
        }
        expect(at(80,true) == at(80,false) && at(355,true) == at(355,false), "Same path before and after")
        expect((at(215,true)-at(215,false))*lane > 0, "Each lane turns outward")
        expect(abs(at(215,true) - 38.5) >= 24,"Clear route along the edge")
    }
    let garden = ocean.gardens([target, target.offsetBy(dx:98,dy:98)])
    expect(garden.allSatisfy { ocean.sway($0, [], 1) == 0 }, "Still reef at rest")
    expect(garden.contains { abs(ocean.sway($0,split,1)-ocean.sway($0,split,2)) > 0.01 }, "Local coral sways")
    expect(garden.contains { ocean.sway($0,split,2) == 0 }, "Distant branches stay still")

    // Follow a complete round trip on a full-size Dock, including both turns.
    var reversed = false
    var facingFront = false
    var separated = false
    var regathered = false
    var smooth = true
    var previous: [Swimmer] = []
    for tick in 0...740 {
        let fish = ocean.swimmers(split,Double(tick)/8)
        let along = fish.map { side ? $0.center.y : $0.center.x }
        let across = fish.map { side ? $0.center.x : $0.center.y }
        if fish.contains(where: { $0.turn < -0.95 }) { reversed = true }
        if fish.contains(where: { abs($0.turn) < 0.12 }) { facingFront = true }
        if across.min()! < 12 && across.max()! > 65 { separated = true }
        if separated && across.max()! < 16 && along.min()! > 339 {
            regathered = true
        }
        for (a,b) in zip(fish,previous) {
            if hypot(a.center.x-b.center.x,a.center.y-b.center.y) > 3 || abs(a.turn-b.turn) > 0.16 {
                smooth = false
            }
        }
        previous = fish
    }
    expect(reversed && facingFront && smooth,"Easy turns without a jump")
    expect(separated && regathered,"The same school divides and rejoins")

    for depth in [40.0,55,77,106] {
        for length in [58.0,99,144,277,534,1306,1800] {
            let u = depth/77
            let extent = (length+90)*u
            let size = side ? CGSize(width:depth,height:extent) : CGSize(width:extent,height:depth)
            let pin = CGRect(x:depth/2-9*u,y:2*u,width:18*u,height:18*u)
            let stop = (length + (side ? 20 : 0))*u
            let divider = side ? CGRect(x:0,y:stop,width:depth,height:1) : CGRect(x:stop,y:0,width:1,height:depth)
            let add = side ? CGRect(x:12*u,y:stop+10*u,width:22*u,height:22*u) :
                CGRect(x:stop+18*u,y:4*u,width:30*u,height:30*u)
            let gear = side ? add.offsetBy(dx:28*u,dy:0) : add.offsetBy(dx:0,dy:37*u)
            let controls = [divider,add,gear]
            let sea = Lagoon(size:size,side:side,pin:side ? pin : nil,obstacles:controls)
            let count = max(1,Int(length/85))
            let step = (sea.end-sea.start)/Double(count)
            var tiles: [CGRect] = []
            for j in 0..<count {
                let a = sea.start+CGFloat(j)*step+3*u
                let r = CGRect(x:a,y:5*u,width:step-6*u,height:depth-10*u)
                tiles.append(side ? CGRect(x:r.minY,y:r.minX,width:r.height,height:r.width) : r)
            }
            let coral = sea.gardens(tiles)
            let label = "at depth \(depth) length \(length) side \(side)"
            expect(coral.count >= count+1,"Marine life at both ends \(label)")
            var fitted = true
            for p in coral {
                // Allow for the tips at maximum sway, rounded strokes and the ledge.
                let dx = 0.58*p.breadth
                let size = p.size
                let box = CGRect(x:p.root.x-dx,y:p.root.y-size,width:2*dx,height:(side ? 1.23 : 1.11)*size)
                if !sea.bounds.contains(box) || controls.contains(where:{ $0.intersects(box) }) ||
                    (side && box.intersects(pin)) { fitted = false }
            }
            expect(fitted,"Fitted coral clear of controls \(label)")
            var inside = true
            var together = true
            let hover: [(CGRect,CGFloat)] = [(tiles[count/2], CGFloat(1))]
            for tick in 0...140 {
                let fish = sea.swimmers(tick % 2 == 0 ? hover : [],Double(tick)*0.79)
                let centers = fish.map { side ? $0.center.y : $0.center.x }
                together = together && (2...6).contains(fish.count) && centers.max()! - centers.min()! < 173*u
                for f in fish {
                    let a = side ? f.center.y : f.center.x
                    let b = side ? f.center.x : f.center.y
                    let angle = side ? .pi/2-f.heading : f.heading
                    let across = f.length*(0.22+0.62*abs(sin(angle)))
                    inside = inside && a-f.length*0.66 >= sea.start && a+f.length*0.66 <= sea.end
                        && min(b,depth-b) >= across
                }
            }
            expect(inside,"Whole fish inside clear water \(label)")
            expect(together,"One compact school on every length \(label)")
        }
    }
}

func luminance(_ hex:Int, behindText:Bool = false) -> Double {
    let components = [16,8,0].map { shift -> Double in
        let under = Double(hex >> shift & 255)
        let deep = Double(Lagoon.deepWater >> shift & 255)
        let glass = deep*Lagoon.glassOpacity + under*(1-Lagoon.glassOpacity)
        // Sample a sunbeam and a silver body as it crosses the centre of the plate.
        let ray = 0.16
        let water = glass*(1-ray)+255*ray
        let bright = water*(1-Lagoon.crossingOpacity)+255*Lagoon.crossingOpacity
        let v = (behindText ? bright : under)/255
        return v <= 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)
    }
    return components[0]*0.2126 + components[1]*0.7152 + components[2]*0.0722
}
let lightest = [0x53ffed,0x00dfd5,0x00c1c4,0x00abbd,0x0078a0].map { luminance($0,behindText:true) }.max()!
for color in [0xffffff,0xf5ffff] {
    let contrast = (luminance(color)+0.05)/(lightest+0.05)
    print("Sampled label contrast",contrast)
    expect(contrast >= 4.5,"Legible label")
}
