import SwiftUI

func pigment(_ hex:Int,_ opacity:Double = 1) -> Color {
    Color(red:Double(hex >> 16)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex&255)/255,opacity:opacity)
}
let gold = pigment(0xefbd78), ivory = pigment(0xffedcc), dark = pigment(0x150e0c)

struct Painting:View {
    let b:Burn
    let t:Double
    var marks:[Mark] = []
    var large = false
    var body:some View {
        Canvas { g,size in
            let scale = min(size.width/150,size.height/300)
            g.translateBy(x:size.width/2,y:size.height-300*scale)
            g.scaleBy(x:scale,y:scale)
            func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double) -> Path {
                Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
            }
            func wash(_ path:Path,_ shades:[Int],_ x:Double,_ y:Double,_ u:Double,_ v:Double) {
                g.fill(path,with:.linearGradient(Gradient(colors:shades.map{pigment($0)}),startPoint:.init(x:x,y:y),endPoint:.init(x:u,y:v)))
            }
            func glow(_ y:Double,_ radius:Double,_ color:Int,_ strength:Double) {
                g.fill(oval(0,y,2*radius,2*radius),with:.radialGradient(Gradient(colors:[pigment(color,strength),pigment(color,0)]),center:.init(x:0,y:y),startRadius:0,endRadius:radius))
            }
            let brass = [0x56291a,0xd58936,0xffdf89,0x995121,0x31150e,0x180e0b,0x864729]
            let y = 217 - 142*b.left
            let sway = sin(t*3)*3+sin(t*5.7)*1.5
            let pulse = 0.94+0.04*sin(t*4.3)+0.02*sin(t*8)
            if b.lit {
                glow(y-23,large ? 168 : 112,0xb3410b,0.64*pulse)
                glow(y-31,73,0xff8615,0.7*pulse)
            } else {
                glow(64,122,0x657696,0.42)
                var moon = Path()
                moon.addArc(center:.init(x:0,y:60),radius:33,startAngle:.degrees(-75),endAngle:.degrees(15),clockwise:true)
                moon.addQuadCurve(to:.init(x:8.54,y:28.12),control:.init(x:-20,y:79))
                wash(moon,[0xfff8d7,0xc0bac0],0,30,0,92)
            }
            g.fill(oval(3,280,149,25),with:.color(.black.opacity(0.65)))
            wash(oval(0,273,100,23),brass,-50,0,50,0)
            wash(oval(0,261,47,36),brass,-22,0,22,0)
            wash(oval(0,244,138,40),brass,-69,0,69,0)
            wash(oval(0,240,140,25),[0x70301a,0xffdf88,0x763719,0xf0aa51],-70,0,70,0)
            wash(oval(0,240,132,20),[0x37160a,0xb46425,0x27100a],0,230,0,250)
            let w = large ? 32.0 : 42.0
            let wax = Path(roundedRect:CGRect(x:-w,y:y,width:2*w,height:244-y),cornerRadius:6)
            wash(wax,[0xac6237,0xf7d092,0xe0ab69,0xb4703d,0x69311e,0x3d1b14],-w,0,w,0)
            var layer = g
            layer.clip(to:wax)
            layer.fill(wax,with:.linearGradient(Gradient(colors:[pigment(0xffcd61,b.lit ? 0.95 : 0),.clear,pigment(0x190907,0.58)]),startPoint:.init(x:0,y:y),endPoint:.init(x:0,y:244)))
            let drip = t.truncatingRemainder(dividingBy:22)
            for (x,length) in [(-w+7,31.0),(-w+16,13),(w-8,44),(w-16,20),(-w+9,drip<4 ? 20+drip*14 : max(20,76-(drip-4)*9))] {
                let d = min(236-y,length)
                let path = Path(roundedRect:CGRect(x:x-4,y:y,width:8,height:d),cornerRadius:4)
                wash(path,[0xce8840,0xffdf99,0xb4672d],x-4,0,x+4,0)
            }
            if large && b.lit {
                for mark in marks {
                    if let date = b.mark(mark.minute), date > b.now {
                        let row = 217-142*b.end.timeIntervalSince(date)/b.end.timeIntervalSince(b.start)
                        wash(oval(0,max(y+9,row),24,3),[0x763c20,0x4d210e,0x8a4626],-12,0,12,0)
                    }
                }
            }
            wash(oval(0,y,2*w,14),b.lit ? [0xf5982c,0xfff5b3,0xffc251] : [0x603729,0xd0a679],0,y-7,0,y+7)
            g.fill(oval(0,y,w,7),with:.color(pigment(0x753113,0.58)))
            var wick = Path()
            wick.move(to:.init(x:0,y:y))
            wick.addQuadCurve(to:.init(x:-3,y:y-17),control:.init(x:3,y:y-9))
            g.stroke(wick,with:.color(pigment(0x241212)),lineWidth:5)
            if b.lit {
                func flame(_ width:Double,_ height:Double,_ colors:[Int]) {
                    let tip = CGPoint(x:sway-4,y:y-height*pulse)
                    var p = Path()
                    p.move(to:tip)
                    p.addCurve(to:.init(x:0,y:y-9),control1:.init(x:-width*0.45,y:y-40),control2:.init(x:-width*1.6,y:y-12))
                    p.addCurve(to:tip,control1:.init(x:width*1.35,y:y-8),control2:.init(x:width,y:y-35))
                    wash(p,colors,0,tip.y,0,y-9)
                }
                flame(large ? 18 : 26,70,[0xff7312,0xffca32,0xff9c13,0xdd4820])
                flame(large ? 11 : 16,55,[0xffdb59,0xffffdc,0xffffec,0xffb147])
            } else {
                g.fill(oval(-3,y-17,5,4),with:.color(.orange))
                for i in 0..<72 {
                    let a = Double(i)/3
                    func point(_ z:Double)->CGPoint { .init(x:-3+sin(z*0.37-t*1.6)*z*0.85,y:y-19-z*4) }
                    var p = Path()
                    p.move(to:point(a))
                    p.addLine(to:point(a+0.34))
                    g.stroke(p,with:.color(ivory.opacity(0.34-a*0.014)),style:StrokeStyle(lineWidth:3+a*0.35,lineCap:.butt))
                }
            }
        }.clipped()
    }
}
