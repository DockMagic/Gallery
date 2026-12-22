import DockMagicKit
import SwiftUI

func verify(_ p: FloorPlan) {
    let bounds = CGRect(origin:.zero,size:p.size)
    var objects = p.flowers.map { $0.frame.insetBy(dx:0,dy:-max(0,$0.wings)) }
    for l in p.lamps {
        objects.append(l.bodyFrame)
        objects.append(l.flameFrame)
    }
    expect(objects.allSatisfy { obj in
        bounds.contains(obj) && !p.blocked.contains(where: { $0.intersects(obj) })
    }, "All objects clear all tiles, controls, edges and divider on \(p.size)")
    expect(p.lamps.count >= 2 && !p.flowers.isEmpty, "Full scene on \(p.size)")
    expect(p.nearest(to:nil) == nil, "No idle highlight")
    for target in p.tiles + p.controls {
        guard let i = p.nearest(to:target) else { expect(false,"Missing nearest lamp"); continue }
        let distances = p.lamps.map { hypot(target.midX-$0.wick.x,target.midY-$0.wick.y) }
        expect(distances[i] == distances.min(), "Closest flame responds")
    }
}

for count in [1,2,6,20] {
    for thickness: CGFloat in [47,55,65,77,96] {
        var x: CGFloat = 12
        var row: [CGRect] = []
        for n in 0..<count {
            let w = CGFloat([49,151,298][n%3])
            row.append(CGRect(x:x,y:6,width:w,height:thickness-12))
            x += w+10
        }
        let a = CGFloat.minimum(30,(thickness-12)/2)
        let controls = [CGRect(x:x+30,y:4,width:a,height:a),CGRect(x:x+30,y:thickness-4-a,width:a,height:a)]
        let divider = CGRect(x:x+3,y:8,width:1,height:thickness-16)
        verify(FloorPlan(size:CGSize(width:x+52+a,height:thickness), bottom:true,tiles:row,controls:controls,divider:divider))
        var col: [CGRect] = []
        var y: CGFloat = 24
        for n in 0..<count {
            let h = CGFloat([53,69,106][n%3])
            col.append(CGRect(x:3,y:y,width:thickness-6,height:h))
            y += h+6
        }
        let b = min(22,(thickness-8)/2)
        let cx = thickness/2
        let tail = [CGRect(x:cx-8,y:4,width:16,height:16),
                    CGRect(x:cx-b-2.5,y:y+12,width:b,height:b),
                    CGRect(x:cx+2.5,y:y+12,width:b,height:b)]
        let sep = CGRect(x:10,y:y+1,width:thickness-20,height:1)
        verify(FloorPlan(size:CGSize(width:thickness,height:y+20+b),bottom:false,tiles:col,controls:tail,divider:sep))
    }
}

let diya = Diya(base:CGPoint(x:30,y:19),width:21,bowl:7,height:11)
let flicker = (0..<900).map { diya.flicker(Double($0)/9) }
expect(flicker.allSatisfy { $0.lift > 0.85 && $0.lift <= 1 && abs($0.lean) < 0.21 }, "Flame stays inside its envelope")
expect(flicker.contains { $0.lift < 0.9 } && flicker.contains { $0.lift > 0.97 }, "Flame moves")
expect(flicker.allSatisfy { $0.lift > 0.79 }, "Nearest flame always taller than idle")
for i in 0...100 {
    let d = CGFloat(i)/100
    let steps = (0...30).map { Garland.opening(CGFloat($0)/30,d) }
    expect(steps.first == 0 && steps.last == 1 && steps == steps.sorted(), "Each petal opens exactly once")
}
expect(Garland.opening(0.4,0) == 1 && Garland.opening(0.4,0.8) == 0, "Center precedes ends")

func luminance(_ c:Color) -> Double {
    let rgb = c.resolve(in:EnvironmentValues())
    return 0.2126*Double(rgb.linearRed) + 0.7152*Double(rgb.linearGreen) + 0.0722*Double(rgb.linearBlue)
}
expect(luminance(Spice.cream) > luminance(Spice.parchment), "Cream is brighter than secondary text")
expect(luminance(Spice.parchment) > 0.68, "Secondary cream remains light")

// Sample the actual composited surface inside each text-safe area.
@MainActor func contrast() {
    let linear = (0...255).map { v -> Double in
        let x = Double(v)/255
        return x <= 0.04045 ? x/12.92 : pow((x+0.055)/1.055,2.4)
    }
    for edge: DockEdge in [.bottom,.left,.right] {
        let bottom = edge == .bottom
        let size = bottom ? CGSize(width:370,height:77) : CGSize(width:77,height:230)
        let frames = bottom
           ? [CGRect(x:12,y:6,width:174,height:65),CGRect(x:196,y:6,width:152,height:65)]
           : [CGRect(x:3,y:24,width:71,height:80),CGRect(x:3,y:110,width:71,height:76)]
        for mode in 0...2 {
            let c = SkinContext(size:size,edge:edge,tiles:frames,hoveredIndex:mode == 0 ? nil : 0,pressedIndex:mode == 2 ? 0 : nil)
            let v = Festival(c:c).frame(width:size.width,height:size.height).overlay { if mode != 0 { Wreath(plan:FloorPlan(c),focus:frames[0],animatableData:1) } }
            guard let img = ImageRenderer(content:v).cgImage,let data = img.dataProvider?.data else {
                expect(false,"Couldn't render contrast sample")
                continue
            }
            let pixels = data as Data
            expect(img.bitsPerPixel == 32 && img.alphaInfo == .premultipliedLast,"RGBA8 sample")
            var brightest = 0.0
            var pos = CGPoint.zero
            for r in frames {
                for y in Int(r.minY+4)..<Int(r.maxY-4) {
                    for x in Int(r.minX+4)..<Int(r.maxX-4) {
                        let j = y*img.bytesPerRow+4*x
                        let r = linear[Int(pixels[j])]
                        let g = linear[Int(pixels[j+1])]
                        let b = linear[Int(pixels[j+2])]
                        let lum = 0.2126*r+0.7152*g+0.0722*b
                        if lum > brightest { brightest = lum; pos = CGPoint(x:x,y:y) }
                    }
                }
            }
            let ratio = (luminance(Spice.parchment)+0.05)/(brightest+0.05)
            print(edge,mode,ratio,pos)
            expect(ratio >= 4.5,"Secondary text on brightest sample")
        }
    }
}
MainActor.assumeIsolated { contrast() }
