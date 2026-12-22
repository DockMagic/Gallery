import SwiftUI

func ink(_ value: Int, _ alpha: Double = 1) -> Color {
    Color(.sRGB, red: Double(value >> 16)/255, green: Double((value >> 8) & 255)/255,
          blue: Double(value & 255)/255, opacity: alpha)
}

func capsule(_ r: CGRect, _ radius: CGFloat) -> Path {
    Path(roundedRect:r,cornerRadius:min(radius, min(r.width,r.height)/2))
}

extension GraphicsContext {
    func wash(_ path: Path, _ colors: [Color], across: Bool = false) {
        let box = path.boundingRect
        fill(path,with:.linearGradient(Gradient(colors:colors),
                                       startPoint:CGPoint(x:box.minX,y:box.minY),
                                       endPoint:CGPoint(x:across ? box.maxX : box.minX,
                                                        y:across ? box.minY : box.maxY)))
    }

    func line(_ path: Path, _ color: Color, _ width: CGFloat) {
        stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }

    func birch(_ plan: RailPlan) {
        let box = CGRect(origin:.zero,size:plan.size)
        let side = plan.side
        wash(Path(box),[ink(0xE2AC65),ink(0xFFE2AC),ink(0xF4C684),ink(0xFFE4B2),ink(0xE9AF61)],across:side)
        let length = side ? box.height : box.width
        let b = plan.breadth
        // Nested flowing grain with knots at staggered positions.
        var seed: UInt64 = 421
        func noise() -> CGFloat {
            seed = seed &* 6364136223846793005 &+ 1
            return CGFloat(seed >> 40) / 16777216
        }
        var knots: [CGPoint] = []
        for i in 0...Int(length/180) {
            knots.append(CGPoint(x:55+CGFloat(i)*180+noise()*37, y:b*(0.23+0.56*noise())))
        }
        for i in -6...Int(b*1.4)+6 {
            let y = CGFloat(i)/1.4 + noise()*0.48, drift = noise()
            var path = Path()
            for j in 0...Int(length/4)+1 {
                let u = CGFloat(j)*4
                var v = y + sin(u/24+y/9)*1.2 + sin(u/57-y/14)*2.2 + sin(u/9+drift*4)*0.3
                for k in knots where abs(k.x-u) < 68 {
                    let dx = (u-k.x)/30, dy = (y-k.y)/7
                    v += (dy > 0 ? 1 : -1) * 5.8 * exp(-dx*dx-abs(dy)*0.77)
                }
                let p = plan.point(u,v+noise()*0.33)
                if j == 0 { path.move(to:p) } else { path.addLine(to:p) }
            }
            line(path,i%3 == 0 ? ink(0xFFFBCC,0.28) : ink(0xAC541A,0.065+noise()*0.14),0.38+drift*drift*1.65)
        }
        for k in knots {
            let p = plan.point(k.x,k.y+sin(k.x/24+k.y/9)*1.2+sin(k.x/57-k.y/14)*2.2)
            for i in 1...4 {
                let r = CGFloat(i)
                let dx = side ? r : r*4.3, dy = side ? r*4.3 : r
                let oval = Path(ellipseIn:CGRect(x:p.x-dx,y:p.y-dy,width:2*dx,height:2*dy))
                line(oval,ink(0xAA5D21,0.17),0.85)
            }
        }
        line(capsule(box.insetBy(dx:0.65,dy:0.65),5),ink(0xFFF9D0,0.83),1.3)
    }

    func groove(_ path: Path, width: CGFloat) {
        line(path.offsetBy(dx:0.35,dy:0.65),ink(0xFFF1BC),width+0.9)
        line(path,ink(0xB97537),width+0.3)
        line(path,ink(0x79401D),width*0.8)
        line(path.offsetBy(dx:0,dy:width*0.12),ink(0xAF6026),width*0.53)
        line(path.offsetBy(dx:0,dy:width*0.19),ink(0xF1AA53),width*0.23)
    }

    func plate(_ box: CGRect, active: Bool, pressed: Bool, button: Bool = false) {
        let radius = min(button ? 7 : 11,box.width*0.21,box.height*0.21)
        let path = capsule(box,radius)
        line(path.offsetBy(dx:0,dy:0.7),ink(0x73300D,0.42),2)
        if active {
            wash(path,[ink(0xD6FFF0,0.84),ink(pressed ? 0x78DECD : 0x8DE6D5,0.80)])
            line(path,ink(0x073F42),3.9)
            line(path,ink(0x05A99C),2.1)
            line(capsule(box.insetBy(dx:1.9,dy:1.9),radius-1.9),ink(0xF3FFDA),1.1)
        } else {
            wash(path,[ink(0xFFF9DF,0.66),ink(0xFFF1C8,0.41),ink(0xFFE1A8,0.49)])
            line(path,ink(0xA55E23,0.57),1.15)
            line(capsule(box.insetBy(dx:0.93,dy:0.93),radius-0.93),ink(0xFFFFE8,0.86),1.35)
        }
    }

    func lift(_ plan: RailPlan) {
        let r = plan.liftWidth*0.42
        let rect = CGRect(x:plan.head.x-r,y:plan.head.y-r,width:2*r,height:plan.foot.y-plan.head.y+2*r)
        let rim = capsule(rect,r)
        line(rim,ink(0xFFF0B9),3)
        line(rim,ink(0x7D391A),1.8)
        wash(rim,[ink(0x442719),ink(0xA55F24),ink(0x562C14)],across:true)
        for x in [rect.minX+r*0.23,rect.maxX-r*0.23] {
            wash(capsule(CGRect(x:x-r*0.11,y:plan.head.y,width:r*0.22,height:plan.foot.y-plan.head.y),1),
                 [ink(0xCF7926),ink(0xFFDF86),ink(0xB95B22)],across:true)
        }
        let steps = max(2,Int((plan.foot.y-plan.head.y)/(r*0.83)))
        for j in 0...steps {
            let y = plan.head.y+(plan.foot.y-plan.head.y)*CGFloat(j)/CGFloat(steps)
            wash(capsule(CGRect(x:rect.midX-r*0.63,y:y-1.4,width:r*1.26,height:2.8),1),
                 [ink(0xFFE498),ink(0xCF7931),ink(0x7C3815)])
        }
    }

    func cradle(_ p: CGPoint, _ width: CGFloat) {
        let r = width*0.43
        let seat = capsule(CGRect(x:p.x-r,y:p.y+r*0.42,width:2*r,height:r*0.5),r*0.2)
        line(seat,ink(0x4D260E),1.8)
        wash(seat,[ink(0xFFF4A3),ink(0xEE991E),ink(0xC86517)])
    }

    func socket(_ p: CGPoint, plan: RailPlan) {
        let r = plan.clearance(p,limit:plan.stockRadius+0.5)
        let dx = plan.side ? plan.sway : 0, dy = plan.side ? 0 : plan.sway
        let ring = capsule(CGRect(x:p.x-r-dx,y:p.y-r-dy,width:2*(r+dx),height:2*(r+dy)),r)
        line(ring.offsetBy(dx:0,dy:0.55),ink(0xFFF4C4),2.2)
        line(ring,ink(0xAF6728),1.3)
        wash(ring,[ink(0x552A18),ink(0xA95620),ink(0xFFB953)])
    }
}
