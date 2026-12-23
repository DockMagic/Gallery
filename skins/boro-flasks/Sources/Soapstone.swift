import SwiftUI
import DockMagicKit

private struct Mineral {
    var seed: UInt64 = 7051
    mutating func pick(_ a: Double, _ b: Double) -> Double {
        seed = seed &* 6364136223846793005 &+ 1442695040888963407
        return a + (b-a) * Double(seed >> 32)/4294967296
    }
}

func stone(_ g: inout GraphicsContext, _ c: SkinContext, _ glasses: [Glass]) {
    let slab = CGRect(origin: .zero,size:c.size).pad(0.5)
    let rad = min(slab.width,slab.height)*0.20
    var random = Mineral()
    var face = slab.round(rad)
    var chips: [(Path,Double)] = []
    // Small conchoidal breaks on all four arrises.
    for edge in 0..<4 {
        let length = edge%2 == 0 ? slab.width : slab.height
        func point(_ x: CGFloat,_ y: CGFloat) -> CGPoint {
            switch edge {
            case 0: return CGPoint(x:slab.minX+x,y:slab.minY+y)
            case 1: return CGPoint(x:slab.maxX-y,y:slab.minY+x)
            case 2: return CGPoint(x:slab.maxX-x,y:slab.maxY-y)
            default: return CGPoint(x:slab.minX+y,y:slab.maxY-x)
            }
        }
        var x = rad + random.pick(0.14,0.70)*min(119,length-2*rad)
        while x < length-rad-10 {
            let width = min(random.pick(11,38),length-rad-x)
            let depth = random.pick(1.1,2.55)
            let centre = x + width*random.pick(0.31,0.71)
            func hollow(_ d: CGFloat) -> Path {
                var p = Path()
                p.move(to:point(x,0))
                p.addCurve(to:point(centre,d),control1:point(x+width*0.14,0),
                           control2:point(centre-width*0.12,d))
                p.addCurve(to:point(x+width,0),control1:point(centre+width*0.16,d),
                           control2:point(x+width*0.88,0))
                p.closeSubpath()
                return p
            }
            face.addPath(hollow(depth))
            chips.append((hollow(depth+random.pick(1.1,2.4)),random.pick(0.23,0.5)))
            x += width + random.pick(76,212)
        }
    }
    g.clip(to:face,style:FillStyle(eoFill:true))
    g.wash(slab.round(rad),[ink(0x54565b),ink(0x35393e),ink(0x46484d),ink(0x35373a)],slab.origin,CGPoint(x:slab.maxX,y:slab.maxY))
    g.line(slab.round(rad),ink(0x101318),5.8)
    g.line(slab.round(rad).offsetBy(dx:0,dy:1.7),ink(0xc6c6bd,0.63),2)
    g.line(slab.pad(3.1).round(rad-3),ink(0x151719,0.64),1.4)
    for (p,value) in chips {
        g.fill(p,with:.color(ink(0xb9b9ad,value)))
        g.line(p,ink(0x0d1417,0.52),0.85)
    }
    // Broken, flattened mineral inclusions. Batch by tone.
    let tones = [ink(0x0a1118,0.50),ink(0xb5bfbc,0.31),ink(0xf3e7cb,0.49),ink(0x121216,0.28)]
    var grit = Array(repeating:Path(),count:tones.count)
    for _ in 0..<Int(slab.width*slab.height/5) {
        let x = random.pick(0,slab.width), y = random.pick(0,slab.height)
        let t = Int(random.pick(0,4))
        let size = random.pick(0.5,2.8) * (random.pick(0,1)>0.91 ? 2.6 : 1)
        let h = size*random.pick(0.19,0.7), tilt = random.pick(-0.62,0.41)*size
        grit[t].move(to:CGPoint(x:x,y:y))
        grit[t].addLine(to:CGPoint(x:x+size*0.48,y:y+tilt*0.5-h*0.62))
        grit[t].addLine(to:CGPoint(x:x+size,y:y+tilt))
        grit[t].addLine(to:CGPoint(x:x+size*0.33,y:y+h*0.65+tilt*0.33))
        grit[t].closeSubpath()
    }
    for t in tones.indices { g.fill(grit[t],with:.color(tones[t])) }
    for v in glasses {
        let b = v.box
        for sign in [-1.0,1.0] {
            let delta = random.pick(0.22,0.34)*sign
            let u = v.side ? CGPoint(x:b.midX+b.width*0.44*sign,y:b.midY+b.height*delta)
                           : CGPoint(x:b.midX+b.width*delta,y:b.midY+b.height*0.44*sign)
            let end = v.side ? CGPoint(x:sign>0 ? slab.maxX : slab.minX,y:u.y+sign*6)
                             : CGPoint(x:u.x+sign*7,y:sign>0 ? slab.maxY : slab.minY)
            let seam = poly([u,end])
            g.line(seam.offsetBy(dx:1.4,dy:1),ink(0xcecdc1,0.5),1.8)
            g.line(seam,ink(0x0c1015,0.86),2.3)
        }
    }
    func socket(_ frame: CGRect?,_ hover: Bool,_ pressed: Bool) {
        guard let frame else { return }
        let d = min(frame.width,frame.height)
        let r = CGRect(x:frame.midX-d/2,y:frame.midY-d/2,width:d,height:d).pad(-0.9)
        let p = Path(ellipseIn:r)
        g.wash(p,[ink(0x06090e),ink(0x171d24),ink(0xa5a99f)],r.top,r.foot)
        let q = Path(ellipseIn:r.pad(2))
        g.wash(q, [ink(0x0b1217),pressed ? ink(0x402568) : hover ? ink(0x10484d) : ink(0x273238)],r.top,r.foot)
        g.line(q,hover || pressed ? ink(0xb87aff) : ink(0x6bb5b2,0.58),hover || pressed ? 2 : 0.95)
    }
    socket(c.pinButton,c.hoveredControl == .pin,c.pressedControl == .pin)
    socket(c.addButton,c.hoveredControl == .add,c.pressedControl == .add)
    socket(c.settingsButton,c.hoveredControl == .settings,c.pressedControl == .settings)
}
