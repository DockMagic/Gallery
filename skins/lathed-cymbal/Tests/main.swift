import SwiftUI
func close(_ a: Double,_ b: Double) -> Bool { abs(a-b)<0.0001 }
for side in [false,true] {
    for size in [CGSize(width:45,height:45), CGSize(width:55,height:55), CGSize(width:71,height:53), CGSize(width:63,height:47), CGSize(width:71,height:98), CGSize(width:275,height:55)] {
        let tile = CGRect(origin:CGPoint(x:10,y:10),size:size)
        let plate = Turning(tile,side:side)
        let orbit = Orbit(plate)
        let start = orbit.point(0,0)
        expect(close(start.x,plate.face.midX) && close(start.y,plate.face.minY), "top")
        expect(close(orbit.point(orbit.quarter,0).x,plate.face.maxX),"right")
        expect(close(orbit.point(orbit.quarter*2,0).y,plate.face.maxY),"bottom")
        expect(close(orbit.point(orbit.quarter*3,0).x,plate.face.minX),"left")
        var worst = 0.0
        var step = 0.0
        for i in -200...800 {
            let l = Double(i)*orbit.length/540
            for z in [0.0,plate.width/2,plate.width,plate.width+1.9] {
                let p = orbit.point(l,z)
                worst = max(worst,abs(plate.distance(p.x,p.y)-z))
            }
            let a = orbit.point(l,plate.width/2)
            let b = orbit.point(l+orbit.length/540,plate.width/2)
            step = max(step,hypot(a.x-b.x,a.y-b.y))
        }
        expect(worst<0.001 && step<=orbit.length/540 + 0.001, "contour distance and constant travel")
        if !side && size.width>2*size.height {
            expect(tile.minX+5-plate.face.minX >= 5 && plate.face.maxX-tile.maxX+5 >= 5,"wide ends")
        }
        if (!side && size.width==size.height) || (side && size.width>60 && size.width<80) {
            let content = min(41.0,0.75*size.height)
            let clear = min(plate.face.width,plate.face.height)/2-content/2
            expect(clear>=8,"gauge clearance \(size) = \(clear)")
        }
    }
}
expect(close(Sweep.turn(0),0) && close(Sweep.turn(0.8),0.5) && close(Sweep.turn(1.6),1),"one revolution")
expect(close(Sweep.strike(0.4),0.25),"press travels 90 degrees")
expect(close(Sweep.shiver(0.9),0) && close(Sweep.shiver(1.6),0),"shiver ends")
expect(Sweep.shiver(0.97)>0.029 && Sweep.shiver(1.11)<0 && Sweep.shiver(1.25)<Sweep.shiver(0.97),"shiver reverses and decays")
expect(close(Sweep.drift(12)-Sweep.drift(0),60),"60 pt glint")
for size in [CGSize(width:80,height:65), CGSize(width:1250,height:65), CGSize(width:63,height:500)] {
    let shape = Blank(size:size, side:size.width<size.height, plates:[], seats:[])
    expect(Bronze(shape).render()?.width == Int(size.width*2),"short, long and vertical blank")
}
expect(Sweep.secondTurn(0.97)>Sweep.secondTurn(1.11) && Sweep.secondTurn(1.25)>Sweep.secondTurn(1.11), "echo physically reverses")
expect(close(Sweep.secondTurn(1.6),Sweep.secondTurn(4)),"vibration settles")
for h in [45.0,46.81578947,47,50,53,55,62,68] {
    let content = min(41.0,h*0.75)
    for side in [true,false] {
        let tile = CGRect(x:3,y:10,width:side ? h+16 : h,height:h)
        let p = Turning(tile,side:side)
        let clear = (min(p.face.width,p.face.height) - content)/2
        expect(clear >= 8, "h=\(h) side=\(side) clearance=\(clear)")
    }
}
func luminance(_ r:Double,_ g:Double,_ b:Double) -> Double {
    func channel(_ v:Double)->Double {v<0.04045 ? v/12.92 : pow((v+0.055)/1.055,2.4)}
    return 0.2126*channel(r)+0.7152*channel(g)+0.0722*channel(b)
}
let satin = luminance(242/255,204/255,134/255)
for ink in [luminance(0.105,0.049,0.018),luminance(0.2,0.105,0.041)] {
    expect((satin+0.05)/(ink+0.05)>9,"satin contrast")
}
