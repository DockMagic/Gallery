import Foundation

let fixtures: [(Double, Double, Bool, Double)] = [
    (45,45,false,33), (63,65,false,47), (71,53,true,40), (62.8158,46.8158,true,34),
    (71,69,true,40),(196,65,false,0), (225,45,false,0), (273,65,false,0),(353,65,false,0)
]
for (width, height, side, gauge) in fixtures {
    let t = CGRect(x:side ? 3 : 22,y:side ? 27 : 6,width:width,height:height)
    let b = CGRect(x:0,y:0,width:side ? width+6 : width+85,height:side ? height+85 : height+12)
    let lens = Lens(tile:t,bounds:b,side:side)
    let track = Orbit(lens)
    let start = track.point(0)
    let mid = track.point(0.5)
    expect(lens.cell.contains(track.box), "Orbit fits")
    expect(abs(mid.x-start.x)<0.0001 && abs(mid.y-start.y-track.box.height)<0.0001, "Preview halfway round")
    expect(track.point(0.25).x > t.midX && track.point(-0.25).x < t.midX, "Opposite directions")
    expect(abs(Orbit.turn(reverse:true)/Orbit.duration(reverse:true) + Orbit.turn(reverse:false)/Orbit.duration(reverse:false)) < 0.0001, "Matched speeds")
    var previous = start
    var distance = 0.0
    for tick in 1...720 {
        let position = track.point(Double(tick)/720.0)
        let step = hypot(position.x-previous.x,position.y-previous.y)
        expect(abs(step-track.length/720)<0.001,"Constant arc speed")
        expect(!lens.glass.contains(position),"Light outside lens")
        distance += step
        previous = position
    }
    expect(abs(distance - track.length)<0.04, "Full perimeter")
    expect(hypot(previous.x-start.x,previous.y-start.y)<0.0001, "Returns to top")
    if gauge>0 {
        let clearance = (min(lens.face.width,lens.face.height)-gauge)/2
        expect(clearance >= 8,"Gauge margin")
    } else {
        expect(t.minX+6 - lens.face.minX >= 5 && lens.face.maxX-(t.maxX-6) >= 5,"Text ends")
    }
}
func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func linear(_ c:Double)->Double { c<=0.04045 ? c/12.92 : pow((c+0.055)/1.055,2.4) }
    return 0.2126*linear(r)+0.7152*linear(g)+0.0722*linear(b)
}
for light in [luminance(1,0.95,0.82),luminance(0.96,0.83,0.66)] {
    let ratio = (light+0.05)/(luminance(0.225,0.115,0.076)+0.05)
    expect(ratio>4.5,"Cream on coffee")
}

// Measure the complete seat, allowing 1.2 pt for the raised button shoulder.
for (w, margin) in [(60.0, 10.0),(68.8158, 10.4),(77,14.5),(94,20)] {
    for h in [165.0,576.0,1250.0] {
        let bar = CGRect(x:0,y:0,width:w,height:h)
        let tiles = [CGRect(x:3,y:25,width:w-6,height:h-72)]
        let controls = [CGRect(x:w/2-8,y:3,width:16,height:16),
                        CGRect(x:margin,y:h-31,width:22,height:22),
                        CGRect(x:w-margin-22,y:h-31,width:22,height:22)]
        let divider = CGRect(x:15,y:h-41,width:w-30,height:1)
        let corner = min(19,w*0.232)
        let pins = Hinge.seats(in:bar,side:true,corner:corner,tiles:tiles,buttons:controls,separator:divider)
        expect(pins.count==2,"Two pins on side, width \(w)")
        if let a = pins.first, let b = pins.last {
            expect(abs(a.midY+b.midY-h)<0.001 && a.midX==b.midX && a.size==b.size,"Side symmetry")
        }
        for seat in pins {
            let dx = max(0,abs(seat.midX-bar.midX)-(w/2-corner))
            let dy = max(0,abs(seat.midY-bar.midY)-(h/2-corner))
            let gap = corner-hypot(dx,dy)-seat.width/2
            expect(gap>=3-0.001,"Rounded edge clearance")
            let controlGap = margin-1.2-seat.maxX
            expect(controlGap>=3-0.001,"Acetate between socket and pin")
            for frame in controls + tiles + [divider] {
                expect(!seat.insetBy(dx:-3,dy:-3).intersects(frame),"Side pin clearance")
            }
        }
    }
}

for length in [170.0,590.0,1388.0,2500.0] {
    for height in [45.0,57.0,77.0,96.0] {
        let bar = CGRect(x:0,y:0,width:length,height:height)
        let controls = [CGRect(x:length-54,y:5,width:30,height:30),
                        CGRect(x:length-54,y:height-35,width:30,height:30)]
        let tiles = [CGRect(x:12,y:6,width:min(63,length-98),height:height-12)]
        let divider = CGRect(x:length-82,y:10,width:1,height:height-20)
        let pins = Hinge.seats(in:bar,side:false,corner:min(19,height*0.232),tiles:tiles,buttons:controls,separator:divider)
        expect(pins.count==2,"Two bottom hinges")
        for p in pins {
            expect(p.midY==bar.midY && p.width>=4.4 && p.height==9,"Full hinge plate fits")
            expect(bar.insetBy(dx:2,dy:2).contains(p),"Bottom hardware stays inside end web")
            for frame in controls + tiles + [divider] {
                expect(!p.insetBy(dx:-1,dy:-1).intersects(frame),"Bottom hardware clearance")
            }
            for tile in tiles {
                let face = Lens(tile:tile,bounds:bar,side:false).face
                expect(!p.intersects(face),"Lens clear")
            }
        }
    }
}
