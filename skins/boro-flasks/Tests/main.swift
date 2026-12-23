import SwiftUI
var e = Thermal()
e.change(true,at:5)
expect(abs(e.level(5.45)-0.5)<0.001,"midpoint")
expect(e.level(5.91)==1,"full")
e.change(false,at:5.45)
expect(abs(e.level(5.75)-0.25)<0.001,"mid-warm exit")
e.change(true,at:5.75)
expect(abs(e.level(5.75)-0.25)<0.001,"reentry")
e.change(false,at:7)
expect(abs(e.level(7.6)-0.5)<0.001 && e.level(8.21)==0,"cooling")
for v in 0...100 {
 let x = Double(v)
 expect(abs(Glass.wave(x,0,1,0)-Glass.wave(x,6,1,0))<0.0001,"rest cycle")
 expect(abs(Glass.wave(x,1.5,1,1)-Glass.wave(x-30,0,1,1))<1,"moving crest")
}
for (w,h,side,ring) in [(63.0,65.0,false,22.5),(71,53,true,20),(71,69,true,0),(353,65,false,0),(62.8,46.8,true,17.78)] {
 let v = Glass(CGRect(x:0,y:0,width:w,height:h),side:side,index:0)
 let p = v.cavity
 var closest = 1000.0
 for i in 0...720 {
  let angle = Double(i)*Double.pi/360
  var lo = 0.0, hi = max(w,h)
  for _ in 0..<14 {
   let m = (lo+hi)/2
   if p.contains(CGPoint(x:w/2+cos(angle)*m,y:h/2+sin(angle)*m)) { lo=m } else { hi=m }
  }
  closest=min(closest,lo-ring)
 }
 if ring > 0 {
    expect((2...3).contains(closest), "dark space around gauge")
    expect(v.well.minY > 0 && v.well.maxY < h, "opening remains inside tile")
    expect(abs(v.well.midX-w/2)<0.001 && abs(v.well.midY-h/2)<0.001, "concentric gauge")
    let channel = v.channel.cgPath
    for i in 0..<360 {
        let angle = Double(i)*Double.pi/180
        for depth in [1.2,2.7,4.2,5.9] {
            let x = w/2+cos(angle)*(ring+closest+depth)
            let y = h/2+sin(angle)*(ring+closest+depth)
            expect(channel.contains(CGPoint(x:x,y:y),using:.evenOdd), "continuous liquid and rims")
        }
    }
    let band = v.well.minY-v.box.minY
    expect(band-v.surfaceDepth(100)-1.2 >= 3,"meniscus leaves liquid even on press")
 }

}
expect(Glass.ripple(0,0,80)>3 && Glass.ripple(10,0.5,80)>3 && Glass.ripple(16,0.8,80)>3,"travelling press pulse")
expect(Glass.ripple(20,1,80)==0,"pulse stops")
for side in [true,false] {
 for t in 24...90 {
  for k in 1...5 {
   let w = side ? Double(t+16) : Double(t*k)
   let h = side ? Double(t*k) : Double(t+2)
   let v = Glass(CGRect(x:0,y:0,width:w,height:h),side:side,index:k)
   expect(v.box.contains(v.cavity.boundingRect),"room for glass")
   let channel = v.channel.cgPath
   for dy in [-1.0,0,1] {
      expect(!channel.contains(CGPoint(x:w/2,y:h/2+dy),using:.evenOdd),"empty center")
   }
  }
 }
}

// A pair of fronts separates from the midpoints of both horizontal walls.
for n in 1..<100 {
    let heat = Double(n)/100
    let stops = Glass.dyeStops(heat)
    expect(stops.sorted() == stops && stops[0] >= 0 && stops[5] <= 1, "ordered colour stops")
    expect(abs(stops[1]+stops[4]-1)<0.0001 && abs(stops[4]-stops[1]-heat)<0.0001,"symmetric front travel")
    for i in 0...2 {
        expect(abs(stops[i]+stops[5-i]-1)<0.0001, "symmetric feathering")
    }
}

let wide = CGRect(x:90,y:7,width:273,height:65)
let previous = CGRect(x:10,y:7,width:70,height:65)
let next = CGRect(x:373,y:7,width:63,height:65)
let allowance = Glass.margin(for:wide,in:CGSize(width:450,height:79),occupied:[previous,wide,next])
expect(allowance == 4, "keep two points of stone in a ten-point gap")
let flask = Glass(wide,side:false,index:1,margin:allowance)
expect(flask.well.minX-flask.box.minX >= 5.89,"outward wall growth")
expect(flask.well.minX-wide.minX <= 1.91 && wide.maxX-flask.well.maxX <= 1.91,"preserve end clearance")
expect(flask.well.minY-wide.minY <= 7.5 && wide.maxY-flask.well.maxY <= 7.5,"content depth")
for wall in 0...1 {
    for j in 0..<4 {
        var last = flask.bubble(wall:wall,index:j,time:0)
        var rise = 0.0
        for frame in 1...90 {
            let b = flask.bubble(wall:wall,index:j,time:Double(frame)/30)
            expect((2...5).contains(b.diameter),"bubble size")
            let cx = wall == 0 ? b.x-flask.box.minX : flask.box.maxX-b.x
            expect(cx > b.diameter/2 && cx+b.diameter/2 < flask.well.minX-flask.box.minX,"no rim clipping")
            if b.y <= last.y {
                expect(last.y-b.y < 0.8,"smooth rise")
                rise += last.y-b.y
            } else {
                expect(b.opacity < 0.23 && last.opacity < 0.23,"bubble recycles at ends")
            }
            last = b
        }
        expect(rise > 54, "both walls have sustained upward travel")
    }
}
// Check each wall over a complete cycle. Small bubbles can drift further.
for wall in 0...1 {
    for frame in 0..<60 {
        let stream = (0..<4).map { flask.bubble(wall:wall,index:$0,time:Double(frame)/30) }
        let xs = stream.map { $0.x }.sorted()
        let sizes = stream.map { $0.diameter }.sorted()
        let ys = stream.map { $0.y }.sorted()
        expect(sizes[0] <= 2.2 && sizes[3] >= 4.9, "bubble size variation")
        expect(xs[3]-xs[0] > 0.85, "lateral stagger")
        let spaces = [ys[1]-ys[0],ys[2]-ys[1],ys[3]-ys[2],36+ys[0]-ys[3]].sorted()
        expect(spaces[0] > 5 && spaces[3] > spaces[0]*1.8, "uneven bubble spacing")
    }
}
