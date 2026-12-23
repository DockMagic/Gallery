import SwiftUI
let sizes: [(CGFloat,CGFloat,Bool)] = [(45,45,false),(63,65,false),(71,65,false),(196,65,false),(273,65,false),(353,65,false),(225,45,false),(71,53,true),(71,69,true),(71,98,true),(71,107,true),(51,39,true)]
for (w,h,side) in sizes {
    let plate = Plate(size:CGSize(width:w,height:h),side:side)
    let trace = plate.sweep
    let (horns,beds) = plate.cuts()
    let canvas = CGRect(x:-5,y:-5,width:w+10,height:h+10)
    expect(canvas.contains(horns.boundingRect.insetBy(dx:-1.05,dy:-1.05)), "horn strokes fit \(w)x\(h)")
    expect(canvas.contains(beds.boundingRect.insetBy(dx:-0.78,dy:-0.78)), "bed shadows fit")
    expect(trace.bounds.contains(horns.boundingRect), "sweep reaches each tip")
    expect(trace.bounds.contains(beds.boundingRect), "sweep covers beds")
    expect(plate.well.width > 0 && plate.well.height > 0, "positive face")
    if plate.compact {
        expect(plate.clearRadius >= 8+min(w,h)*0.365, "gauge")
    } else if !side {
        expect(plate.well.minX+0.68 <= 2.01,"wide plain face")
        expect(beds.boundingRect.minY > -4,"top edge")
        let intrusion = -2.2 + plate.diameter * 1.026 * 11.93/11 + 0.78
        expect(intrusion <= h*0.265 - 5, "ornaments five points from labels")
    }
    var seen = Set<Int>()
    var monotone = true
    for frame in 0...30 {
        let mask = trace.mask(CGFloat(frame)/30)
        var now = Set<Int>()
        for j in 0..<12 {
            for i in 0..<24 {
                let q = CGPoint(x:w*(CGFloat(i)+0.5)/24, y:h*(CGFloat(j)+0.5)/12)
                if mask.contains(q) { now.insert(j*24+i) }
            }
        }
        if !seen.isSubset(of:now) { monotone = false }
        if frame == 0 { expect(now.isEmpty,"starts empty") }
        if frame == 15 { expect(now.count == 144,"halfway") }
        if frame == 30 { expect(now.count == 288,"full") }
        seen = now
    }
    expect(monotone,"no reversal")
}

import SwiftUI
import AppKit
@MainActor func check(_ w:CGFloat,_ h:CGFloat,_ side:Bool,_ area:CGRect?,_ gap:CGFloat) {
    let p = Plate(size:CGSize(width:w,height:h),side:side)
    var nearest = CGFloat(100)
    for (phase, pressure) in [(0.0,0.0),(0.51,0.0),(1.0,0.0),(1.0,1.0)] {
        let renderer = ImageRenderer(content:Inlay(plate:p,phase:phase,pressure:pressure).frame(width:w+10,height:h+10))
        renderer.scale = 2
        guard let bitmap = renderer.cgImage else { expect(false,"render");return }
        let pixels = NSBitmapImageRep(cgImage:bitmap)
        for i in 0..<pixels.pixelsWide {
            for j in 0..<pixels.pixelsHigh {
                let x = (CGFloat(i)+0.5)/2-5, y = (CGFloat(j)+0.5)/2-5
                let dist: CGFloat
                if let a = area {
                    dist = hypot(max(0,max(a.minX-x,x-a.maxX)),max(0,max(a.minY-y,y-a.maxY)))
                } else { dist = hypot(x-w/2,y-h/2) - min(w,h)*0.36 }
                if dist < nearest, let color = pixels.colorAt(x:i,y:j), color.alphaComponent > 0.25 { nearest=dist }
            }
        }
    }
    expect(nearest>=gap, "clearance \(w)x\(h)")
}
MainActor.assumeIsolated {
    check(45,45,false,nil,8)
    check(63,65,false,nil,8)
    check(71,53,true,nil,8)
    check(51,39,true,nil,8)
    check(71,69,true,CGRect(x:14,y:20,width:43,height:15),8)
    check(71,69,true,CGRect(x:20,y:42,width:31,height:9),8)
    check(273,65,false,CGRect(x:6,y:18,width:260,height:30),4)
    check(225,45,false,CGRect(x:6,y:12,width:213,height:21),4)
}
