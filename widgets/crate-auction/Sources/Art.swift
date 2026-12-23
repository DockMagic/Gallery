import SwiftUI

extension Color {
    init(_ rgb:Int) {
        self.init(red:Double(rgb>>16)/255,green:Double(rgb>>8&255)/255,blue:Double(rgb&255)/255)
    }
}
let ink = Color(0x291b15), cream = Color(0xffedc8), gold = Color(0xffc468), slate = Color(0x132b2b)

struct Timber: View {
    var brace:Bool = false
    var body:some View {
        Canvas { g,s in
            let w = s.width,h = s.height
            let a = min(w,h), t = max(2,a*0.12)
            func plank(_ x:CGFloat,_ y:CGFloat,_ width:CGFloat,_ height:CGFloat,_ light:Int,_ dark:Int) {
                let p = Path(CGRect(x:x,y:y,width:width,height:height))
                g.fill(p,with:.linearGradient(Gradient(colors:[Color(light),Color(dark)]),startPoint:.init(x:x,y:y),endPoint:.init(x:x,y:y+height)))
                g.stroke(p,with:.color(ink),lineWidth:1)
                for i in 1...7 {
                    let start = width * CGFloat(i*31%71)/100
                    g.fill(Path(CGRect(x:x+start,y:y+height*CGFloat(i)/9,width:width*0.23,height:0.55)),with:.color((i%2 == 0 ? cream : ink).opacity(0.25)))
                }
            }
            for i in 0..<4 { plank(0,h*CGFloat(i)/4,w,h/4,0xd18b48,0x995024) }
            if brace {
                for sign in [-1.0,1.0] {
                    var p = Path()
                    p.move(to:.init(x:t/2,y:h/2+sign*(h-t)/2))
                    p.addLine(to:.init(x:w-t/2,y:h/2-sign*(h-t)/2))
                    g.stroke(p,with:.color(ink),lineWidth:t+2)
                    g.stroke(p,with:.color(Color(0xd9934a)),lineWidth:t)
                    g.stroke(p,with:.color(Color(0xffcf7b)),lineWidth:t*0.45)
                }
            }
            for x in [0,w-t] { plank(x,0,t,h,0xfac072,0x9e5229) }
            for y in [0,h-t] {
                plank(0,y,w,t,0xffce82,0xb2612d)
                for x in [t/2,w-t/2] {
                    g.fill(Path(ellipseIn:CGRect(x:x-t*0.23,y:y+t*0.24,width:t*0.46,height:t*0.52)),with:.color(ink))
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:3))
    }
}

struct Harbor: View {
    var body:some View {
        Canvas { g,_ in
            func box(_ x:CGFloat,_ y:CGFloat,_ w:CGFloat,_ h:CGFloat,_ c:Color) {
                g.fill(Path(CGRect(x:x,y:y,width:w,height:h)),with:.color(c))
            }
            func line(_ x:CGFloat,_ y:CGFloat,_ u:CGFloat,_ v:CGFloat,_ d:CGFloat,_ c:Color) {
                var p = Path()
                p.move(to:.init(x:x,y:y)); p.addLine(to:.init(x:u,y:v))
                g.stroke(p,with:.color(c),lineWidth:d)
            }
            let haze = Color(0x748d88), iron = Color(0x284244)
            g.fill(Path(CGRect(x:0,y:0,width:500,height:230)),with:.linearGradient(Gradient(colors:[iron,Color(0x98aca1),Color(0xffdfa4),haze]),startPoint:.zero,endPoint:.init(x:0,y:225)))
            g.fill(Path(ellipseIn:CGRect(x:365,y:63,width:63,height:63)),with:.color(cream))
            for i in 0..<28 { box(CGFloat(i*19),CGFloat(132-i*13%32),19,62,haze.opacity(0.55)) }
            for x:CGFloat in [23,100] {
                line(x,166,x+12,69,7,iron)
                line(x+34,166,x+12,69,6,iron)
                line(x-20,109,x+85,51,6,iron)
                line(x-20,109,x+12,69,1.5,iron)
                line(x+85,51,x+12,69,1.5,iron)
                line(x+80,55,x+80,115,1,iron)
                box(x-4,87,29,16,iron)
                box(x+76,110,8,9,iron)
            }
            box(316,144,185,23,iron)
            line(311,139,328,163,9,iron)
            box(363,124,126,21,iron)
            for x:CGFloat in [391,438] {
                box(x,94,19,32,iron); box(x,100,19,7,Color(0xa35232))
                for k in 0..<9 {
                    let d = CGFloat(k)
                    g.fill(Path(ellipseIn:CGRect(x:x-7*d,y:85-4*d,width:18+d*2,height:11+d)),with:.color(iron.opacity(0.14)))
                }
            }
            line(342,145,342,83,3,iron)
            line(342,85,307,141,1,iron)
            for i in 0..<10 { box(369+CGFloat(i*12),131,6,6,gold) }
            for y:CGFloat in [113,148,166] {
                g.fill(Path(CGRect(x:0,y:y-18,width:500,height:36)),with:.linearGradient(Gradient(colors:[.clear,cream.opacity(0.46),.clear]),startPoint:.init(x:0,y:y-18),endPoint:.init(x:0,y:y+18)))
            }
            box(0,168,500,60,iron)
            for i in 0..<110 { box(CGFloat(i*71%500),CGFloat(169+i*17%46),CGFloat(5+i%28),1.5,cream.opacity(0.24)) }
            for x:CGFloat in [13,60,426,473] { box(x,155,14,65,ink); box(x-2,155,18,5,Color(0xa77550)) }
            box(0,195,500,26,ink)
            for i in 0..<4 { box(0,196+CGFloat(i*6),500,4,Color(0x885032)) }
        }.frame(width:500,height:220)
    }
}

func money(_ n:Int) -> String { "\(n) "+(n == 1 || n == -1 ? "coin" : "coins") }


struct Cargo:View {
    let amount:Int?
    let open:Bool
    let animate:Bool
    var body:some View {
        ZStack {
            Timber(brace:true)
            if let amount, amount > 0 {
                Canvas { g,s in
                    let w = s.width*0.42
                    let height = s.height * (0.10 + 0.43 * sqrt(CGFloat(amount)/290))
                    let x = s.width*0.48, y = s.height*0.88-height
                    let step = max(2,s.height*0.055)
                    for i in 0...Int(height/step) {
                        let top = y+height-CGFloat(i)*step
                        let p = Path(ellipseIn:CGRect(x:x,y:top-w*0.23,width:w,height:w*0.36))
                        g.fill(p,with:.linearGradient(Gradient(colors:[Color(0xbf6009),Color(0xffea70),Color(0xec9211)]),startPoint:.init(x:x,y:top),endPoint:.init(x:x+w,y:top)))
                        g.stroke(p,with:.color(ink),lineWidth:1)
                    }
                }
                .visualEffect { content, proxy in
                    content.offset(y:open ? -proxy.size.height*0.22 : 0)
                }
                .animation(animate ? .spring(duration:0.36,bounce:0.12) : nil,value:open)
            }
        }
    }
}
