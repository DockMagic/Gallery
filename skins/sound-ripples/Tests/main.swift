import SwiftUI

func phase(_ t: Double, _ age: Double = 2) -> Phase {
    Phase(time: t, age: age, focus: 0, previous: nil)
}

for k in 0..<5 {
    let t = Double(k)*30
    expectEqual(phase(t).mode, k%4, "mode at half minute")
    expectEqual(phase(t+22).mix, 0, "hold")
    expectEqual(phase(t+26).mix, 0.5, "midway")
    expect(phase(t+29.99).mix > 0.999, "settles")
    let r = CGRect(x: 4, y: 8, width: 72, height: 70)
    for j in 0..<20 {
        let a = Double(j)*0.31
        let p = phase(t+29.999).figure(a,in:r)
        let q = phase(t+30).figure(a,in:r)
        expect(hypot(p.x-q.x,p.y-q.y) < 0.001, "continuous at switch")
    }
}
expectEqual(phase(0,0).scatter, 0, "no jump on entry")
expectEqual(phase(0,0.33).scatter, 1, "dispersed")
expectEqual(phase(0,1.1).gather, 1, "ring assembled")
expectEqual(phase(0,1.1).scatter, 0, "ring stops")
expectEqual(phase(5), phase(6), "idle frame can be reused")

func luminance(_ color: Color) -> Double {
    let c = color.resolve(in: EnvironmentValues())
    return 0.2126*Double(c.linearRed) + 0.7152*Double(c.linearGreen) + 0.0722*Double(c.linearBlue)
}
for color in [Plate.ink, Plate.label] {
    let ratio = (luminance(Color(white: 0.57))+0.05)/(luminance(color)+0.05)
    print("Contrast on shaded silver",ratio)
    expect(ratio >= 4.5, "legible")
}

func sampleMap(_ bottom: Bool, _ n: Int, _ depth: Double) -> LayoutMap {
    var tiles = [CGRect]()
    var x: Double = bottom ? 12 : 24
    let pad: Double = bottom ? 6 : 3
    for i in 0..<n {
        let w = (depth-2*pad) * Double(1+i%(bottom ? 4 : 2))
        tiles.append(bottom ? CGRect(x:x,y:pad,width:w,height:depth-2*pad)
                            : CGRect(x:pad,y:x,width:depth-2*pad,height:w))
        x += w + (bottom ? 10 : 5)
    }
    let size = bottom ? CGSize(width:x+82,height:depth) : CGSize(width:depth,height:x+42)
    let sep = bottom ? CGRect(x:x,y:10,width:1,height:depth-20) : CGRect(x:10,y:x,width:depth-20,height:1)
    let pin = bottom ? nil : CGRect(x:depth/2-8,y:4,width:16,height:16)
    let w = (depth-6)*0.32
    let add = bottom ? CGRect(x:x+26,y:4,width:w,height:w) : CGRect(x:depth/2-w-2,y:x+9,width:w,height:w)
    let gear = bottom ? add.offsetBy(dx:0,dy:w+3) : add.offsetBy(dx:w+4,dy:0)
    let map = LayoutMap(size:size,bottom:bottom,tiles:tiles,pin:pin,separator:sep,add:add,gear:gear)
    let occupied = tiles + [sep, add, gear, pin].compactMap { $0 }
    let bounds = CGRect(origin:.zero,size:size)
    let zones = map.channels.map(\.rect)
    expect(zones.allSatisfy { r in bounds.contains(r) && !occupied.contains { $0.intersects(r) } }, "protected frames")
    expect(map.figures.contains { bottom ? $0.bounds.minX > sep.maxX : $0.bounds.minY > sep.maxY }, "figures at control end survive resizing")
    if n > 0 {
        expect(map.channels.count == n*3+1, "all four sides")
    }
    return map
}

for bottom in [true,false] {
    for n in [0,1,6,15] {
        for depth in [48.0,77,96] {
            let map = sampleMap(bottom,n,depth)
            for t in [0.0,26,30,56,60,86,90,116] {
                let step = Phase(time:t,age:t==26 ? 0.33 : 2,focus:0,previous:nil)
                var total = 0
                var escaped = 0
                for band in map.channels {
                    var dust = Sand()
                    dust.trace(band,map:map,phase:step)
                    for p in dust.iron+dust.fines {
                        total += 1
                        if !band.rect.insetBy(dx:-0.001,dy:-0.001).contains(p) { escaped += 1 }
                    }
                }
                for r in map.figures {
                    var dust = Sand()
                    dust.resonate(in:r,phase:step)
                    for p in dust.iron+dust.fines {
                        total += 1
                        if !r.bounds.insetBy(dx:-0.001,dy:-0.001).contains(p) || r.center?.intersects(p) == true { escaped += 1 }
                    }
                }
                expectEqual(escaped, 0, "grains within assigned space")
                if n == 6 && depth == 77 && t == 0 {
                    print(bottom ? "Bottom" : "Side",total,"grains")
                    expect(total > 2000, "thousands")
                }
            }
        }
    }
}

let map = sampleMap(true, 3, 77)
func points(_ i: Int, _ frame: Phase) -> [CGRect] {
    var s = Sand()
    s.trace(map.channels[i],map:map,phase:frame)
    return s.iron+s.fines
}
let idle = Phase(time: 0,age: 2,focus: nil,previous: nil)
let departure = Phase(time: 0,age: 2,focus: nil,previous: 0)
expect(points(0,idle) == points(0,departure), "returns home")
expect(points(3,idle) == points(3,phase(0,0.33)), "scatter stays local")
for i in [0,1,2,5] {
    let band = map.channels[i]
    let tile = map.tiles[0]
    // Compare the central part of each run with the two crests.
    // At the corners they converge into the return arc.
    func distribution(_ f: Phase) -> [Double] {
        let rail = band.alongX
        let d = min(band.breadth, rail ? 7 : 11)
        return points(i,f).compactMap { r in
            let delta = rail ? r.midX-tile.midX : r.midY-tile.midY
            guard abs(delta) < band.length*0.19 else { return nil }
            let inset = rail ? abs(r.midY-tile.midY)-tile.height/2 : abs(r.midX-tile.midX)-tile.width/2
            return (inset-2)/(d-2)
        }
    }
    let settled = distribution(phase(0))
    let scattered = distribution(phase(0,0.33))
    let inner = settled.filter { $0 < 0.36 }.count
    let outer = settled.filter { $0 > 0.64 }.count
    print("Inner and outer crests", inner, outer, "of", settled.count)
    expect(inner > settled.count/4 && outer > settled.count/3, "sand in both rings")
    expect(Double(inner+outer) > 0.9*Double(settled.count), "silver between rings")
    expect(scattered.filter { $0 < 0 }.count > scattered.count/12, "grains scatter out of formation")
    expect(points(i,phase(0)).allSatisfy { !$0.intersects(tile.insetBy(dx:-2,dy:-2)) }, "ring leaves clear space")

}

for mode in 0..<4 {
    for r in [CGRect(x:-10,y:-15,width:20,height:30), CGRect(x:-55,y:-30,width:110,height:60)] {
        let step = phase(Double(mode)*30+26)
        for j in 0..<30 {
            let a = Double(j)*0.19
            let p = step.figure(a,in:r)
            let q = step.figure(r.width > r.height ? .pi-a : -a,in:r)
            let z = step.figure(r.width > r.height ? -a : .pi-a,in:r)
            expect(abs(p.x+q.x)+abs(p.y-q.y)+abs(p.x-z.x)+abs(p.y+z.y)<0.0001,"mirror axes during migration")
        }
    }
}

for bottom in [true,false] {
    let layout = sampleMap(bottom,6,77)
    for band in layout.channels {
        var settled = Sand()
        settled.trace(band,map:layout,phase:idle)
        let grains = settled.iron + settled.fines
        if band.alongX == bottom {
            let nodes = grains.map { band.alongX ? $0.midY : $0.midX }
            let amplitude = (nodes.max() ?? 0) - (nodes.min() ?? 0)
            expect(amplitude > band.breadth*0.5, "waves span the free margin")
        } else {
            expect(!grains.isEmpty, "gap has a figure")
            let envelope = grains.reduce(CGRect.null) { $0.union($1) }
            let fraction = (band.alongX ? envelope.width : envelope.height)/band.length
            expect(fraction > 0.94 && fraction <= 1.001, "nodes run across the full gap")
        }
    }
}

for bottom in [true,false] {
    let layout = sampleMap(bottom,6,77)
    let end = layout.figures.last!
    for mode in 0..<4 {
        var s = Sand()
        let t = 30.0*Double(mode)
        s.resonate(in:end, phase:phase(t))
        let envelope = s.iron.reduce(CGRect.null) { $0.union($1) }
        print("End span",mode,envelope.size,"count",s.iron.count+s.fines.count)
        expect(envelope.width > 0.7*end.bounds.width && envelope.height > 0.7*end.bounds.height, "full-size figure")
        var travel = 0.0
        for j in 0..<100 {
            let a = Double(j)*0.06283185
            let p = end.node(a,branch:1,phase:phase(t)).0
            let q = end.node(a,branch:1,phase:phase(t+30)).0
            travel += hypot(p.x-q.x,p.y-q.y)
        }
        print("Average travel",travel/100)
        expect(travel > 100, "mode migration visible")
    }
    for i in layout.tiles.indices {
        let tile = layout.tiles[i]
        for b in layout.channels where i == b.low || i == b.high {
            var s = Sand()
            s.trace(b,map:layout,phase:Phase(time:0,age:2,focus:i,previous:nil))
            let margin = bottom ? 2.0 : 0.67
            expect((s.iron+s.fines).allSatisfy { !$0.intersects(tile.insetBy(dx:-margin,dy:-margin)) }, "clear hover margin")
            expect(Double(s.iron.count) > b.length*2, "dense visible crests")
        }
    }
}

// The nodal lines retain both mirror axes through all four migrations.
let centered = Field(bounds:CGRect(x:0,y:0,width:80,height:76), center:CGRect(x:25,y:4,width:30,height:68))
for mode in 0..<4 {
    let state = phase(26+30*Double(mode))
    for j in 0...24 {
        let a = Double(j)*0.13
        let p = centered.node(a,branch:1,phase:state).0
        let q = centered.node(-a,branch:1,phase:state).0
        let z = centered.node(.pi-a,branch:1,phase:state).0
        expect(abs(p.x+q.x-80)+abs(p.y-q.y)+abs(p.x-z.x)+abs(p.y+z.y-76)<0.0001, "symmetric end field")
    }
}

for t in [0.0, 30, 60, 90, 120, 30000] {
    let hold = Phase.schedule(at:t)
    let shift = Phase.schedule(at:t+22)
    expect(!hold.moving && hold.delay == 22, "sleep the entire rest interval")
    expect(shift.moving && shift.delay == 8, "animate only during the change")
    expectEqual(Phase.schedule(at:t+27.25).delay,2.75,"resume mid-transition")
    let f = phase(t+26)
    for j in 0..<60 {
        let angle = Double(j)*0.12
        let p = f.reliefNode(angle,branch:1)
        let q = f.reliefNode(-angle,branch:1)
        expect(hypot(p.x,p.y) <= 1.0001 && abs(p.x+q.x)+abs(p.y-q.y)<0.0001,"etched figure fits and mirrors")
    }
}
expect(phase(0,0.1).ripple < phase(0,0.55).ripple && phase(0,0.55).ripple < phase(0,0.95).ripple,"expanding front")
expect(phase(0,1.1) == phase(0,20), "hover settles completely")
for bottom in [true,false] {
    let layout = sampleMap(bottom,3,55)
    for age in [0.0,0.16,0.33,0.72,1.1] {
        let state = Phase(time:26,age:age,focus:1,previous:0)
        for band in layout.channels {
            var dust = Sand()
            dust.trace(band,map:layout,phase:state)
            let visible = band.rect.insetBy(dx:-0.001,dy:-0.001)
            expect((dust.iron+dust.fines).allSatisfy { visible.contains($0) }, "switching tiles during migration")
        }
    }
}
