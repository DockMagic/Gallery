import Foundation
for side in [true,false] {
    let run = Run(side:side)
    for length in [40.0,170,900] {
        let rect = CGRect(origin:run.point(7,3), size:CGSize(width:side ? 48 : length,height:side ? length : 48))
        expectEqual(run.start(rect),7,"leading fret")
        expectEqual(run.end(rect),length+7,"trailing fret")
        expectEqual(run.depth(rect.size),48,"full cross axis")
        expectEqual(run.point(7+length/2,27),CGPoint(x:rect.midX,y:rect.midY),"centered ripple")
    }
}
for i in 0..<4 {
    expectEqual(Run.wave(0,0.5,i),0,"still before entry")
    expectEqual(Run.wave(1,0.5,i),0,"still after release")
    var values = [Double]()
    for frame in 1...46 {
        let t = Double(frame)/47
        expectEqual(Run.wave(t,0,i),0,"fixed start")
        expectEqual(Run.wave(t,1,i),0,"fixed end")
        let w = Run.wave(t,0.5,i)
        expect(abs(w)<=pow(1-t,2.2),"damped envelope")
        values.append(w)
    }
    expect(values.contains{$0 > 0.7} && values.contains{$0 < -0.56},"visible oscillation")
    expect(values.suffix(6).allSatisfy{abs($0)<0.02},"settles smoothly")
}
func luminance(_ rgb:Int) -> Double {
    let channels = [16,8,0].map { Double((rgb >> $0)&255)/255 }
    let v = channels.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return v[0]*0.2126+v[1]*0.7152+v[2]*0.0722
}
for text in [0x32190e,0x60331c] {
    for bg in [0xffab30,0xffdf87,0xffc350,0xfad99f,0xdeb990] {
        expect((luminance(bg)+0.05)/(luminance(text)+0.05)>4.5,"contrast")
    }
}
for pair in [0,2] {
    expectEqual(Run.rail(pair+1,0,0.5)-Run.rail(pair,0,0.5),3,"even spacing")
    var excursion = 0.0
    for frame in 0...100 {
        let t = Double(frame)/100
        for step in 0...36 {
            let x = Double(step)/36
            let outer = Run.rail(pair,t,x)
            let inner = Run.rail(pair+1,t,x)
            expect(outer > 0.85 && inner-outer > 2.5,"separate wires inside frame")
            expect(inner+0.8 < 8.5+1.6*sin(.pi*x)-1.2,"clear of amber rim")
            excursion = max(excursion,5.5-inner)
        }
    }
    expect(excursion > 1.8,"visible pluck")
}
let divider = CGRect(x:100,y:10,width:1,height:28)
for gap in [8,16,24,40] {
    let button = CGRect(x:101+gap,y:4,width:20,height:20)
    let disk = Run.rosette(between:divider,and:button,height:48)
    if let disk {
        expect(disk.minX > divider.maxX && disk.maxX < button.minX,"inlay clears controls")
        expect(disk.width == disk.height && disk.width >= 10,"whole rosette")
    } else { expect(gap < 11,"omit only when too small") }
}
