import Foundation
import SwiftUI

func layout(side: Bool, breadth: CGFloat, lengths: [CGFloat]) -> Garden {
    let gap: CGFloat = side ? 6 : 10
    var position: CGFloat = side ? 24 : 12
    let tiles = lengths.map { length -> CGRect in
        defer { position += gap + length }
        if side { return CGRect(x:3,y:position,width:breadth-6,height:length) }
        return CGRect(x:position,y:6,width:length,height:breadth-12)
    }
    if side {
        let tool = min(21,(breadth-10)/2)
        let tools = [CGRect(x:breadth/2-8,y:4,width:16,height:16),
                     CGRect(x:breadth/2-tool-2,y:position+10,width:tool,height:tool),
                     CGRect(x:breadth/2+2,y:position+10,width:tool,height:tool)]
        return Garden(size:CGSize(width:breadth,height:position+tool+18),side:true,tiles:tiles,controls:tools,
                      divider:CGRect(x:12,y:position,width:breadth-24,height:1))
    }
    let tools = [CGRect(x:position+30,y:4,width:breadth/2-6,height:breadth/2-6),
                 CGRect(x:position+30,y:breadth/2+2,width:breadth/2-6,height:breadth/2-6)]
    return Garden(size:CGSize(width:position+42+breadth/2,height:breadth),side:false,tiles:tiles,controls:tools,
                  divider:CGRect(x:position+4,y:9,width:1,height:breadth-18))
}

func verify(_ garden:Garden, _ context:String, expectMotion:Bool = true) {
    let protected = garden.tiles + garden.controls + [garden.divider].compactMap { $0 }
    func check(_ box:CGRect,_ name:String) {
        expect(garden.bed.contains(box),"\(name) inside frame \(context)")
        expect(!protected.contains { $0.intersects(box) },"\(name) avoids widgets, controls and separator \(context)")
    }
    if expectMotion && !garden.tiles.isEmpty {
        expect(!garden.routes.isEmpty,"Falling petals \(context)")
    }
    for route in garden.routes {
        check(route.bounds,"Full petal path")
        expect(route.radius >= 3 && route.distance >= 8,"Petal size and travel")
        expect(!garden.shoots.contains { $0.bounds.intersects(route.bounds) },"Petal avoids flowers")
        for phase in 0...1 {
            for frame in 8...61 {
                guard let p = Drift(time:Double(frame)/8,origin:route.origin,distance:route.distance,
                                    phase:phase,sway:route.sway) else { continue }
                let r = route.radius
                let petal = CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)
                expect(route.bounds.contains(petal),"Rotating petal stays in lane")
            }
        }
    }
    for (i,tile) in garden.tiles.enumerated() where expectMotion {
        let near = garden.shoots.filter { flower in
            flower.active(i) && flower.bounds.intersects(tile.insetBy(dx:-5,dy:-5))
        }
        expect(!near.isEmpty,"Nearby bloom for tile \(i) \(context)")
    }
    for (i,flower) in garden.shoots.enumerated() {
        expect(!flower.active(nil),"Idle buds closed")
        check(flower.bounds,"Bud and fully open flower")
        expect(flower.bounds.width >= 6 && flower.bounds.height >= 4.45,"Flower size")
        expect(!garden.shoots.prefix(i).contains { $0.bounds.intersects(flower.bounds) },"Separate flowers")
    }
}

for side in [false,true] {
    for breadth: CGFloat in [32,38,44,55,67,77,96] {
        for lengths: [CGFloat] in [[],[22],[47],[155],[26,26,26],[47,47,47,47],[196,274,63,274,353,71], Array(repeating:35,count:35)] {
            let garden = layout(side:side,breadth:breadth,lengths:lengths)
            verify(garden,"side \(side) breadth \(breadth) tiles \(lengths.count)")
        }
    }
}

// Include the unequal gaps of the layout preview, especially around the gauge.
let vertical = Garden(size:CGSize(width:77,height:575),side:true,
    tiles:[(24,98),(128,69),(202,53),(260,107),(371,82),(458,69)].map {
        CGRect(x:3,y:$0.0,width:71,height:$0.1)
    }, controls:[CGRect(x:30,y:4,width:16,height:16),CGRect(x:14,y:545,width:22,height:22),
                 CGRect(x:41,y:545,width:22,height:22)],divider:CGRect(x:15,y:534,width:46,height:1))
let horizontal = Garden(size:CGSize(width:1388,height:77),side:false,
    tiles:[(12,196),(218,273),(501,64),(575,274),(859,353),(1221,71)].map {
        CGRect(x:$0.0,y:6,width:$0.1,height:65)
    }, controls:[CGRect(x:1334,y:6,width:30,height:30),CGRect(x:1334,y:41,width:30,height:30)],
    divider:CGRect(x:1306,y:15,width:1,height:46))
for garden in [vertical,horizontal] {
    verify(garden,"preview")
    for i in garden.tiles.indices {
        let open = garden.shoots.filter { $0.active(i) }
        expect(open.contains { $0.blush } && open.contains { !$0.blush },"Coral and blush")
        expect(open.contains { min($0.bounds.width,$0.bounds.height) >= 20 },"Large end bloom")
        expect(open.count < garden.shoots.count,"Distant buds remain closed")
    }
}
let tight = Garden(size:CGSize(width:45,height:117),side:true,
                   tiles:[CGRect(x:1,y:0,width:43,height:50),CGRect(x:1,y:51,width:43,height:55)],
                   controls:[CGRect(x:3,y:107,width:39,height:10)],divider:nil)
verify(tight,"no free strips",expectMotion:false)
expect(tight.routes.isEmpty && tight.shoots.isEmpty,"Skip decoration when there is no room")

expect(Bloom.open < 0.6 && Bloom.close > 3*Bloom.open,"Quick opening and slow closing")
expect(Bloom.unfolding(0) == 0 && Bloom.unfolding(1) == 1,"Bud to rose")
for frame in 1...100 {
    expect(Bloom.unfolding(CGFloat(frame)/100) >= Bloom.unfolding(CGFloat(frame-1)/100),"Continuous opening")
}
for phase in 0...1 {
    var previous: CGFloat = 0
    var count = 0
    for frame in 0..<144 {
        let t = Double(frame)/8
        if let p = Drift(time:t,origin:pt(20,18),distance:45,phase:phase) {
            count += 1
            expect(p.y > previous && p.y <= 63,"Falling down")
            expect(p.alpha > 0 && p.alpha <= 1,"Opacity in range")
            expect(abs(p.x-20) <= 12,"Limited sway")
            previous = p.y
        }
    }
    expect((38...39).contains(count),"One fall every 18 seconds")
}
func rgb(_ c:Color) -> [Double] {
    let value = c.resolve(in:EnvironmentValues())
    return [Double(value.red),Double(value.green),Double(value.blue)]
}
func light(_ rgb:[Double]) -> Double {
    zip(rgb,[0.2126,0.7152,0.0722]).reduce(0.0) { sum,pair in
        let (v,weight) = pair
        return sum+weight*(v < 0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4))
    }
}
// Even the darkest trellis shadow under the translucent pressed plate.
for (wash,alpha) in [(0xFFFEF0,0.71),(0xFFDDC9,0.78),(0xFFB7A0,0.78)] {
    let surface = zip(rgb(ink(0x96643F)),rgb(ink(wash))).map { $0*(1-alpha)+$1*alpha }
    for foreground in [0x092B1D,0x133521] {
        let ratio = (light(surface)+0.05)/(light(rgb(ink(foreground)))+0.05)
        print("Contrast",ratio)
        expect(ratio >= 4.5,"Contrast over trellis")
    }
}
