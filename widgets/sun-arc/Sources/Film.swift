import SwiftUI

extension Color {
    init(ink:Int) { self.init(red:Double(ink>>16)/255,green:Double((ink>>8)&255)/255,blue:Double(ink&255)/255) }
}
let amber=Color(ink:0xffbd68), paper=Color(ink:0xffefd9), blackFilm=Color(ink:0x181714)

struct Landscape: View {
    var place:Place
    var day:SolarDay
    var time:Date
    var small=false
    static let grain:Path = {
        var path=Path()
        for i in 1...13500 {
            let x=abs(sin(Double(i)*81.7)*3217).truncatingRemainder(dividingBy:460)
            let y=abs(sin(Double(i)*19.1)*5531).truncatingRemainder(dividingBy:230)
            path.addRect(CGRect(x:x,y:y,width:0.75,height:0.75))
        }
        return path
    }()
    func sky(_ alt:Double,_ low:Bool)->Color {
        let stops:[Double]=[-15,-5,0,6,28]
        let colors=low ? [0x635276,0xe99388,0xffae52,0xffdc8b,0xffecd1]:[0x10132d,0x263580,0x693e69,0xde7458,0x28739e]
        let i=stops.indices.dropLast().first{alt<stops[$0+1]} ?? 3
        let t=max(0,min(1,(alt-stops[i])/(stops[i+1]-stops[i])))
        func channel(_ k:Int)->Double {
            (Double((colors[i]>>k)&255)*(1-t)+Double((colors[i+1]>>k)&255)*t)/255
        }
        return Color(red:channel(16),green:channel(8),blue:channel(0))
    }
    var body:some View {
        Canvas { ctx,size in
            let w=size.width,h=size.height, base=h*0.68
            let duration=day.end.timeIntervalSince(day.start)
            let f=time.timeIntervalSince(day.start)/duration
            let alt=place.altitude(time)
            let pad=small ? min(h*0.24,w*0.18):16
            func point(_ fraction:Double)->CGPoint {
                let a=place.altitude(day.start.addingTimeInterval(duration*fraction))
                return CGPoint(x:pad+(w-2*pad)*fraction,y:base-h*(a>=0 ? 0.51:0.15)*sin(a*Double.pi/180))
            }
            let sun=point(f)
            let rect=Path(CGRect(origin:.zero,size:size))
            ctx.fill(rect,with:.linearGradient(Gradient(colors:[sky(alt,false),sky(alt,true)]),startPoint:.zero,endPoint:CGPoint(x:0,y:base)))
            func disc(_ pt:CGPoint,_ r:Double,_ color:Color){
                ctx.fill(Path(ellipseIn:CGRect(x:pt.x-r,y:pt.y-r,width:r*2,height:r*2)),with:.color(color))
            }
            if !small && alt < 0 {
                for i in 1...60 {
                    disc(CGPoint(x:Double(i*113%449),y:Double(i*i*31%105)),i%4==0 ? 1:0.55,paper.opacity(min(0.8,-alt/14)))
                }
            }
            ctx.fill(rect,with:.radialGradient(Gradient(colors:[amber.opacity(alt < -6 ? 0.12:0.65),.clear]),center:sun,startRadius:0,endRadius:h*0.62))
            for layer in 0...2 {
                var ridge=Path()
                ridge.move(to:CGPoint(x:0,y:h))
                for i in 0...100 {
                    let x=Double(i)/100,j=Double(layer)
                    let wave=sin(x*11+j*4)*0.036+sin(x*26+j)*0.012+sin(x*53)*0.005
                    ridge.addLine(to:CGPoint(x:w*x,y:base+h*(wave+j*0.047-0.08)))
                }
                ridge.addLine(to:CGPoint(x:w,y:h))
                ctx.fill(ridge,with:.color(Color(ink:0x221b30).opacity(0.26+Double(layer)*0.21)))
            }
            if !small {
                let x=w*0.14,y=h*0.78
                let length=min(56,32/tan(max(2,alt)*Double.pi/180))
                let direction=tanh((place.altitude(time.addingTimeInterval(600))-alt)*2)
                var shade=ctx
                shade.translateBy(x:x,y:y)
                shade.scaleBy(x:1,y:0.24)
                shade.rotate(by:.radians(atan2(32,-length*direction)))
                let reach=hypot(32,length*direction)
                let shadow=Color.black.opacity(max(0,min(0.62,(alt+1)/5)))
                shade.fill(Path(CGRect(x:0,y:-5,width:reach*0.56,height:10)),with:.color(shadow))
                shade.fill(Path(ellipseIn:CGRect(x:reach*0.52,y:-19,width:reach*0.55,height:38)),with:.color(shadow))
                var trunk=Path()
                trunk.move(to:CGPoint(x:x,y:y))
                trunk.addLine(to:CGPoint(x:x-1,y:y-36))
                ctx.stroke(trunk,with:.color(blackFilm),lineWidth:4)
                for i in 0..<28 {
                    let a=Double(i)*2.4
                    disc(CGPoint(x:x+cos(a)*Double(i%5)*5,y:y-37+sin(a)*11+cos(3*a)*4),8+Double(i%6),blackFilm)
                }
                ctx.fill(Self.grain,with:.color(.white.opacity(0.17)))
            }
            var arc=Path()
            arc.move(to:point(0))
            for i in 1...96 { arc.addLine(to:point(Double(i)/96)) }
            ctx.stroke(arc,with:.color(paper.opacity(0.88)),style:StrokeStyle(lineWidth:small ? 1.2:1.6,dash:small ? []:[4,4]))
            let radius=small ? min(pad*0.8,h*0.15):10
            disc(sun,radius*1.6,paper.opacity(0.23))
            disc(sun,radius,alt < -0.833 ? Color(ink:0xa4b9e7):Color(ink:0xfff7b2))
        }.clipped()
    }
}
