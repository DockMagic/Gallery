import SwiftUI
for short in [32,48,64,96] {
    for factor in 1...5 {
        for vertical in [true,false] {
            let rect = CGRect(x:4,y:5,width:vertical ? short : short*factor,height:vertical ? short*factor : short)
            let lip = Lip(box:rect,bar:false)
            expect(Lip(box:rect,bar:true).width == 2, "thin bar edge")
            let frame = Lip.trayBox(rect,bottom:!vertical)
            let tray = Lip(box:frame,bar:false)
            if vertical {
                expect(frame.minX-rect.minX >= 2.3 && frame.minY-rect.minY >= 2, "exposed side enamel")
            } else {
                expect(frame.minX+tray.width+0.72 < rect.minX+2.5, "thin lip and step at label ends")
            }
            for seed in 3...10 {
                let chip = tray.chip(seed)
                let scale = CGAffineTransform(scaleX:100,y:100)
                let outer = tray.contour(0).applying(scale)
                let floor = tray.contour(tray.width).applying(scale)
                var contained = true
                for n in 1...32 {
                    let point = chip.trimmedPath(from:0,to:CGFloat(n)/32).currentPoint ?? .zero
                    if !outer.contains(point.applying(scale)) || floor.contains(point.applying(scale)) { contained = false }
                }
                expect(contained, "chip stays inside corner roll")
                expect(!chip.boundingRect.intersects(tray.chip(seed+1).boundingRect), "alternate corners")
            }
            let bounds = lip.track.boundingRect
            let target = rect.insetBy(dx:lip.width/2,dy:lip.width/2)
            expect(abs(bounds.width-target.width)<0.01 && abs(bounds.height-target.height)<0.01, "glint follows lip")
            for i in 0..<4 {
                let point = lip.track.trimmedPath(from:0,to:CGFloat(i+1)/4).currentPoint ?? .zero
                expect(lip.contour(0).contains(point) && !lip.contour(lip.width).contains(point), "glint stays on roll")
            }
            expect(lip.radius > lip.width+3, "wall fits")
            expect(lip.contour(0).boundingRect == rect,"bounds")
            expect(lip.phase(-1) == 0 && lip.phase(lip.duration/2) == 0.5 && lip.phase(lip.duration+1) == 1,"one lap")
            expect(lip.length/lip.duration <= 114.01,"speed")
            expect(lip.track.trimmedPath(from:0.4,to:0.48).isEmpty == false,"glaze path")
        }
    }
}
