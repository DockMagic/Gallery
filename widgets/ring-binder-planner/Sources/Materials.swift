import SwiftUI

extension Color {
    init(_ rgb: Int) {
        self.init(red:Double(rgb >> 16)/255, green:Double(rgb >> 8 & 255)/255, blue:Double(rgb & 255)/255)
    }
    static let ink = Color(0x382b23)
    static let pencil = Color(0x77654e)
    static let brick = Color(0xa23e22)
    static let pine = Color(0x37685d)
    static let linen = Color(0xfff8e6)
    static let rule = Color(0x96754d).opacity(0.32)
}
func serif(_ size: CGFloat, bold: Bool = false) -> Font { .custom(bold ? "Georgia-Bold" : "Georgia",size:size) }

struct Grain: View {
    static let image: CGImage? = {
        var state: UInt32 = 42
        let bytes = (0..<65536).map { _ -> UInt8 in
            state = 1664525 &* state &+ 1013904223
            return UInt8(state >> 24)
        }
        guard let provider = CGDataProvider(data:Data(bytes) as CFData) else { return nil }
        return CGImage(width:256,height:256,bitsPerComponent:8,bitsPerPixel:8,bytesPerRow:256,space:CGColorSpaceCreateDeviceGray(),bitmapInfo:[],provider:provider,decode:nil,shouldInterpolate:true,intent:.defaultIntent)
    }()
    var body: some View {
        if let image = Self.image {
            Image(decorative:image,scale:1.3).resizable(resizingMode:.tile).blendMode(.multiply).allowsHitTesting(false)
        }
    }
}
struct Leather: View {
    var small = false
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:small ? 7 : 16)
        shape.fill(LinearGradient(colors:[Color(0x98502c),Color(0x663219),Color(0x804124),Color(0x512512)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(Grain().opacity(0.32).clipShape(shape))
            .overlay(shape.strokeBorder(Color(0xf0bc85).opacity(0.58),lineWidth:1))
            .overlay(shape.inset(by:small ? 2 : 6).strokeBorder(Color(0xf1bb7f).opacity(0.8),style:StrokeStyle(lineWidth:small ? 0.65 : 1.2,lineCap:.round,dash:small ? [2,2] : [4,3])).shadow(color:.black,radius:1,y:1))
    }
}

struct Sheet: View {
    var left: Bool
    var body: some View {
        let edge = left ? UnitPoint.trailing : .leading
        RoundedRectangle(cornerRadius:6)
            .fill(LinearGradient(stops:[.init(color:Color(0xc3a882),location:0),.init(color:Color(0xf1e4c9),location:0.036),.init(color:.linen,location:0.11),.init(color:Color(0xfffaed),location:0.9),.init(color:Color(0xf9efd9),location:1)],startPoint:edge,endPoint:left ? .leading : .trailing))
            .overlay(Grain().opacity(0.043))
    }
}
struct Ring: View {
    var body: some View {
        GeometryReader { g in
            let d = g.size.height
            HStack(spacing:0) {
                ForEach(0..<2) { i in
                    if i == 1 { Spacer(minLength:0) }
                    Circle().fill(Color(0x362216)).overlay(Circle().strokeBorder(Color(0xc3aa85),lineWidth:d*0.12)).frame(width:d,height:d)
                }
            }
            Capsule().fill(LinearGradient(colors:[Color(0x393531),Color(0xf4f2eb),.white,Color(0x989795),Color(0x484444),Color(0xa39d92)],startPoint:.top,endPoint:.bottom))
                .overlay(Capsule().fill(LinearGradient(colors:[.black.opacity(0.7),.clear,.white.opacity(0.7),.clear,.black.opacity(0.5),.white.opacity(0.45),.clear,.black.opacity(0.67)],startPoint:.leading,endPoint:.trailing)))
                .padding(.horizontal,d*0.24).padding(.vertical,d*0.22)
                .shadow(color:.black.opacity(0.56),radius:d*0.105,y:d*0.18)
        }.allowsHitTesting(false)
    }
}
struct BindingRings: View {
    var body: some View {
        GeometryReader { g in
            ForEach([0.104,0.19,0.276,0.724,0.81,0.896], id:\.self) { p in
                Ring().frame(width:48,height:13).position(x:g.size.width/2,y:g.size.height*p)
            }
        }.allowsHitTesting(false)
    }
}

// An original miniature landscape, printed along the foot of the paper.
struct Ridge: View {
    var body: some View {
        Canvas { c,size in
            c.scaleBy(x:size.width/300,y:size.height/100)
            c.fill(Path(ellipseIn:CGRect(x:178,y:12,width:42,height:42)),with:.color(Color(0xd67b41)))
            func line(_ points:[CGPoint], _ color:Color, _ w:CGFloat) {
                var path = Path()
                path.addLines(points)
                c.stroke(path,with:.color(color),lineWidth:w)
            }
            for i in 0..<4 {
                let y = 23 + CGFloat(i)*5
                line([CGPoint(x:158+CGFloat(i)*4,y:y),CGPoint(x:207,y:y)],.linen.opacity(0.6),0.9)
            }
            for (x,y) in [(115.0,16.0),(135,9),(143,23)] {
                var p = Path()
                p.move(to:CGPoint(x:x-6,y:y-2))
                p.addQuadCurve(to:CGPoint(x:x,y:y+1),control:CGPoint(x:x-2,y:y-2))
                p.addQuadCurve(to:CGPoint(x:x+6,y:y-3),control:CGPoint(x:x+2,y:y-3))
                c.stroke(p,with:.color(.ink),lineWidth:1.1)
            }
            let hills:[[Double]] = [
                [64,54,48,39,46,36,50,44,29,34,45,53,44,33,40,38,50,37,30,41,43],
                [45,48,57,50,60,55,48,53,56,65,60,52,57,61,49,54,45,56,64,60,55],
                [64,66,70,74,73,77,74,67,70,75,78,70,64,67,63,53,52,50,43,49,41],
                [52,61,62,74,77,76,80,85,86,90,93,90,86,85,80,75,79,73,70,69,62]]
            for layer in 0..<4 {
                var path = Path()
                path.move(to:CGPoint(x:0,y:100))
                for i in 0...300 {
                    let j = min(19,i/15)
                    let h = hills[layer]
                    let y = h[j]+(h[j+1]-h[j])*Double(i-j*15)/15 + sin(Double(i)*4.12)*0.8
                    path.addLine(to:CGPoint(x:Double(i),y:y))
                }
                path.addLine(to:CGPoint(x:300,y:100))
                c.fill(path,with:.color(Color([0xd5b791,0x9daa91,0x67867a,0x345b52][layer])))
            }
            for i in 0..<38 {
                let side = i%2 == 0
                let x = side ? Double(i)*2.1 : 300-Double(i)*2.3
                let h = (1.0-Double(i)/45)*(44+20*sin(Double(i)*17))
                let base = 78+Double(i)/2
                let hue = Color(i%3 == 0 ? 0x294a42 : 0x345b52)
                line([CGPoint(x:x,y:base),CGPoint(x:x,y:base-h)],hue,1)
                for j in 0..<22 {
                    let r = Double(j)/22
                    let y = base-h+h*r*0.91
                    let span = (0.17+sin(Double(j)*7)*0.04)*h*r
                    line([CGPoint(x:x-span,y:y+span*0.6),CGPoint(x:x,y:y),CGPoint(x:x+span,y:y+span*0.65)],hue,1.65)
                }
            }
        }.clipped().overlay(Grain().opacity(0.09).mask(LinearGradient(colors:[.clear,.black],startPoint:.top,endPoint:.bottom))).allowsHitTesting(false)
    }
}
