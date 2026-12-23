for i in 0...20 {
    let t = Double(i)/20
    expect(abs(Buff.position(t) - Buff.position(2-t)) < 0.00001,"same return path")
    expect(Buff.position(t) >= Buff.position(t-0.05),"travels outward")
}
expect(abs(Buff.position(0.5)-0.5)<0.001,"preview centered")
expectEqual(Buff.position(1),1)
expectEqual(Buff.position(2),0)
expect(Buff.glow(2)>0.99 && Buff.glow(2.6)>0.49 && Buff.glow(3.2)==0,"lingering gleam")
for cross: CGFloat in [32,45,54,65] {
    for length: CGFloat in [40,45,90,225,350] {
        let band = Buff.width(length,cross)
        expect(1.3*band > cross*0.09+band*1.0324,"shine clears the face")
        expect(band > 1.35*max(0.42*cross,0.19*length),"wider cloth")
    }
}

// Sample the inner path at both sides of a two-line label, including
// the intended four-point buffer inside an eight-point text inset.
func checkFace(_ tile: CGRect, side: Bool, margin: CGFloat, halfHeight: Int) {
    let plate = PanelGeometry.plate(tile,side:side)
    let face = PanelGeometry.outline(plate,4.4,side:side)
    if !side && tile.width > tile.height*1.12 {
        expect(abs(plate.minX - tile.minX + 1.6) < 0.001,"wide extension")
    }
    for x in [tile.minX+margin,tile.maxX-margin] {
        let fits = (-halfHeight...halfHeight).allSatisfy { y in
            face.contains(CGPoint(x:x,y:tile.midY+CGFloat(y)))
        }
        expect(fits,"flat face at x \(x) for \(tile)")
    }
}
for x: CGFloat in [12,218,575,859] {
    for w: CGFloat in [196,273,274,352] {
        checkFace(CGRect(x:x,y:6,width:w,height:65),side:false,margin:4,halfHeight:15)
    }
    for w: CGFloat in [45,65] {
        checkFace(CGRect(x:x,y:6,width:w,height:w),side:false,margin:7,halfHeight:w == 45 ? 11 : 15)
        checkFace(CGRect(x:3,y:x,width:w,height:w),side:true,margin:12,halfHeight:w == 45 ? 11 : 15)
    }
    for h: CGFloat in [53,69,98,107] {
        checkFace(CGRect(x:3,y:x,width:71,height:h),side:true,margin:14,halfHeight:15)
    }
}
