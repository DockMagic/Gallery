import SwiftUI

// The timeline runs only for a newly completed check.
struct Strike {
    var scale:CGFloat = 1
    var tilt:Double = 0
    var pressure:CGFloat = 0
    var wet:CGFloat = 0.28
    var spread:CGFloat = 0.32
}

struct WornInk:View {
    let ink:Color
    let radius:CGFloat
    let thickness:CGFloat
    var body:some View {
        Canvas { ctx,size in
            let w=size.width, h=size.height
            var seed:UInt64=79283
            func random()->CGFloat {
                seed=seed &* 6364136223846793005 &+ 1
                return CGFloat(seed >> 32)/4294967296
            }
            // Dry fibres pick up less ink across the entire impression.
            let grain=max(0.45,min(1.2,h/78))
            var pores=Path()
            for _ in 0..<Int(w*h*0.32/(grain*grain)) {
                let r=(0.22+random())*grain
                pores.addEllipse(in:CGRect(x:w*random(),y:h*random(),width:r,height:r*0.76))
            }
            ctx.fill(pores,with:.color(.black.opacity(0.49)))
            // Break up the rails with larger flakes, staying clear of type.
            for edge in 0..<4 {
                let across=edge<2
                let length=across ? w : h
                for _ in 0..<Int(length*0.58) {
                    let a=radius+random()*max(0,length-2*radius)
                    let t=random()*thickness*1.25
                    let x=across ? a : (edge==2 ? t : w-t)
                    let y=across ? (edge==0 ? t : h-t) : a
                    let r=thickness*(0.13+0.47*random())
                    let l=r*(1+random()*2.4)
                    let dx=across ? l : r,dy=across ? r : l
                    ctx.fill(Path(ellipseIn:CGRect(x:x-dx,y:y-dy,width:2*dx,height:2*dy)),with:.color(.black.opacity(0.25+0.73*random())))
                }
            }
        }.blendMode(.destinationOut).allowsHitTesting(false)
    }
}

struct InkDust:View {
    let ink:Color
    var body:some View {
        Canvas { ctx,s in
            var p=Path()
            for i in 1...max(1,Int((s.width+s.height)*0.85)) {
                let n=Double(i)
                let x=abs(sin(n*49.13)*113).truncatingRemainder(dividingBy:1)
                let y=abs(cos(n*5.39)*53).truncatingRemainder(dividingBy:1)
                let r=min(1.35,0.36+s.height*0.012)*abs(sin(n*14.2))
                let a=i%4<2 ? x*s.width : (i%4==2 ? x*6 : s.width-x*6)
                let b=i%4>=2 ? y*s.height : (i%4==0 ? y*6 : s.height-y*6)
                p.addEllipse(in:CGRect(x:a,y:b,width:r,height:r))
            }
            ctx.fill(p,with:.color(ink.opacity(0.65)))
        }.allowsHitTesting(false)
    }
}
