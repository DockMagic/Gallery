import SwiftUI
for t in 0...180 {
 let p = Pass(time:CGFloat(t)/100)
 expect(p.travel >= 0 && p.travel <= 1 && p.wet >= 0 && p.wet <= 1,"bounded")
 if t <= 120 {expect(abs(p.travel-CGFloat(t)/120)<0.00001 && p.wet == 1,"one sweep")}
 else { expect(p.travel == 1 && abs(p.wet-CGFloat(180-t)/60)<0.00001,"drying") }
}
for w in [45,63,71,196,273,353] {
 let r = Slab(tile:CGRect(x:0,y:0,width:w,height:w == 45 ? 45:65),side:false).face
 expect(r.width >= CGFloat(w) && r.height >= 45,"end clearance")
}
for h in [45,53,69,82,98,107] {
 let r = Slab(tile:CGRect(x:0,y:0,width:71,height:h),side:true).face
 expect(r.width >= 62 && r.height >= CGFloat(h)-4,"side face")
 if h == 53 { expect(r.height >= 39+16,"ring") }
}
for bad:CGFloat in [0,1,-1,.infinity,.nan] {
 expect(BrushRun.row(0,length:bad,breadth:70).isEmpty,"invalid length")
 expect(BrushRun.row(0,length:800,breadth:bad).isEmpty,"invalid breadth")
}
for length:CGFloat in [7,43,512,1440,4096] {
 for row in 0...3 {
 let marks = BrushRun.row(row,length:length,breadth:70)
 expect(marks.count < 400 && marks.allSatisfy{$0.width>0},"bounded positive steps")
 expect(marks.last.map{$0.x+$0.width >= length} == true,"coverage")
 }
}
MainActor.assumeIsolated {
for side in [true,false] {
 let tile = CGRect(x:4,y:10,width:62.815789,height:46.815789)
 let bar = ClayBar(side:side,tiles:[tile],controls:[]).frame(width:side ? 71:512,height:side ? 512:71)
 if let img = ImageRenderer(content:bar).cgImage {
 let pixels = NSBitmapImageRep(cgImage:img)
 expect((pixels.colorAt(x:35,y:32)?.alphaComponent ?? 0)>0.99,"opaque face")
 expect((pixels.colorAt(x:side ? 35:256,y:side ? 256:35)?.alphaComponent ?? 0)>0.99,"opaque bar")
 } else { expect(false,"no image") }
}
}
for side in [true,false] {
 for length:CGFloat in [90,480,1440] {
    let size = side ? CGSize(width:76,height:length) : CGSize(width:length,height:76)
    let clay = formedClay(size,side)
    for i in 1...9 {
        let t = CGFloat(i)/10
        expect(clay.contains(CGPoint(x:side ? 38 : length*t,y:side ? length*t : 38)), "continuous clay")
    }
    expect(!clay.contains(CGPoint(x:1,y:1)), "pinched corner")
 }
}
for width:CGFloat in [45,63,71,196,273,353] {
    for seed:CGFloat in [0,3.7,7.39,15.22] {
        let edge = SlipEdge(width:width,seed:seed)
        let lengths = (0..<3).map { edge.hairLength($0) }
        expect(Set(lengths).count == 3 && lengths.allSatisfy { (2...5).contains($0) }, "three distinct tapered ends")
        let waves = stride(from:CGFloat(0),to:width,by:0.5).map { abs(edge.wave($0)) }
        expect(waves.allSatisfy { $0 <= 1.5 } && waves.contains { $0 > 1 }, "ragged lip stays in margin")
        expect(edge.wave(3) == 0 && edge.wave(width-3) == 0, "lip joins corners")
    }
}
for width:CGFloat in [45,63,71,196,273,353] {
    for seed:CGFloat in [0,3.7,7.39,15.22] {
        let edge = SlipEdge(width:width,seed:seed)
        expect(edge.swells.allSatisfy { (8...30).contains($0.span) }, "broad swells")
        expect(abs(edge.swells.reduce(0) { $0 + $1.span } - (width-6)) < 0.001, "continuous edge")
        expect(edge.roots.count == 3 && edge.roots[2]-edge.roots[1] > edge.roots[1]-edge.roots[0], "uneven hair spacing")
        expect(abs(edge.endOffset(0))+abs(edge.endOffset(1)) < 0.001, "smooth end joins")
    }
}
