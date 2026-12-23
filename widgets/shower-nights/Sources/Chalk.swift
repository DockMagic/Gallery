import SwiftUI

let paper = Color(red:0.065,green:0.073,blue:0.114)
let butter = Color(red:1,green:0.86,blue:0.49)
let mint = Color(red:0.51,green:0.93,blue:0.8)
let rose = Color(red:1,green:0.65,blue:0.64)
let blue = Color(red:0.61,green:0.8,blue:1)
let cream = Color(red:1,green:0.965,blue:0.86)
extension Peak {
    var tint:Color {fraction < 0.25 ? mint : fraction < 0.6 ? butter : rose}
}
struct Paper:View {
    var body:some View {
        Canvas { g,s in
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.color(paper))
            var seed:UInt64 = 17
            func rand()->Double {seed = seed &* 48271 % 2147483647;return Double(seed)/2147483647}
            var grain = Path()
            for _ in 0..<Int(s.width*s.height/22) {
                grain.addRect(CGRect(x:rand()*s.width,y:rand()*s.height,width:rand()*2,height:0.8))
            }
            g.fill(grain,with:.color(cream.opacity(0.11)))
        }
    }
}
func line(_ g:inout GraphicsContext,_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:Double) {
    var path = Path()
    path.move(to:a);path.addLine(to:b)
    g.stroke(path,with:.color(color),style:StrokeStyle(lineWidth:width,lineCap:.round))
}
func star(_ g:inout GraphicsContext,_ x:Double,_ y:Double,_ r:Double,_ color:Color) {
    var p = Path()
    for i in 0..<10 {
        let a = Double(i)*0.628 - 1.38
        let radius = i%2 == 0 ? r : r*0.48
        let pt = CGPoint(x:x+radius*cos(a),y:y+radius*sin(a))
        if i == 0 {p.move(to:pt)} else {p.addLine(to:pt)}
    }
    p.closeSubpath()
    g.fill(p,with:.color(color))
    if r>2 {
        var layer = g
        layer.clip(to:p)
        for j in 0..<Int(r*4) {
            let u = x+r*sin(Double(j)*43.6),v=y+r*cos(Double(j)*31.9)
            line(&layer,CGPoint(x:u,y:v),CGPoint(x:u+2,y:v-1),j%2==0 ? paper.opacity(0.36) : cream.opacity(0.65),0.9)
        }
    }
    g.stroke(p,with:.color(cream.opacity(0.74)),lineWidth:min(1,r/5))
}
struct Moon:View {
    let peak:Peak
    var body:some View {
        Canvas {g,s in
            let r = min(s.width,s.height)*0.39
            g.translateBy(x:s.width/2,y:s.height/2)
            let disk = Path(ellipseIn:CGRect(x:-r,y:-r,width:r*2,height:r*2))
            g.fill(disk,with:.color(Color(red:0.22,green:0.25,blue:0.38)))
            g.stroke(disk,with:.color(peak.tint),lineWidth:min(3,max(1.6,r*0.26)))
            g.clip(to:disk)
            let side:Double = sine(peak.angle)>0 ? 1 : -1
            for i in -Int(r*2)...Int(r*2) {
                let y = Double(i)/2
                let x = side*sqrt(max(0,r*r-y*y))
                line(&g,CGPoint(x:x,y:y),CGPoint(x:x*(1-2*peak.fraction),y:y),i%4 == 0 ? Color(red:1,green:0.90,blue:0.64) : butter,1.1)
            }
            for j in 0..<Int(r*r/3) {
                let x = r*sine(Double(j)*137.54)
                let y = r*sine(Double(j)*71.27)
                line(&g,CGPoint(x:x,y:y),CGPoint(x:x+1.2,y:y-0.6),cream.opacity(0.18),0.85)
            }
            for (x,y,k) in [(-0.4,-0.3,0.24),(0.28,0.47,0.29),(0.5,-0.42,0.13),(-0.52,0.26,0.11)] {
                g.fill(Path(ellipseIn:CGRect(x:(x-k)*r,y:(y-k)*r,width:k*r*2,height:k*r*2)),with:.color(paper.opacity(0.16)))
            }
        }
    }
}

extension Peak {
    var radiant:String {
        switch name {
        case "Quadrantids": return "Boötes"
        case "Lyrids": return "Lyra"
        case "Eta Aquariids", "S. Delta Aquariids": return "Aquarius"
        case "Perseids": return "Perseus"
        case "Orionids": return "Orion"
        case "Leonids": return "Leo"
        case "Geminids": return "Gemini"
        case "Ursids": return "Ursa Minor"
        default: return name
        }
    }
    var radius:Double { 3 + sqrt(Double(rate)) }
    var rotation:Double {Double(name.utf8.reduce(0){$0+Int($1)}%65)*0.01745}
}
func crayon(_ g:inout GraphicsContext,_ a:CGPoint,_ b:CGPoint,_ color:Color,_ width:Double) {
    let dx = b.x-a.x, dy = b.y-a.y
    let steps = max(1,Int(hypot(dx,dy)/2))
    line(&g,a,b,color.opacity(0.4),width)
    var dust = Path()
    for i in 0..<steps {
        let k = Double(i), t = k/Double(steps)
        let x = a.x+t*dx, y = a.y+t*dy
        let d = sin(k*21.2+Double(a.x))*width*0.38
        if i%6 != 3 {
            line(&g,CGPoint(x:x+d,y:y),CGPoint(x:x+dx/Double(steps),y:y+dy/Double(steps)+d),color.opacity(0.9),width*0.67)
        }
        dust.addEllipse(in:CGRect(x:x+d*3,y:y+sin(k*12.1)*width,width:0.9,height:0.85))
    }
    g.fill(dust,with:.color(color.opacity(0.7)))
}
func flight(_ time:Double,_ i:Int)->Double {
    min(1,max(0,(time-Double(i)*0.1)/0.6))
}
struct Shower:View,Animatable {
    let rotation:Double
    var time:Double
    var animatableData:Double {get{time} set{time=newValue}}
    var body:some View {
        Canvas {g,s in
            let w = s.width, h = s.height
            let origin = CGPoint(x:w/2,y:h/2)
            let scale = min(w,h)
            let r = min(6,scale*0.085)
            let colors = [butter,mint,rose,blue,butter]
            for i in 0..<5 {
                let t = flight(time,i)
                guard t>0 else {continue}
                let angle = rotation + [0.16,2.62,5.35,1.42,3.76][i]
                let dx = w*cos(angle)*0.43, dy = h*sin(angle)*0.41
                func point(_ k:Double)->CGPoint {CGPoint(x:w/2+dx*k,y:h/2+dy*k)}
                let head = point(t)
                let thickness = min(2.6,max(0.85,scale*0.039))
                crayon(&g,origin,head,colors[i].opacity(0.28),thickness*0.44)
                crayon(&g,point(t*0.34),head,colors[i],thickness*0.55)
                crayon(&g,point(t*0.68),head,colors[i],thickness)
                line(&g,point(t*0.86),head,cream,thickness*0.65)
                star(&g,head.x,head.y,min(3.3,scale*0.058),colors[i])
            }
            g.fill(Path(ellipseIn:CGRect(x:w/2-r,y:h/2-r,width:r*2,height:r*2)),with:.color(paper))
            for sign in [-1.0,1.0] {
                crayon(&g,CGPoint(x:w/2-r,y:h/2-r*sign),CGPoint(x:w/2+r,y:h/2+r*sign),cream,min(2.5,max(1,r/2)))
            }
        }
    }
}
struct Sky:View {
    let peak:Peak
    let fly:Bool
    var label = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var end = true
    var body:some View {
        VStack(spacing:0) {
            ZStack {
                Canvas {g,s in
                    let w=s.width,h=s.height
                    guard min(w,h)>13 else {return}
                    for i in 0..<Int(w*h/90) {
                        let x = 3+(w-6)*Double(i*73%101)/101
                        let y = 3+(h-6)*Double(i*37%97)/97
                        if i%9==0 {star(&g,x,y,2.4,blue)}
                        else {line(&g,CGPoint(x:x,y:y),CGPoint(x:x+0.7,y:y-0.5),cream.opacity(0.5),1.25)}
                    }
                }
                Shower(rotation:peak.rotation,time:end || reduce ? 1 : 0)
            }
            if label {Text(peak.radiant).font(chalk(11)).foregroundStyle(butter)}
        }
        .task(id:fly) {
            guard fly && !reduce else {if !end {end=true};return}
            end=false
            try? await Task.sleep(for:.milliseconds(30))
            guard !Task.isCancelled else {return}
            withAnimation(.linear(duration:1)) {end=true}
        }
    }
}
struct Dipper:View {
    var body:some View {
        Canvas {g,s in
            let a = [0.1,0.23,0.37,0.48,0.55,0.79,0.9,0.48]
            let b = [0.33,0.21,0.28,0.5,0.8,0.73,0.33,0.5]
            let r = min(s.height*0.12,s.width*0.04)
            var last:CGPoint?
            for i in a.indices {
                let p = CGPoint(x:a[i]*s.width,y:b[i]*s.height)
                if let last {crayon(&g,last,p,blue,1.6)}
                star(&g,p.x,p.y,r,butter)
                last=p
            }
        }
    }
}
