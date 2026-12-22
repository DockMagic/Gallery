import Foundation

for side in [true,false] {
    for count in [1,2,6,24] {
        let length = CGFloat(60*count+60)
        let s = Sewing(size:side ? CGSize(width:64,height:length) : CGSize(width:length,height:64),side:side)
        func rect(_ x: CGFloat,_ w: CGFloat) -> CGRect {
            CGRect(origin:s.point(x,5),size:side ? CGSize(width:54,height:w) : CGSize(width:w,height:54))
        }
        let tiles = (0..<count).map { rect(CGFloat($0*60+8),56) }
        let controls = [rect(length-44,1),rect(length-34,24)]
        let seats = s.buttons(tiles,avoiding:controls)
        let discs = seats.map(\.center)
        expect(!discs.isEmpty,"buttons on short and long Docks")
        for seat in seats {
            let p = seat.center
            let r = seat.diameter/2+1.6
            expect((16...23).contains(seat.diameter),"recognisable button size")
            let box = CGRect(x:p.x-r,y:p.y-r,width:2*r,height:2*r)
            expect(CGRect(origin:.zero,size:s.size).contains(box),"whole disc")
            expect(!controls.contains(where: { $0.intersects(box) }),"control clearance")
        }
        expect(s.nearest(discs,to:nil) == nil,"idle")
        expect(s.nearest(discs,to:tiles.last) == discs.count-1,"last hover")
    }
}
expect(Motion.angle(2)-Motion.angle(1) == 360,"one turn")
expect(Motion.spin < 1 && Motion.spin > Motion.lift && Motion.lift > 0,"settle before spin ends")
func luminance(_ rgb:Int) -> Double {
    let channels = [rgb >> 16, rgb >> 8 & 255,rgb & 255].map { Double($0)/255 }
    let l = channels.map { $0 <= 0.04045 ? $0/12.92 : pow(($0+0.055)/1.055,2.4) }
    return l[0]*0.2126+l[1]*0.7152+l[2]*0.0722
}
for color in [0xffce65,0xc5ab93] {
    expect((luminance(color)+0.05)/(luminance(0x493633)+0.05) >= 4.5,"secondary contrast")
}
for side in [false,true] {
    let s = Sewing(size: side ? CGSize(width:90,height:360) : CGSize(width:360,height:78),side:side)
    let frames = side ? [CGRect(x:5,y:28,width:80,height:112),CGRect(x:5,y:146,width:80,height:80)] :
                        [CGRect(x:12,y:7,width:192,height:64),CGRect(x:214,y:7,width:81,height:64)]
    let seats = s.buttons(frames,avoiding:[])
    expect(seats.count == 1 && seats[0].diameter >= 20,"full-size seam button")
    for seat in seats {
        for frame in frames {
            let text = frame.insetBy(dx:side ? 5 : 8,dy:side ? 10 : 5)
            let p = seat.center
            let dx = max(0,text.minX-p.x,p.x-text.maxX)
            let dy = max(0,text.minY-p.y,p.y-text.maxY)
            expect(hypot(dx,dy) > seat.diameter/2+1,"clear of text")
        }
    }
}
