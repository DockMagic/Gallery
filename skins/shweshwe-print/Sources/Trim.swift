import SwiftUI

struct Trim {
    let outer: CGRect
    let inner: CGRect
    let radius: CGFloat = 9
    let width: CGFloat
    init(_ r: CGRect, side: Bool, pressed: Bool) {
        let depth: CGFloat = side ? 1.75 : 2.55
        inner = r.insetBy(dx:side ? 1.9 : -1.65,dy:side ? 0.25 : 0.05)
        width = pressed ? depth*0.5 : depth
        outer = inner.insetBy(dx:-width,dy:-width)
    }

    // Carry the folds around each corner by measuring along the binding.
    func draw(_ g: inout GraphicsContext) {
        let r = outer
        let rad = min(radius,min(r.width,r.height)/2)
        let run = r.width-2*rad
        let rise = r.height-2*rad
        let bend = rad*CGFloat.pi/2
        let length = 2*(run+rise)+4*bend
        let n = max(4,Int((length/3.6).rounded()))
        let step = length/CGFloat(n)
        func at(_ distance: CGFloat, _ inset: CGFloat) -> CGPoint {
            var u = distance
            for i in 0..<4 {
                let line = i%2 == 0 ? run : rise
                if u <= line+bend || i == 3 {
                    let a = CGFloat(i)*CGFloat.pi/2
                    let t = a+max(0,u-line)/rad
                    let x = i==0 || i==3 ? r.minX+rad : r.maxX-rad
                    let y = i<2 ? r.minY+rad : r.maxY-rad
                    let d = min(line,u)
                    return CGPoint(x:x+cos(a)*d+sin(t)*(rad-inset),
                                   y:y+sin(a)*d-cos(t)*(rad-inset))
                }
                u -= line+bend
            }
            return .zero
        }
        g.fill(Path(roundedRect:r,cornerRadius:rad),with:.color(Color(red:0.5,green:0.16,blue:0.08)))
        let gradient = Gradient(colors:[0x4d160c,0x983019,0xe56434,0xffb579,0x7e2813].map(dye))
        for i in 0..<n {
            let d = CGFloat(i)*step
            var p = Path()
            p.move(to:at(d,0))
            p.addLine(to:at(d+step/2,0))
            p.addLine(to:at(d+step,0))
            p.addLine(to:at(d+step,width+0.45))
            p.addLine(to:at(d,width+0.45))
            p.closeSubpath()
            g.fill(p,with:.linearGradient(gradient,startPoint:at(d,0),endPoint:at(d+step,0)))
        }
        g.fill(Path(roundedRect:inner,cornerRadius:rad-width),with:.color(dye(0x37150e)))
    }
}
