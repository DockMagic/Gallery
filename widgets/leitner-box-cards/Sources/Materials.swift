import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red: Double(hex >> 16 & 255)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
    }
}
let cream = Color(0xFFF2D2)
let ink = Color(0x29251E)
let faded = Color(0x705A43)
let forest = Color(0x17493C)
let gold = Color(0xEFCA81)
let tabs = [0xB44A37,0xCC832B,0x41816A,0x3B708C,0x755386].map { Color($0) }
let brass = LinearGradient(colors: [Color(0xFFE3A0),Color(0xB37A30),Color(0x75421A),Color(0xD69743)], startPoint: .top, endPoint: .bottom)
func book(_ size: CGFloat, bold: Bool = false) -> Font {
    .custom(bold ? "Georgia-Bold" : "Georgia", size: size)
}

struct Lamp: View {
    var body: some View {
        Canvas { g, size in
            let s = min(size.width,size.height)/100
            g.translateBy(x: (size.width-100*s)/2, y: (size.height-100*s)/2)
            g.scaleBy(x:s,y:s)
            func grad(_ colors: [Int], _ x: CGFloat,_ y: CGFloat,_ u: CGFloat,_ v: CGFloat) -> GraphicsContext.Shading {
                .linearGradient(Gradient(colors:colors.map { Color($0) }), startPoint: CGPoint(x:x,y:y), endPoint: CGPoint(x:u,y:v))
            }
            let metal = [0x70401A,0xD59940,0xFFF1A7,0xAB6B27,0x673913]
            func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ shade: GraphicsContext.Shading) {
                g.fill(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),with:shade)
            }
            oval(21,85,58,12,.color(.black.opacity(0.5)))
            oval(22,82,56,13,grad(metal,22,82,78,82))
            oval(23,80,54,12,grad([0xFFE9A0,0xAB671D,0x57310F],50,80,50,92))
            oval(30,77,40,10,grad(metal,30,77,70,77))
            oval(40,72,20,12,grad(metal,40,72,60,72))
            g.fill(Path(CGRect(x:46,y:43,width:8,height:35)),with:grad(metal,46,50,54,50))
            for y:CGFloat in [57,60,71,74] { oval(43,y,14,4,grad(metal,43,y,57,y)) }
            var arm = Path()
            arm.move(to: CGPoint(x:10,y:30))
            arm.addCurve(to: CGPoint(x:90,y:30), control1:CGPoint(x:10,y:65),control2:CGPoint(x:90,y:65))
            g.stroke(arm,with:grad(metal,12,30,90,30),lineWidth:4)
            for x:CGFloat in [6,84] { oval(x,24,10,12,grad(metal,x,24,x+10,24)) }
            for i in 0..<9 { oval(74,41+CGFloat(i)*3,2.5,2.6,.color(gold)) }
            oval(72,67,6,8,grad(metal,72,66,78,66))
            var glass = Path()
            glass.move(to:CGPoint(x:9,y:37))
            glass.addQuadCurve(to:CGPoint(x:26,y:7),control:CGPoint(x:9,y:10))
            glass.addQuadCurve(to:CGPoint(x:74,y:7),control:CGPoint(x:50,y:3))
            glass.addQuadCurve(to:CGPoint(x:91,y:37),control:CGPoint(x:91,y:10))
            glass.closeSubpath()
            g.fill(glass,with:grad([0x053426,0x42C785,0x008651,0x005836,0x022E21],50,4,50,37))
            g.stroke(glass,with:.color(Color(0x062C1E)),lineWidth:1.6)
            oval(20,11,46,4,grad([0xB9FFCD,0x52C789],20,11,66,11))
            oval(15,18,5,10,.color(.white.opacity(0.25)))
            oval(9,31,82,12,.color(Color(0x003422)))
            oval(11,33,78,9,grad([0xDEA14B,0xFFFFD1,0xF6B744],50,33,50,42))
            oval(20,35,60,5,.color(Color(0xFFFFDA)))
        }
        .aspectRatio(1,contentMode:.fit)
        .background {
            GeometryReader { canvas in
                RadialGradient(colors:[Color(0xFFD881).opacity(0.40),.clear],center:.center,startRadius:0,endRadius:canvas.size.width*0.50)
            }
        }
        .accessibilityHidden(true)
    }
}

struct Oak: View {
    var seed = 0
    var body: some View {
        LinearGradient(colors:[Color(0x97502B),Color(0xC78042),Color(0x9D5526),Color(0x713416)],startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay {
                Canvas { g,size in
                    for n in 0..<Int(size.height*1.3) {
                        var path = Path()
                        let f = Double(n + seed*13)
                        for x in stride(from: -4.0, through: size.width+5, by: 4) {
                            let wave = sin(f*0.13+x/26)*2 + sin(x/7+f*0.3)*0.42
                            let y = Double(n)*0.84+sin(f*36)*1.4 + wave - 3
                            let point = CGPoint(x:x,y:y)
                            if x < 0 { path.move(to:point) } else { path.addLine(to:point) }
                        }
                        g.stroke(path, with:.color((n%3 == 0 ? cream : Color(0x461906)).opacity(0.09+0.064*cos(f))),lineWidth:0.7+0.35*sin(f))
                    }
                }
            }
    }
}

struct Plate<Content: View>: View {
    var thickness: CGFloat = 3
    @ViewBuilder var content: () -> Content
    var body: some View {
        content()
            .foregroundStyle(ink)
            .background(LinearGradient(colors:[Color(0xF6D8A1),Color(0xFFF2CD),Color(0xF9E1B5)],startPoint:.top,endPoint:.bottom))
            .clipShape(RoundedRectangle(cornerRadius:2))
            .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(Color(0x633211),lineWidth:0.8))
            .padding(thickness)
            .background(brass,in:RoundedRectangle(cornerRadius:4))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color(0x4F250C),lineWidth:0.8))
            .shadow(color:.black.opacity(0.55),radius:1,y:1)
    }
}

struct Drawer: View {
    let index: Int
    let count: Int
    var active: Bool
    var body: some View {
        VStack(spacing:0) {
            Text("Box \(index+1)")
                .font(book(13,bold:true)).foregroundStyle(.white)
                .frame(width:69,height:27)
                .background(LinearGradient(colors:[.white.opacity(0.14),.black.opacity(0.15)], startPoint:.top,endPoint:.bottom))
                .background(tabs[index])
                .clipShape(UnevenRoundedRectangle(topLeadingRadius:6,topTrailingRadius:6))
                .overlay(UnevenRoundedRectangle(topLeadingRadius:6,topTrailingRadius:6).strokeBorder(.white.opacity(0.28)))
                .padding(.bottom,-2)
            ZStack {
                ForEach(0..<3) { i in
                    RoundedRectangle(cornerRadius:2)
                        .fill([Color(0xC8AC7A),cream,Color(0xEDD5AC)][i])
                        .padding(.horizontal,9-CGFloat(i)*2)
                        .padding(.top,CGFloat(i)*3)
                }
            }.frame(height:10)
            VStack(spacing:6) {
                Plate {
                    Text("\(count) \(count == 1 ? "card" : "cards")")
                        .font(book(14,bold:true)).lineLimit(1).minimumScaleFactor(0.75)
                        .frame(maxWidth:.infinity).frame(height:24)
                }.padding(.horizontal,3)
                ZStack {
                    Capsule().fill(Color(0x4F210B)).frame(width:49,height:10)
                    ForEach([-1,1],id:\.self) { side in
                        Circle().fill(brass).frame(width:10,height:10).offset(x:CGFloat(side)*20)
                    }
                    UnevenRoundedRectangle(topLeadingRadius:11,bottomLeadingRadius:2,bottomTrailingRadius:2,topTrailingRadius:11)
                        .fill(brass).frame(width:34,height:13)
                        .overlay(alignment:.bottom) { Capsule().fill(Color(0x52290A)).frame(width:27,height:3) }
                }.shadow(color:.black.opacity(0.6),radius:1.5,y:2)
            }
            .padding(9)
            .background(Oak(seed:index))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(LinearGradient(colors:[Color(0xFFD38C),Color(0x602F0D)],startPoint:.top,endPoint:.bottom),lineWidth:2))
            .overlay(RoundedRectangle(cornerRadius:2).strokeBorder(Color(0x582404).opacity(0.6)).padding(5))
            .clipShape(RoundedRectangle(cornerRadius:4))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(active ? gold : .clear,lineWidth:2.5))
        }
        .shadow(color:.black.opacity(0.5), radius:2, y:2)
    }
}

struct Cabinet: View {
    var counts: [Int]
    var active: Int? = nil
    var body: some View {
        HStack(spacing:4) {
            ForEach(0..<5) { i in
                Drawer(index:i,count:counts[i],active:active == i+1)
            }
        }
        .padding(.horizontal,7).padding(.bottom,7)
        .background(alignment:.bottom) {
            RoundedRectangle(cornerRadius:7).fill(Color(0x391B0C)).frame(height:80)
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(brass,lineWidth:1))
        }
    }
}
