import SwiftUI

extension Color {
    init(gilt hex: Int) {
        self.init(red: Double((hex >> 16) & 255)/255,
                  green: Double((hex >> 8) & 255)/255,
                  blue: Double(hex & 255)/255)
    }
}

enum Silk {
    // Half a woven palmette with a recurved stem. Put both halves on one
    // path so each row can pick up a different angle of the satin sheen.
    static let damask: Path = {
        var p = Path()
        func move(_ x: Double,_ y: Double) { p.move(to: CGPoint(x:x,y:y)) }
        func curve(_ a: Double,_ b: Double,_ c: Double,_ d: Double,_ x: Double,_ y: Double) {
            p.addCurve(to: CGPoint(x:x,y:y),control1: CGPoint(x:a,y:b),control2: CGPoint(x:c,y:d))
        }
        move(0,-12)
        curve(1,-10,5,-8,0,0)
        curve(0,-4,0,-9,0,-12)
        move(0,3)
        curve(3,-5,5,-8,10,-7)
        curve(6,-6,9,-4,5,-2)
        curve(7,-2,7,-1,8,-1)
        curve(5,1,3,-1,0,5)
        move(0,7)
        curve(3,1,10,5,10,-2)
        curve(10,-8,16,-7,15,-1)
        curve(14,2,11,0,12,-2)
        curve(14,-5,11,-5,11,-1)
        curve(11,6,3,4,0,10)
        move(1,11)
        curve(5,6,10,8,15,2)
        curve(14,8,8,10,7,8)
        curve(7,10,3,9,1,11)
        move(3,-12)
        curve(7,-10,12,-11,16,-7)
        curve(9,-9,8,-6,3,-12)
        var whole = p
        whole.addPath(p,transform:CGAffineTransform(scaleX:-1,y:1))
        return whole
    }()

    static func draw(_ g: inout GraphicsContext, size: CGSize, side: Bool) {
        var wall = g
        let w = side ? size.height : size.width
        let h = side ? size.width : size.height
        if side {
            wall.translateBy(x:h,y:0)
            wall.rotate(by:.degrees(90))
        }
        let rect = Path(CGRect(x:0,y:0,width:w,height:h))
        let base = [0x37040d,0x840e24,0x590613,0x740818,0x420511,0x900f25,0x520411]
        wall.fill(rect,with:.linearGradient(Gradient(colors:base.map{ Color(gilt:$0) }),
                                             startPoint:.zero,endPoint:CGPoint(x:158,y:42),
                                             options:.mirror))
        let row = min(32,max(20,h/3))
        let count = Int(ceil(h/row))
        for j in 0...count {
            let y = 4 + CGFloat(j)*(h-8)/CGFloat(count)
            var x = j.isMultiple(of:2) ? 1.0 : -15.0
            var i = 0
            var pattern = Path()
            while x < w+24 {
                let phase = Double(i*17+j*23)
                let width = row*(1.34+0.11*cos(phase*1.3))
                let height = row*(1.03+0.11*sin(phase*2.1))
                let warp = CGAffineTransform(translationX:x,y:y+1.2*sin(phase))
                    .rotated(by:0.13*sin(phase*0.82))
                    .scaledBy(x:width/32,y:height/24)
                pattern.addPath(damask, transform:warp)
                x += width + 1.3*sin(phase*1.9)
                i += 1
            }
            wall.fill(pattern.offsetBy(dx:0.45,dy:0.7),with:.color(Color(gilt:0x26020a).opacity(0.65)))
            let silk = [0xe8464b,0x9f182c,0xec5153,0x910c23].map { Color(gilt:$0).opacity(0.73) }
            wall.fill(pattern,with:.linearGradient(Gradient(colors:silk),
                         startPoint:.zero,endPoint:CGPoint(x:99,y:-21),options:.mirror))
        }
        // Narrow warp threads follow the hanging fabric.
        var threads = Path()
        for i in 0..<Int(w) {
            threads.move(to:CGPoint(x:i,y:0))
            threads.addLine(to:CGPoint(x:CGFloat(i),y:h))
        }
        wall.stroke(threads,with:.color(.black.opacity(0.19)),lineWidth:0.38)
        let rail = min(2.3,h*0.031)
        for y in [CGFloat(0),h-rail] {
            let mould = Path(CGRect(x:0,y:y,width:w,height:rail))
            let colors = [0x60270b,0xffdb87,0xb47622,0x431b07].map { Color(gilt:$0) }
            wall.fill(mould,with:.linearGradient(Gradient(colors:colors),
                      startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:y+rail)))
        }
    }
}
