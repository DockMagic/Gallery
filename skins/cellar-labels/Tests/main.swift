for side in [true,false] {
    for w in [45.0,65.0,90.0] {
        for n in 1...5 {
            let size = CGSize(width:side ? w:w*Double(n),height:side ? w*Double(n):w)
            let wrap = LabelWrap(size:size,side:side,index:1,foil:0.56,pressure:1)
            let r = wrap.paper
            let path = wrap.contour(r.insetBy(dx:3,dy:3))
            let full = path.trimmedPath(from:0,to:1)
            expect(abs(full.boundingRect.minX-r.minX-3)<0.1,"returns around left edge")
            let mid = path.trimmedPath(from:0,to:0.5)
            expect(abs(mid.boundingRect.maxX - (r.maxX-3)) < 0.1,"crosses full top edge")
            expect(mid.boundingRect.height >= r.height-12,"rounds second corner")
            expect(r.minX>2 && r.minY>3,"deckle clearance")
            expect(wrap.contour(r,torn:true).boundingRect.width <= size.width+12,"canvas width")
            if wrap.wide { expect(6-r.minX+6-4.3 >= 4,"wide label ends") }
        }
    }
}

for side in [false,true] {
    for size in [CGSize(width:71,height:53), CGSize(width:45,height:45), CGSize(width:225,height:45), CGSize(width:71,height:118), CGSize(width:274,height:65)] {
        let canvas = CGRect(origin:.zero,size:CGSize(width:size.width+12,height:size.height+10))
        let first = LabelWrap(size:size,side:side,index:0,foil:0.56,pressure:1)
        for i in 0..<8 {
            let label = LabelWrap(size:size,side:side,index:i,foil:0.56,pressure:1)
            let r = label.paper
            expect(first.contour(r) == label.contour(r),"matching corners")
            let glow = r.insetBy(dx:-label.glowReach,dy:-label.glowReach)
            expect(canvas.insetBy(dx:0.7,dy:0.7).contains(glow),"glow ends inside canvas")
            let edge = label.contour(r,torn:true).boundingRect.insetBy(dx:-1.18,dy:-1.18)
            let pulp = label.contour(r,torn:true,fibres:true).boundingRect
            expect(canvas.contains(edge.union(pulp).offsetBy(dx:0,dy:2)),"pressed fibres fit")
            let outer = label.ruleRect(inner:false)
            expect(r.contains(outer) && outer.contains(label.ruleRect(inner:true)),"inset double rule")
            for inner in [false,true] {
                let rule = label.contour(label.ruleRect(inner:inner))
                let run = rule.trimmedPath(from:0,to:0.56)
                expect(abs(run.boundingRect.maxX-rule.boundingRect.maxX)<0.1,"preview reaches right edge")
                expect(abs(run.boundingRect.maxY-rule.boundingRect.maxY)<0.1,"preview turns onto bottom")
            }
        }
    }
}
