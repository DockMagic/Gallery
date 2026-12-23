import SwiftUI

struct PressureScale {
    let limit:Int
    init(_ values:[Int]) {
        let peak = values.max() ?? 0
        limit = peak <= 300 ? 300 : peak <= 600 ? 600 : 1000
    }
    func level(_ value:Int) -> CGFloat { CGFloat(value)/CGFloat(limit) }
}

let silver = Color(red:0.38,green:0.46,blue:0.50)
let brass = LinearGradient(colors:[Color(red:0.48,green:0.34,blue:0.15),Color(red:0.94,green:0.82,blue:0.53),Color(red:0.53,green:0.36,blue:0.14),Color(red:0.8,green:0.65,blue:0.38)],startPoint:.topLeading,endPoint:.bottomTrailing)

func tube(_ g:inout GraphicsContext,_ rect:CGRect,_ level:CGFloat,_ color:Color) {
    let w = rect.width
    let glass = Path(roundedRect:rect,cornerRadius:min(2,w/4))
    let start = CGPoint(x:rect.minX,y:0), end = CGPoint(x:rect.maxX,y:0)
    g.fill(glass,with:.linearGradient(Gradient(colors:[ink.opacity(0.45),.white.opacity(0.88),ink.opacity(0.08),ink.opacity(0.36)]),startPoint:start,endPoint:end))
    if level>0 {
        let height = rect.height*level
        let liquid = CGRect(x:rect.minX,y:rect.maxY-height,width:w,height:height)
        g.fill(Path(liquid),with:.linearGradient(Gradient(colors:[ink,color,color.opacity(0.68),color,ink]),startPoint:start,endPoint:end))
    }
    if w>=5 {
        g.fill(Path(CGRect(x:rect.minX+w*0.22,y:rect.minY+1,width:w*0.14,height:rect.height-2)),with:.color(.white.opacity(0.62)))
        g.stroke(glass,with:.color(ink.opacity(0.52)),lineWidth:0.65)
    }
}

struct Gauge:View {
    let values:[Int]
    var body:some View {
        Canvas { g,s in
            let scale = PressureScale(values)
            let numbered = s.width>=44 && s.height>=42
            let pad:CGFloat = numbered ? 6:1
            let h = s.height-pad*2
            let w = min(10,(s.width-(numbered ? 22:0))*0.32)
            let count = scale.limit==1000 ? (h>60 ? 20:10) : h>60 ? 30 : h>25 ? 12:6
            for i in 0...count {
                let y = pad + h*CGFloat(i)/CGFloat(count)
                let major = i%(scale.limit==1000 ? count/2:count/3)==0
                let gap = s.width-2*w
                let length = numbered ? max(1,(gap-(scale.limit==1000 ? 26:21))/2)*(major ? 0.9:0.48) : gap*(major ? 0.88:0.5)
                let origins = numbered ? [w+0.5,s.width-w-0.5-length] : [(s.width-length)/2]
                for x in origins {
                    g.fill(Path(CGRect(x:x,y:y-0.4,width:length,height:major ? 1:0.55)),with:.color(ink))
                }
                if numbered && major && (h>=44 || i==0 || i==count) {
                    let label = scale.limit*(count-i)/count
                    g.draw(Text(String(label)).font(.system(size:10,weight:.medium,design:.monospaced)).foregroundColor(ink),at:CGPoint(x:s.width/2,y:y))
                }
            }
            for j in 0...1 {
                let rect = CGRect(x:j==0 ? 0:s.width-w,y:pad,width:w,height:h)
                tube(&g,rect,values.indices.contains(j) ? scale.level(values[j]):0,j==0 ? redInk:silver)
            }
        }
    }
}
