for length in [45,65,135,225,325] {
    for side in [true,false] {
        let short = min(65,length)
        let r = CGRect(x:0,y:0,width:side ? short:length,height:side ? length:short)
        let panel = Flashing(r,side:side)
        expect(panel.depth >= 6 && panel.depth <= 7,"rolled hem")
        let face = panel.box.insetBy(dx:panel.depth,dy:panel.depth)
        expect(face.contains(CGPoint(x:r.midX,y:r.midY)),"clear face")
        expect(min(face.width,face.height) >= 30,"room for content")
        if length > short {
            let inset = side ? panel.box.minX : panel.box.minY
            expect(inset > 0,"extra roof margin")
            if !side { expect(7-face.minX >= 4,"wide end clearance") }
        }
        for position in [0.01,0.12,0.7624,0.999] {
            let point = panel.track.trimmedPath(from:0,to:position).currentPoint
            expect(point.map { panel.box.contains($0) && !face.contains($0) } ?? false,"drops run along folds")
        }
    }
}
for size in [16,22,28] {
    let cap = Flashing(CGRect(x:0,y:0,width:size,height:size),side:true,cap:true)
    expect(cap.box.width-2*cap.depth > CGFloat(size)*0.7,"cap clearance")
}
let r = Rain(start:0,end:2)
expect(r.phase(0.825)==0.5 && r.phase(2)==1,"rinse")
expect(r.strength(2)==1 && r.strength(4)>r.strength(5) && r.strength(7)==0,"green return")
let brief = Rain(start:0,end:0.3)
expect(brief.phase(2)==brief.phase(0.3),"short hover")
