import SwiftUI

let pine = Color(red:0.075,green:0.215,blue:0.19)
let paper = Color(red:1,green:0.948,blue:0.817)
let rust = Color(red:0.69,green:0.225,blue:0.106)
let wheat = Color(red:0.94,green:0.69,blue:0.36)
let umber = Color(red:0.28,green:0.135,blue:0.067)

struct BagDrawing: View, Animatable {
    var level: Double
    var scoop: Double
    var drop: Double
    var simplified = false
    var animatableData: AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(level,.init(scoop,drop)) }
        set { level = newValue.first; scoop = newValue.second.first; drop = newValue.second.second }
    }
    var body: some View {
        Canvas { g,size in
            let k = min(size.width/100,size.height/144)
            guard k > 0 else { return }
            g.translateBy(x:(size.width-100*k)/2,y:(size.height-144*k)/2)
            g.scaleBy(x:k,y:k)
            let small = k < 0.45
            func poly(_ vertices:[Double]) -> Path {
                var p = Path()
                for i in stride(from:0,to:vertices.count-1,by:2) {
                    let pt = CGPoint(x:vertices[i],y:vertices[i+1])
                    if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                }
                p.closeSubpath()
                return p
            }
            func shade(_ path:Path,_ colors:[Color],_ a:CGFloat,_ b:CGFloat) {
                g.fill(path,with:.linearGradient(Gradient(colors:colors),startPoint:.init(x:a,y:0),endPoint:.init(x:b,y:0)))
            }
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double) -> Path {
                Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
            }
            func box(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ r:Double) -> Path {
                Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r)
            }
            if simplified {
                let outline = poly([10,6,90,6,88,21,98,37,98,132,90,141,10,141,2,132,2,37,12,21])
                g.fill(outline,with:.color(paper))
                g.fill(box(9,4,82,16,4),with:.color(wheat))
                g.fill(box(13,18,74,7,2),with:.color(umber))
                let window = box(13,35,74,94,8)
                g.fill(window,with:.color(Color(red:0.13,green:0.06,blue:0.03)))
                if level > 0 {
                    let rise = abs(sin(drop * .pi)) * 36
                    let height = max(11,94*level)
                    g.drawLayer { layer in
                        layer.clip(to:window)
                        layer.fill(box(13,129-height-rise,74,height,4),with:.color(Color(red:1,green:0.55,blue:0.11)))
                        layer.fill(box(13,129-height-rise,74,7,2),with:.color(wheat))
                    }
                }
            } else {
                g.fill(oval(3,130,94,12),with:.color(.black.opacity(0.26)))
                shade(poly([12,9,88,9,96,33,96,129,87,137,6,137,4,39]),[wheat,umber,wheat,umber],76,98)
                shade(poly([13,10,82,10,86,35,84,125,88,136,5,136,8,119,5,39]),[wheat,paper,wheat,paper.opacity(0.85),wheat],4,87)
                g.fill(poly([86,35,89,16,96,35,91,29,91,120,96,128,84,124]),with:.color(umber.opacity(0.38)))
                g.fill(poly([5,136,16,126,75,126,87,136]),with:.color(umber.opacity(0.22)))
                g.fill(poly([9,19,87,19,85,23,10,23]),with:.color(umber.opacity(0.6)))
                shade(box(8,4,82,15,3),[rust,.orange,rust],8,90)
                if !small {
                    for i in 0..<18 { g.fill(box(11+Double(i)*4.3,6,1.5,8,0.7),with:.color(umber.opacity(0.35))) }
                    g.fill(box(9,16,80,1.6,0.8),with:.color(paper.opacity(0.7)))
                    for i in 0..<90 {
                        let x = Double((i*37)%76)+8
                        let y = Double((i*53)%107)+25
                        g.fill(oval(x,y,1.6,0.65),with:.color(umber.opacity(0.22)))
                    }
                }
                let ink = small ? rust : pine
                g.fill(oval(34,39,23,13),with:.color(ink))
                g.fill(oval(38,35,15,14),with:.color(ink))
                for (x,y) in [(26,32),(35,25),(46,25),(56,32)] { g.fill(oval(Double(x),Double(y),9,11),with:.color(ink)) }
                if !small {
                    for x in [13.0,67.0] { g.fill(box(x,42,11,3,1.5),with:.color(rust)) }
                }
                let top = small ? 54.0 : 59.0
                let cut = box(14,top,63,121-top,12)
                g.fill(box(11,top-3,69,128-top,14),with:.color(paper))
                g.stroke(cut,with:.color(umber),lineWidth:4)
                shade(cut,[.black,umber,.black],14,77)
                g.drawLayer { layer in
                    layer.clip(to:cut)
                    let d = small ? 19.0 : 10.5
                    let bounce = abs(sin(drop * .pi))
                    let edge = 121 - (121-top)*level
                    if level > 0 {
                        for row in 0..<Int(80/d)+2 {
                            for col in 0..<Int(75/d)+2 {
                                let seed = Double((row*43+col*19+col*row)%13)/13
                                let x = 9 + Double(col)*d + Double(row%2)*d*0.5
                                let y = edge + Double(row)*d*0.81 - d*seed*0.32 - bounce*(18+seed*22)
                                let pellet = box(x,y,d*0.94,d*0.93,d*0.38)
                                let gold = seed > 0.52 ? wheat : Color.orange
                                layer.fill(pellet,with:.linearGradient(Gradient(colors:[gold,rust,umber]),startPoint:.init(x:x,y:y),endPoint:.init(x:x+d*0.3,y:y+d)))
                                layer.fill(oval(x+d*0.18,y+d*0.15,d*0.47,d*0.23),with:.color(paper.opacity(0.55)))
                            }
                        }
                    }
                    layer.fill(poly([22,55,32,55,25,124,15,124]),with:.color(.white.opacity(0.13)))
                }
            }
            let t = abs(sin(.pi*scoop))
            if t > 0.001 {
                g.drawLayer { s in
                    s.opacity = min(1,t*6)
                    s.translateBy(x:36,y:54+46*t)
                    s.rotate(by:.degrees(-40+32*t))
                    s.fill(box(7,-8,49,13,6),with:.color(pine))
                    s.fill(box(9,-8,45,4,2),with:.color(.mint))
                    s.fill(box(-28,-12,50,32,14),with:.linearGradient(Gradient(colors:[.white,.gray,.white,pine]),startPoint:.init(x:-28,y:0),endPoint:.init(x:22,y:0)))
                    s.fill(oval(-28,-17,50,17),with:.color(.white))
                    s.fill(oval(-24,-14,42,11),with:.color(pine))
                }
            }
        }.clipped()
    }
}
struct SackArt: View {
    let level:Double
    let day:Int
    let event:Int
    var simplified = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var fall = 0.0
    @State private var dip = 0.0
    var body: some View {
        BagDrawing(level:level,scoop:dip,drop:fall,simplified:simplified)
            .animation(reduced ? nil : .easeInOut(duration:0.66),value:level)
            .onChange(of:day) { _,_ in
                if !reduced && level > 0 { withAnimation(.easeInOut(duration:0.76)) { fall += 1 } }
            }
            .onChange(of:event) { _,_ in
                if !reduced { withAnimation(.easeInOut(duration:0.95)) { dip += 1 } }
            }
    }
}
