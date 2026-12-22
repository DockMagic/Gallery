func verify(_ ok: Bool,line: Int = #line) { expect(ok,"Check on line \(line)") }
for w in [24.0,50,120,210,550,1800] {
 for h in [24.0,42,75,180] {
 let r = CGRect(x:0,y:0,width:w,height:h)
 let p = Sewing.pocket(r)
 verify(p.boundingRect == r && p.contains(CGPoint(x:r.midX,y:r.midY)))
 let t = Sewing.seconds(r)
 verify((0.68...1.45).contains(t))
 verify(p.trimmedPath(from:0,to:0.5).boundingRect.width > w*0.6)
 }
}
for l in [94.0,420,2000] {
 let area = CGRect(x:l-72,y:12,width:59,height:24)
 let blocked = [CGRect(x:l-52,y:0,width:1,height:48),CGRect(x:l-35,y:2,width:20,height:44)]
 let r = Sewing.rip(area,blocked)!
 verify(area.contains(r) && !blocked.contains(where:{$0.intersects(r)}))
}
let pin = CGRect(x:22,y:2,width:12,height:12)
let side = CGRect(x:11,y:4,width:34,height:11)
verify(!pin.intersects(Sewing.rip(side,[pin])!))
verify(Sewing.rip(side,[side]) == nil)
for rgb in [[0.21,0.33,0.49],[0.18,0.37,0.59]] {
 var lum = 0.0
 for (v,k) in zip(rgb,[0.2126,0.7152,0.0722]) { lum += k * pow((v+0.055)/1.055,2.4) }
 print(1.05/(0.05+lum))
 verify(1.05/(0.05+lum)>4.5)
}
print("done")
