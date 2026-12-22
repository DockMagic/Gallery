import SwiftUI

struct Delivery {
    let bay: CGRect
    let tray: CGRect
    let diameter: CGFloat
    let cup: CGFloat
    let launch: CGFloat
    let rest: CGFloat
    let star: CGPoint
    let starRadius: CGFloat

    init(_ m: MachineLayout) {
        bay = m.chamber
        let s = m.shelf
        let lip = min(4,s.height*0.26)
        tray = CGRect(x:s.minX+0.5,y:s.maxY-lip,width:max(0,s.width-1),height:lip)
        diameter = min(bay.width*0.80,bay.height*0.61,24)
        cup = min(diameter,(s.height-lip)*1.5,s.width*0.45)
        launch = bay.minY+diameter/2+0.55
        rest = tray.minY-diameter*0.45
        starRadius = min(bay.width*0.33,bay.height*0.29,9)
        star = CGPoint(x:bay.midX,y:max(bay.minY+starRadius*1.13+0.35,
                                         tray.minY-cup*0.58-starRadius))
    }

    func center(_ v: Vend) -> CGFloat { launch+(rest-launch)*v.fall }

    func starCenter(_ v: Vend) -> CGPoint {
        let y = center(v)
        return CGPoint(x:star.x,y:y+(star.y-y)*min(1,v.open))
    }

    func halves(_ v: Vend) -> [CGPoint] {
        let p = min(1,v.open)
        let low = tray.minY-cup*0.47
        let left = tray.minX+tray.width*0.26
        let right = tray.maxX-tray.width*0.26
        let x = bay.midX
        return [CGPoint(x:x+(left-x)*p,y:center(v)+(low-center(v))*p),
                CGPoint(x:x+(right-x)*p,y:center(v)+(low-center(v))*p-cup*0.48*sin(.pi*p))]
    }
}

extension Paint {
    static func dispense(_ g: inout GraphicsContext, _ slot: Delivery, _ active: Bool, _ v: Vend) {
        let d = slot.diameter
        guard d > 0 && slot.cup > 0 else { return }
        let x = slot.bay.midX
        let y = active ? slot.center(v) : slot.launch
        if !active || v.open == 0 {
            capsule(&g,CGRect(x:x-d/2,y:y-d/2,width:d,height:d),0,active ? -32*(1-v.fall)+v.jiggle(0)*20 : -32)
        } else {
            for (i,center) in slot.halves(v).enumerated() {
                let lid = i == 1
                var half = g
                let angle = lid ? 180*(1-min(v.open,1)) : 0
                half.place(center,slot.cup/32,angle)
                var bowl = Path()
                bowl.addArc(center:.zero,radius:14.5,startAngle:.zero,endAngle:.degrees(180),clockwise:false)
                bowl.closeSubpath()
                half.enamel(bowl,lid ? [0xFFF399,0xFF9910] : [0xFFA599,0xFF1F50])
                half.line(bowl,0xFFF4E1,1.4)
                let hole = Path(ellipseIn:CGRect(x:-14.5,y:-3,width:29,height:6))
                half.fill(hole,with:.color(toy(lid ? 0xE87715 : 0xB02144)))
                half.line(hole,0xFFF6D7,1.8)
            }
            var star = g
            let center = slot.starCenter(v)
            star.place(center,v.open*slot.starRadius/10,-24+24*v.burst)
            var path = Path()
            for i in 0..<10 {
                let a = Double(i) * Double.pi/5
                let r = i%2 == 0 ? 9.2 : 5.3
                let pt = CGPoint(x:sin(a)*r,y:-cos(a)*r)
                if i == 0 { path.move(to:pt) } else { path.addLine(to:pt) }
            }
            path.closeSubpath()
            star.line(path,0xFFF7C4,1.9)
            star.enamel(path,[0xFFF77B,0xFFAD09])
            let t = v.burst
            for (i,color) in [0x63FFDC,0xFFF595,0xFF89E1,0x71FAFF].enumerated() where t > 0 {
                var bit = g
                let outer = i == 0 || i == 3
                let direction = i < 2 ? -1.0 : 1.0
                let spread = 1-(1-t)*(1-t)
                let px = x+direction*(slot.bay.width/2-(outer ? 2.1 : 4.6))*spread
                let target = slot.bay.minY+(outer ? slot.bay.height*0.42 : 3.2)
                bit.place(CGPoint(x:px,y:slot.star.y+(target-slot.star.y)*spread),min(1,t*5),direction*25)
                bit.fill(CGRect(x:-1.05,y:-2.1,width:2.1,height:4.2).rim(0.6),with:.color(toy(color)))
            }
        }
        let lip = slot.tray.rim(slot.tray.height/2)
        g.enamel(lip,[0xFFFFFF,0xFFDC8B,0xFFA020])
    }
}
