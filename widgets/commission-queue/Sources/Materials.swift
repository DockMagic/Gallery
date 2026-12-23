import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red:Double((hex>>16)&255)/255,green:Double((hex>>8)&255)/255,blue:Double(hex&255)/255)
    }
    static let ink = Color(0x263832)
    static let pine = Color(0x204a43)
    static let linen = Color(0xffefd1)
    static let brass = Color(0xffcb76)
    static let rust = Color(0xa63921)
}

struct StudioWall: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(0x294e49),Color(0x122e2c)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { g,s in
                for i in 0..<Int(s.width/36) {
                    let x = Double(i)*36+17
                    g.fill(Path(CGRect(x:x,y:0,width:1,height:s.height)),with:.color(.black.opacity(0.11)))
                    g.fill(Path(CGRect(x:x+1,y:0,width:1,height:s.height)),with:.color(.white.opacity(0.04)))
                }
                for i in 0..<Int(s.width*s.height/65) {
                    let r=CGRect(x:Double(i*193%997)/997*s.width,y:Double(i*373%887)/887*s.height,width:1,height:2)
                    g.fill(Path(r),with:.color(.white.opacity(0.038)))
                }
            }
        }
    }
}
struct Rail: View {
    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            ZStack {
                RoundedRectangle(cornerRadius:1.6).fill(LinearGradient(stops:[
                    .init(color:Color(0xffde99),location:0),.init(color:Color(0xd99b57),location:0.26),
                    .init(color:Color(0x996039),location:0.29),.init(color:Color(0xbd7645),location:0.65),
                    .init(color:Color(0x63341f),location:0.96)],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.38),radius:h*0.24,y:h*0.33)
                if h > 6 {
                    Canvas { g,s in
                        for i in 0..<24 {
                            let x = Double(i*87%425)/425*s.width
                            let y = h*(0.34+Double(i%6)*0.095)
                            var p = Path()
                            p.move(to:CGPoint(x:x,y:y))
                            p.addQuadCurve(to:CGPoint(x:min(x+65,s.width),y:y),control:CGPoint(x:min(s.width,x+25),y:y+Double(i%3)-1))
                            g.stroke(p,with:.color(Color(0x522613).opacity(0.36)),lineWidth:0.65)
                        }
                    }
                    HStack {
                        Bolt()
                        Spacer()
                        Bolt()
                    }.padding(.horizontal,9).offset(y:1)
                }
            }
        }
    }
}
struct Bolt: View {
    var body: some View {
        Circle().fill(LinearGradient(colors:[Color.brass,Color(0x96511f)],startPoint:.top,endPoint:.bottom))
            .overlay(Capsule().fill(.black.opacity(0.7)).frame(width:3.5,height:1).rotationEffect(.degrees(-30)))
            .frame(width:5,height:5).background(Circle().fill(.black.opacity(0.6)).padding(-0.7))
    }
}

// A stretched canvas. Both passes use the same drawing; only the pigment pass is masked.
struct Portrait: View, Animatable {
    var variant: Int
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let lip = max(1,min(s.width,s.height)*0.065)
            let face = CGRect(x:0,y:0,width:s.width-lip,height:s.height-lip)
            g.fill(Path(CGRect(origin:.zero,size:s)),with:.linearGradient(Gradient(colors:[Color(0xffd490),Color(0x805336)]),startPoint:.zero,endPoint:CGPoint(x:s.width,y:s.height)))
            g.fill(Path(face),with:.color(Color(0xffefcc)))
            let inset = face.insetBy(dx:lip*0.62,dy:lip*0.62)
            g.clip(to:Path(inset))
            g.translateBy(x:inset.minX,y:inset.minY)
            g.scaleBy(x:inset.width/100,y:inset.height/120)
            if variant%2 == 1 { g.translateBy(x:100,y:0); g.scaleBy(x:-1,y:1) }
            let hues = [[0x53afa8,0xe75032,0xffae62,0x182b37],[0xe58868,0x29475d,0xffc273,0x452339],[0xeeba53,0x177972,0xb96336,0x292536],[0x6993b6,0xe6ab37,0xff9963,0x38243a],[0xd65136,0x76baaa,0xfac275,0x152b36]][variant%5]
            let dark = Color(hues[3])
            func draw(_ layer: GraphicsContext, paint:Bool) {
                let line = paint ? dark : Color(0x564637)
                func shape(_ path:Path,_ color:Color, _ outline: Bool = true) {
                    layer.fill(path,with:.color(paint ? color : Color(0xffedc9)))
                    if !paint && outline { layer.stroke(path,with:.color(line),lineWidth:2.4) }
                }
                func oval(_ x:Double,_ y:Double,_ w:Double,_ h:Double,_ color:Color){
                    shape(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),color)
                }
                func poly(_ pts:[CGPoint],_ color:Color) {
                    var p=Path(); p.addLines(pts); p.closeSubpath(); shape(p,color)
                }
                func stroke(_ pts:[CGPoint],_ width:Double,_ color:Color) {
                    var path=Path(); path.addLines(pts)
                    layer.stroke(path,with:.color(paint ? color : line),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
                }
                shape(Path(CGRect(x:0,y:0,width:100,height:120)),Color(hues[0]),false)
                if paint { oval(66,5,28,28,Color(0xffde83)) }
                if variant%3 == 1 { oval(8,3,36,36,dark) }
                oval(13,14,62,75,dark)
                if variant%3 == 0 { oval(6,43,40,56,dark) }
                poly([.init(x:38,y:48),.init(x:59,y:51),.init(x:60,y:78),.init(x:78,y:89),.init(x:38,y:105),.init(x:26,y:85),.init(x:39,y:73)],Color(hues[2]))
                var cheek=Path()
                cheek.move(to: .init(x:30,y:43))
                cheek.addQuadCurve(to:.init(x:71,y:34),control:.init(x:45,y:12))
                cheek.addLine(to:.init(x:73,y:44))
                cheek.addLine(to:.init(x:81,y:54))
                cheek.addLine(to:.init(x:73,y:55))
                cheek.addQuadCurve(to:.init(x:63,y:72),control:.init(x:73,y:74))
                cheek.addQuadCurve(to:.init(x:30,y:43),control:.init(x:38,y:69))
                shape(cheek,Color(hues[2]))
                var hair=Path()
                hair.move(to:.init(x:20,y:58))
                hair.addCurve(to:.init(x:75,y:36),control1:.init(x:2,y:13),control2:.init(x:59,y:-3))
                hair.addQuadCurve(to:.init(x:52,y:25),control:.init(x:59,y:34))
                hair.addQuadCurve(to:.init(x:20,y:58),control:.init(x:47,y:52))
                shape(hair,dark)
                oval(31,44,11,14,Color(hues[2]))
                oval(37,55,7,11,Color(0xffec99))
                stroke([.init(x:56,y:40),.init(x:65,y:38),.init(x:68,y:40)],3,dark)
                stroke([.init(x:57,y:45),.init(x:65,y:46)],2.5,dark)
                stroke([.init(x:65,y:60),.init(x:72,y:60)],3,Color(0xb33429))
                if paint { oval(48,50,10,8,Color(0xdf603d)) }
                var shirt=Path()
                shirt.move(to:.init(x:0,y:120))
                shirt.addQuadCurve(to:.init(x:34,y:77),control:.init(x:4,y:83))
                shirt.addQuadCurve(to:.init(x:61,y:77),control:.init(x:52,y:107))
                shirt.addQuadCurve(to:.init(x:100,y:120),control:.init(x:96,y:82))
                shape(shirt,Color(hues[1]))
                for i in 0..<5 {
                    let x=Double(i)*16+13
                    stroke([.init(x:x,y:101),.init(x:x+7,y:121)],5,Color(0xffdf99))
                }
            }
            draw(g,paint:false)
            var wash = g
            var mask = Path()
            mask.move(to:.init(x:0,y:120))
            for i in 0...25 {
                let rough = Double(i*7%11)-5
                mask.addLine(to:.init(x:Double(i*4),y:133-146*progress+rough-Double(i)/3))
            }
            mask.addLine(to:.init(x:100,y:120)); mask.closeSubpath()
            wash.clip(to:mask)
            draw(wash,paint:true)
        }
    }
}
extension Job {
    var variant: Int { client.utf8.reduce(0){ ($0+Int($1))%30 } }
    func paintingSize(_ width:Double,_ height:Double) -> CGSize {
        let (aspect,scale) = format
        let h = min(width/aspect,height)*scale
        return CGSize(width:h*aspect,height:h)
    }
}
struct Brushes: View {
    var body: some View {
        GeometryReader { g in
            let h = g.size.height
            ZStack(alignment:.bottom) {
                ForEach(0..<4,id:\.self) { i in
                    VStack(spacing:0) {
                        Capsule().fill([Color(0xffaf4b),Color(0xf07851),Color(0x8fcbbb),Color.linen][i]).frame(width:h*0.115,height:h*0.2)
                        Rectangle().fill(.linearGradient(colors:[.gray,.white,.gray],startPoint:.leading,endPoint:.trailing)).frame(width:h*0.085,height:h*0.13)
                        Rectangle().fill(Color(0xd5934d)).frame(width:h*0.055,height:h*0.5)
                    }.padding(.bottom,h*0.13).rotationEffect(.degrees(Double(i)*14-20),anchor:.bottom)
                }
                RoundedRectangle(cornerRadius:h*0.08).fill(.linearGradient(colors:[Color(0xb66432),Color.brass,Color(0xc36b34)],startPoint:.leading,endPoint:.trailing))
                    .frame(width:h*0.51,height:h*0.43)
                    .overlay(alignment:.top) { Capsule().fill(Color.linen).frame(height:h*0.045).padding(.top,h*0.04) }
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottom)
        }
    }
}

struct Paper: View {
    var body: some View {
        RoundedRectangle(cornerRadius:10).fill(.linearGradient(colors:[Color(0xfff3da),Color(0xf4dfb9)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:8).inset(by:5).strokeBorder(Color(0xb78b4a).opacity(0.45),lineWidth:1))
            .shadow(color:.black.opacity(0.28),radius:4,y:3)
    }
}
struct StudioButton: ButtonStyle {
    var color:Color = Color.pine
    var text:Color = Color.linen
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold))
            .foregroundStyle(text).padding(.horizontal,10).frame(minHeight:30)
            .background(RoundedRectangle(cornerRadius:6).fill(color.gradient)
                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(text.opacity(0.2)))
                .shadow(color:.black.opacity(0.22),radius:1,y:1))
            .opacity(configuration.isPressed ? 0.73 : 1)
    }
}
extension View {
    func caption() -> some View {
        self.font(.system(size:11,weight:.bold)).tracking(1).textCase(.uppercase)
    }
}

struct ClientName: View {
    let text:String
    init(_ name:String) { text=name.split(whereSeparator: { $0.isWhitespace }).joined(separator:" ") }
    var body:some View {
        let first = String(text.split(separator:" ").first ?? "")
        ViewThatFits(in:.horizontal) {
            Text(text).fixedSize()
            Text(first).fixedSize()
            Text(first).fontWidth(.condensed).fixedSize()
            if first.count > 8 { Text(String(first.prefix(8)) + "…").fixedSize() }
            if first.count > 6 { Text(String(first.prefix(6)) + "…").fixedSize() }
            if first.count > 5 { Text(String(first.prefix(5)) + "…").fontWidth(.condensed).fixedSize() }
            if first.count > 4 { Text(String(first.prefix(4)) + "…").fontWidth(.condensed).fixedSize() }
            Text(first).fontWidth(.condensed).minimumScaleFactor(1).truncationMode(.tail)
        }.lineLimit(1).accessibilityLabel(text)
    }
}
