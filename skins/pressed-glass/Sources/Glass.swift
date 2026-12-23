import SwiftUI

extension GraphicsContext {
    mutating func pane(_ p: Path, _ colors: [Int], _ from: CGPoint, _ to: CGPoint) {
        fill(p,with:.linearGradient(Gradient(colors:colors.map { Color(glass:$0) }),startPoint:from,endPoint:to))
    }
    mutating func facet(_ color: Int, _ alpha: Double, _ points: CGPoint...) {
        var path = Path()
        path.addLines(points)
        path.closeSubpath()
        fill(path,with:.color(Color(glass:color,alpha)))
    }
    mutating func line(_ p: Path, _ color: Int, _ alpha: Double, _ width: CGFloat) {
        stroke(p,with:.color(Color(glass:color,alpha)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }

    mutating func diamonds(_ size: CGSize, _ s: CGFloat) {
        let dx = 16.2*s
        let dy = 6.7*s
        for j in -1...Int(size.height/dy)+1 {
            for i in -1...Int(size.width/dx)+1 {
                let k = i+j*719
                let cut = Diamond(i,j,s)
                let top = cut.top, bottom = cut.bottom, l = cut.left, r = cut.right
                let peak = cut.peak, f = cut.f
                let light = variation(k)
                facet(0xfffaf1,0.34+0.63*light,l,top,peak)
                facet(0xff93ae,0.45+0.5*f,top,r,peak)
                facet(0x943255,0.49+0.47*f,r,bottom,peak)
                facet(0xffeff9,0.25+0.62*f,bottom,l,peak)
                facet(0xfffcf4,0.5+light*0.5,peak,l.to(bottom,0.26),l.to(peak,0.25))
                facet(0xbd4666,0.42,l,top,l.to(peak,0.28))
                facet(0xffeced,0.68,bottom,peak.to(bottom,0.23),bottom.to(r,0.36))
            }
        }
    }

    mutating func bar(_ size: CGSize, side: Bool) {
        let s = (side ? size.width : size.height)/76
        guard s > 0, size.width > 0, size.height > 0 else { return }
        let plate = Press.bar(size,unit:s)
        let box = plate.bounds
        let from = CGPoint(x:box.minX,y:box.minY)
        let to = side ? CGPoint(x:box.maxX,y:0) : CGPoint(x:0,y:box.maxY)
        pane(plate.lip,[0xffcdcf,0xe584a2,0xffb4c4,0xc05779,0xf6a3b6],from,to)
        var inside = self
        inside.clip(to:plate.lip)
        inside.diamonds(size,s)
        inside.line(plate.lip,0x8e3c5c,0.53,1.6*s)
        inside.line(plate.lip,0xfff8e9,0.64,1.1*s)
        line(plate.lip,0xad566a,0.72,1.0*s)
    }

    mutating func dish(_ mold: Press, unit s: CGFloat, seed: Int) {
        let p = mold.lip
        let box = mold.bounds
        let from = CGPoint(x:box.midX,y:box.minY)
        let to = CGPoint(x:box.midX,y:box.maxY)
        pane(p,[0xc36b83,0x9f4261,0xc4617d],from,to)
        for (i,l) in mold.lobes.enumerated() {
            let bright = variation(i+seed)
            let lean = 0.34+variation(i+seed+201)*0.27
            let a = l.a, b = l.b, u = l.u, v = l.v
            let foot = u.to(v,lean)
            let tip = l.crest
            let ridge = tip.to(foot,0.48)
            let left = a.to(u,0.36)
            let right = b.to(v,0.38)

            // Rounded edge, glass body and a darker refracted pool at its foot.
            pane(l.flute,[0xfff7fb,0xffd7e2,0xf79fb8,0xc65a7b,0xffd4de],tip,foot)
            facet(0x963855,0.78,a,u,foot,ridge)
            facet(0x8b284d,0.82,b,v,foot,ridge)
            facet(0xffc7d7,0.93,left,tip,right,foot)
            facet(0xfff5f9,0.84,left,tip,ridge,foot)
            facet(0xd95383,0.72,tip,right,foot,ridge)
            facet(0xfff0f7,0.75,b.to(v,0.62),v,foot)
            facet(0xfffcff,0.58+0.38*bright,a.to(tip,0.22),tip,foot.to(left,0.35))

            // A broad V of deep rose anchors the join between neighbouring scoops.
            let prev = mold.lobes[(i+mold.lobes.count-1)%mold.lobes.count]
            let joint = a.to(u,0.28)
            facet(0x852441,0.83,a,u.to(prev.u,0.18),u.to(v,0.18))
            facet(0xffcedb,0.93,joint,u,u.to(v,0.12))
            var shine = Path()
            shine.move(to:a.to(tip,0.26))
            shine.addQuadCurve(to:tip.to(b,0.40),control:tip.to(foot,-0.24))
            shine.addQuadCurve(to:a.to(tip,0.26),control:tip.to(foot,0.57))
            fill(shine,with:.color(Color(glass:0xfffcff,0.78+0.2*bright)))
        }
        line(p,0x8e314f,0.76,1.1*s)
        fill(mold.face,with:.color(Color(glass:0xfff1f1)))
    }

    mutating func socket(_ rect: CGRect, active: Bool, down: Bool) {
        let size = min(rect.width,rect.height)
        let box = rect.insetBy(dx:-1.4,dy:-1.4)
        let p = Path(ellipseIn:box)
        let top = CGPoint(x:box.midX,y:box.minY)
        let base = CGPoint(x:box.midX,y:box.maxY)
        pane(p,[0x9e4356,0xf5a8b5,0xffe7db,0xfff7ec],top,base)
        line(p,0xae4c65,0.86,1)
        let well = Path(ellipseIn:box.insetBy(dx:size*0.095,dy:size*0.095))
        fill(well,with:.color(Color(glass:down ? 0xf9b4be : active ? 0xfffaf3 : 0xffe8e5)))
        line(well,0xfff6ed,0.9,1.35)
    }
}

struct Diamond {
    let top, bottom, left, right, peak: CGPoint
    let f: CGFloat

    init(_ i:Int, _ j:Int, _ s:CGFloat) {
        func node(_ i:Int, _ j:Int) -> CGPoint {
            let n = j*703+i
            let x = CGFloat(i)+(j&1 == 1 ? 0.5 : 0)
            return CGPoint(x:16.2*s*(x+0.25*(variation(n+56)-0.5)),y:6.7*s*(CGFloat(j)+0.33*(variation(n)-0.5)))
        }
        let k = i+j*719
        top = node(i,j-1)
        bottom = node(i,j+1)
        left = node(i-(j&1),j)
        right = node(i+1-(j&1),j)
        f = variation(k+9)
        peak = top.to(bottom,0.29+0.39*variation(k+33)).shift((f-0.5)*3*s,0)
    }
}
