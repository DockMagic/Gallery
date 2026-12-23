import SwiftUI

// Sample frame dimensions and conservative content bounds from the layout previews.
let horizontal = Loom(size:CGSize(width:1388,height:77),side:false,tiles:[
    CGRect(x:12,y:6,width:196,height:65),CGRect(x:218,y:6,width:273,height:65),
    CGRect(x:501,y:6,width:63,height:65),CGRect(x:574,y:6,width:274,height:65),
    CGRect(x:858,y:6,width:353,height:65),CGRect(x:1221,y:6,width:71,height:65)
],controls:[CGRect(x:1334,y:6,width:30,height:30),CGRect(x:1334,y:41,width:30,height:30)])
let vertical = Loom(size:CGSize(width:77,height:576),side:true,tiles:[
    CGRect(x:3,y:24,width:71,height:98),CGRect(x:3,y:128,width:71,height:69),
    CGRect(x:3,y:202,width:71,height:53),CGRect(x:3,y:260,width:71,height:107),
    CGRect(x:3,y:371,width:71,height:82),CGRect(x:3,y:458,width:71,height:69)
],controls:[CGRect(x:30,y:4,width:16,height:16),CGRect(x:15,y:545,width:22,height:22),CGRect(x:41,y:545,width:22,height:22)])

func cornerDistance(_ seed:Seed, from target:CGPoint) -> Double {
    let x = Double(target.x-seed.point.x)
    let y = Double(target.y-seed.point.y)
    let u = x*cos(seed.angle)+y*sin(seed.angle)
    let v = y*cos(seed.angle)-x*sin(seed.angle)
    return hypot(max(0,abs(u)-seed.size.width/2),max(0,abs(v)-seed.size.height/2))
}
for loom in [horizontal,vertical] {
    let seeds = loom.seeds()
    let ring = loom.tiles[2]
    let center = loom.point(ring.midX,ring.midY)
    let radius = loom.side ? 20.0 : 24.0
    let distance = (seeds.map { cornerDistance($0,from:center) }.min() ?? 0) - radius
    print("Beads, ring margin",seeds.count,distance)
    expect(distance >= 8,"space around ring")
    let text = loom.side ? CGRect(x:17,y:146,width:43,height:33) : CGRect(x:224.5,y:24,width:252,height:29)
    let gap = seeds.map { s -> Double in
        let x = max(0,abs(s.point.x-text.midX) - text.width/2 - s.size.width/2)
        let y = max(0,abs(s.point.y-text.midY) - text.height/2 - s.size.height/2)
        return hypot(x,y)
    }.min() ?? 0
    print("Text margin",gap)
    expect(gap >= (loom.side ? 8.0 : 5.0),"label margins")
    for hole in loom.openings {
        let row = loom.stitches(hole,seeds:seeds)
        expect(!row.isEmpty,"border")
        for press in [false,true] {
            let wave = Pulse(pressed:press)
            var changed = 0, glinted = 0, settled = 0
            for stitch in row {
                let start = wave.arrival(phase:stitch.phase,lane:stitch.lane)
                if let c = wave.change(stitch,at:start+wave.tail*0.25) {
                    if c.hue != stitch.seed.glass && c.intensity > 0.99 { changed += 1 }
                    if c.glint != nil { glinted += 1 }
                }
                if wave.change(stitch,at:wave.duration) == nil { settled += 1 }
            }
            expectEqual(changed,row.count)
            expectEqual(glinted,row.count)
            expectEqual(settled,row.count)
            let mid = row.filter { wave.change($0,at:wave.duration*0.47) != nil }
            expect(!mid.isEmpty, "preview")
        }
    }
}
for side in [false,true] {
    for width in [44.0,56,69,77,94,115] {
        let len = width*0.68
        let gap = side ? 4.0 : 10.0
        let total = len*2 + gap + 60
        let boxes = [20.0,20+len+gap].map { a in
            side ? CGRect(x:3,y:a,width:width-6,height:len) : CGRect(x:a,y:6,width:len,height:width-12)
        }
        let loom = Loom(size:side ? CGSize(width:width,height:total) : CGSize(width:total,height:width),side:side,tiles:boxes,controls:[])
        let p = loom.point(20+len+gap/2,width/2)
        let seeds = loom.seeds()
        expect(seeds.contains{hypot($0.point.x-p.x,$0.point.y-p.y) < 5},"woven joint at \(width) side \(side)")
        expect(seeds.allSatisfy { $0.point.x-$0.size.width/2 >= 0 && $0.point.y-$0.size.height/2 >= 0 && $0.point.x+$0.size.width/2 <= loom.size.width && $0.point.y+$0.size.height/2 <= loom.size.height },"inside")
    }
}
for side in [true,false] {
    let loom = Loom(size:side ? CGSize(width:77,height:410) : CGSize(width:410,height:77),side:side,tiles:[side ? CGRect(x:3,y:25,width:71,height:355) : CGRect(x:12,y:6,width:325,height:65)],controls:[])
    let row = loom.stitches(loom.openings[0],seeds:loom.seeds())
    for down in [false,true] {
        let p = Pulse(pressed:down)
        let instants = row.map { p.arrival(phase:$0.phase,lane:$0.lane) }
        let lanes = Set(row.map { $0.lane })
        expectEqual(lanes.count,3)
        expectEqual(instants.min() ?? 1, 0.0)
        for i in 1..<Int(p.lap*30) {
            let lit = row.filter { (p.change($0,at:Double(i)/30)?.intensity ?? 0) > 0 }
            expect(!lit.isEmpty,"no pause during lap")
        }
        expect(row.allSatisfy { p.change($0,at:p.duration+0.01) == nil },"restored")
    }
}
