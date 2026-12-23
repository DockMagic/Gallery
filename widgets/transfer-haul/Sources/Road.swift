import SwiftUI

func paint(_ n:Int)->Color {
    Color(red:Double(n>>16)/255,green:Double((n>>8)&255)/255,blue:Double(n&255)/255)
}
let ink = paint(0x101e30), gold = paint(0xffba50), paper = paint(0xfff1ce), steel = paint(0x25394c)

struct Road:View {
    var progress:Double
    var small = false
    var dimmed = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let k = min(w/(small ? 245 : 365), h/77)
            let cell = max(1.25,h*0.066)
            let pole = w - 5*cell
            ZStack(alignment:.topLeading){
                LinearGradient(colors:[paint(0xcb5962),paint(0xff9856),paint(0xffdb80)],startPoint:.top,endPoint:.bottom)
                Canvas { g,size in
                    func box(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ c:Int){
                        g.fill(Path(CGRect(x:x,y:y,width:a,height:b)),with:.color(paint(c)))
                    }
                    let d = h*0.54
                    g.fill(Path(ellipseIn:CGRect(x:w*0.76-d/2,y:h*0.09,width:d,height:d)),with:.color(paper))
                    for (x,y,l) in [(0.05,0.19,0.17),(0.18,0.23,0.14),(0.56,0.31,0.19),(0.73,0.34,0.14),(0.88,0.15,0.09)] {
                        box(w*x,h*y,w*l,h*0.019,0xffcb86)
                    }
                    func ridge(_ points:[(CGFloat,CGFloat)],_ c:Int){
                        var p = Path()
                        p.move(to:CGPoint(x:0,y:h))
                        for (x,y) in points {p.addLine(to:CGPoint(x:w*x,y:h*y))}
                        p.addLine(to:CGPoint(x:w,y:h))
                        g.fill(p,with:.color(paint(c)))
                    }
                    ridge([(0,0.37),(0.11,0.53),(0.21,0.46),(0.23,0.27),(0.29,0.27),(0.3,0.44),(0.44,0.61),(0.52,0.49),(0.55,0.35),(0.63,0.35),(0.64,0.48),(0.74,0.59),(0.92,0.44),(1,0.5)],0xc25b48)
                    ridge([(0,0.46),(0.12,0.65),(0.39,0.59),(0.53,0.71),(0.77,0.61),(0.84,0.51),(0.85,0.41),(0.89,0.41),(0.9,0.5),(1,0.32)],0x713c4b)
                    if !small {
                        for x in [0.046,0.94,0.965] {
                            let t = x == 0.965 ? h*0.19 : h*0.36
                            box(w*x,h*0.76-t,t*0.1,t,0x352d40)
                            for f in [-1.0,1.0] {
                                let y = h*0.76-t*(0.51+f*0.1)
                                box(w*x+t*f*0.18,y-t*0.23,t*0.08,t*0.29,0x352d40)
                                box(w*x+min(0,t*f*0.18),y,t*0.25,t*0.08,0x352d40)
                            }
                        }
                    }
                    box(0,h*0.74,w,h*0.26,0x303344)
                    box(0,h*0.74,w,h*0.024,0xffcc77)
                    for i in 0..<12 {box(w*CGFloat(i)/12,h*0.92,w/22,h*0.022,0xffd794)}
                    box(pole,h*0.14,max(0.8,cell*0.45),h*0.68,0x101928)
                    for row in 0..<3 {
                        for col in 0..<4 {
                            box(pole+CGFloat(col)*cell,h*0.14+CGFloat(row)*cell,cell+0.1,cell+0.1,
                                (row+col).isMultiple(of:2) ? 0x101928 : 0xfff6df)
                        }
                    }
                }
                Canvas { g,_ in
                    g.scaleBy(x:k,y:k)
                    func box(_ x:CGFloat,_ y:CGFloat,_ a:CGFloat,_ b:CGFloat,_ c:Int,_ r:CGFloat = 0){
                        g.fill(Path(roundedRect:CGRect(x:x,y:y,width:a,height:b),cornerRadius:r),with:.color(paint(c)))
                    }
                    let dark = 0x101928
                    box(0,58,142,5,dark,2)
                    box(4,38,130,10,dark)
                    box(1,3,88,38,dark,2)
                    box(2,4,86,34,0xffefc8,1)
                    if !small {
                        for i in 0..<20 {box(5+CGFloat(i)*4,6,1,30,0xf2d49e)}
                        box(91,2,3,36,0xb1bdba)
                    }
                    box(2,25,86,8,0xf57430)
                    box(2,33,86,4,0xb33824)
                    for x:CGFloat in [54,65] {
                        var p = Path()
                        p.move(to:.init(x:x,y:14));p.addLine(to:.init(x:x+7,y:24));p.addLine(to:.init(x:x,y:34))
                        g.stroke(p,with:.color(paint(0xffb02f)),lineWidth:6)
                    }
                    box(95,8,19,36,0xe74821,3)
                    box(98,13,24,30,0xff7427,3)
                    box(106,16,14,12,dark,2)
                    box(107,17,11,6,0x548294)
                    box(115,30,23,16,0xf95a20,3)
                    box(120,31,16,3,0xffab35)
                    box(132,36,6,5,0xfff7bb)
                    box(132,43,9,5,0xc9d2cc)
                    box(94,42,18,8,0x88979a,2)
                    for x:CGFloat in [15,32,82,123] {
                        for (r,c) in [(9.0,dark),(4.5,0xd5d4c6),(2.0,0x455561)] {
                            g.fill(Path(ellipseIn:CGRect(x:x-r,y:50-r,width:2*r,height:2*r)),with:.color(paint(c)))
                        }
                    }
                }
                .frame(width:142*k,height:64*k)
                .opacity(dimmed ? 0.45 : 1)
                .offset(x:w*0.04 + max(0,pole-cell-142*k-w*0.04)*progress,y:h*0.88-60*k)
                .animation(reduce ? nil : .easeOut(duration:0.35),value:progress)
            }
        }
    }
}
