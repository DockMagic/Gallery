for edge in 0...2 {
 let side = edge != 0
 for length in 1...5 {
  for h in 0...100 {
   for press in [0.0,1.0] {
    let long = 45 * length
    let f = CGRect(x: 5, y: 5, width: side ? 45 : long, height: side ? long : 45)
    var p = Pod(frame:f, low:1, high:CGFloat(long+9), side:side, mirror:edge==2, thickness:55, focus:CGFloat(h)/100, pressure:press)
    expect(f.contains(p.plate) && min(p.plate.width,p.plate.height)>27, "plate size")
    expect(p.depth >= -0.321 && p.depth <= 1.921, "bounded travel")
    var pts = [CGPoint]()
    p.stripe.forEach { e in
      switch e {
      case .move(let a), .line(let a): pts.append(a)
      case .curve(let a,let b,let c): pts += [b,c,a]
      default: break
      }
    }
    let xs = pts.map { side ? $0.y : $0.x }
    let ys = pts.map { side ? (edge==2 ? $0.x : 55-$0.x) : 55-$0.y }
    expect(xs == xs.sorted(),"ordered stripe")
    expect(ys.count == 10 && ys.prefix(5).sorted() == Array(ys.prefix(5)) && ys.suffix(5).sorted(by:>) == Array(ys.suffix(5)) && ys[4] == ys[5],"no horns")
    if h == 100 && press == 0 {
      let box = p.plate
      p.focus = 0
      expect(abs(p.plate.width-box.width-6)<0.001 && abs(p.plate.height-box.height-8)<0.001,"squish")
      let lip = side ? box.minX : box.minY
      expect(abs(ys[4]-lip+1.5)<0.001,"lip offset")
    }
   }
  }
 }
}
func luminance(_ rgb: [Double]) -> Double {
 let v = rgb.map { pow(($0/255+0.055)/1.055,2.4) }
 return v[0]*0.2126+v[1]*0.7152+v[2]*0.0722
}
for ink in [[50.0,21,8],[89.0,48,31]] {
 let contrast = (luminance([255,196,144])+0.05)/(luminance(ink)+0.05)
 print(contrast)
 expect(contrast>4.5,"warm floor contrast")
}
