import SwiftUI

extension Color {
    init(rgb: Int) {
        self.init(red: Double(rgb >> 16 & 255)/255, green: Double(rgb >> 8 & 255)/255, blue: Double(rgb & 255)/255)
    }
    static let ink = Color(rgb: 0x173847)
    static let muted = Color(rgb: 0x506875)
    static let ocean = Color(rgb: 0x066b71)
    static let pop = Color(rgb: 0xd74334)
}
extension Font {
    static func round(_ size: CGFloat, _ weight: Weight = .semibold) -> Font {
        .system(size: size, weight: weight, design: .rounded)
    }
}

extension Drawing {
    var tint: Color {
        Color(rgb: switchColor)
    }
    private var switchColor: Int {
        switch self {
        case .tomato: return 0xff9186
        case .pizza: return 0xffbb61
        case .noodles: return 0x93cbff
        case .taco: return 0xffe16b
        case .fish: return 0x83e1d5
        case .egg: return 0xc9b2ff
        case .greens: return 0xa1df8b
        case .burger: return 0xff9dc2
        }
    }
}

// Small enamel-style illustrations in a common 48 point coordinate space.
struct FoodArt: View {
    var drawing: Drawing?
    var body: some View {
        Canvas { context, size in
            let scale = min(size.width, size.height)/48
            context.translateBy(x: (size.width-48*scale)/2, y: (size.height-48*scale)/2)
            context.scaleBy(x: scale, y: scale)
            let ink = Color(rgb:0x2e3038)
            let red = Color(rgb:0xf44932), gold = Color(rgb:0xffb628)
            let leaf = Color(rgb:0x62bf47), dark = Color(rgb:0x228551)
            let cream = Color(rgb:0xfff7df), brown = Color(rgb:0x934132)
            func paint(_ p: Path, _ color: Color?, _ width: CGFloat = 2.5, _ stroke: Color? = nil) {
                if let color { context.fill(p, with: .color(color)) }
                if width > 0 {
                    context.stroke(p, with:.color(stroke ?? ink), style: StrokeStyle(lineWidth:width, lineCap:.round,lineJoin:.round))
                }
            }
            func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Color,_ width: CGFloat = 0) {
                paint(Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h)),color,width)
            }
            func line(_ points: [CGFloat], _ color: Color = Color(rgb:0x2e3038), _ width: CGFloat = 2.4, fill: Color? = nil) {
                var p = Path()
                for i in stride(from: 0, to: points.count, by: 2) {
                    let pt = CGPoint(x: points[i], y: points[i+1])
                    if i == 0 { p.move(to:pt) } else { p.addLine(to:pt) }
                }
                if fill != nil { p.closeSubpath() }
                paint(p,fill,width,color)
            }
            func curve(_ x: CGFloat, _ y: CGFloat, _ a: CGFloat, _ b: CGFloat, _ u: CGFloat, _ v: CGFloat, _ color: Color, _ width: CGFloat = 2.4) {
                paint(Path { p in
                    p.move(to: CGPoint(x:x,y:y))
                    p.addQuadCurve(to:CGPoint(x:u,y:v),control:CGPoint(x:a,y:b))
                },nil,width,color)
            }
            switch drawing {
            case .tomato:
                oval(5,11,38,32,red,2.6)
                curve(12,26,12,22,16,20,.white,3.6)
                curve(23,15,23,7,29,4,dark,4)
                line([23,11,12,7,17,14,10,17,21,17,24,22,27,16,36,16,30,12,34,7],ink,2,fill:leaf)
            case .pizza:
                line([7,12,12,43,41,21,22,9],ink,2.6,fill:gold)
                line([10,16,14,37,36,21,20,13],cream,1,fill:Color(rgb:0xffdf64))
                paint(Path { p in
                    p.move(to:.init(x:5,y:13))
                    p.addQuadCurve(to:.init(x:39,y:24),control:.init(x:26,y:10))
                    p.addQuadCurve(to:.init(x:43,y:18),control:.init(x:45,y:26))
                    p.addQuadCurve(to:.init(x:7,y:5),control:.init(x:32,y:4))
                    p.addQuadCurve(to:.init(x:5,y:13),control:.init(x:2,y:6))
                },Color(rgb:0xe99335))
                oval(12,16,7,7,red,1.3)
                oval(23,20,7,7,red,1.3)
                oval(14,27,6,6,red,1.3)
            case .noodles:
                line([24,19,39,4],ink,3)
                line([31,21,44,9],ink,3)
                line([17,39,18,43,30,43,31,39],ink,2.2,fill:red)
                oval(9,14,20,17,gold,2.2)
                oval(23,15,16,16,leaf,2.2)
                oval(10,10,15,15,cream,2.3)
                oval(14,14,7,7,gold)
                paint(Path { p in
                    p.move(to:.init(x:4,y:22))
                    p.addQuadCurve(to:.init(x:44,y:22),control:.init(x:24,y:25))
                    p.addCurve(to:.init(x:4,y:22),control1:.init(x:41,y:47),control2:.init(x:8,y:47))
                },Color(rgb:0xff634e))
                curve(8,28,23,31,40,28,cream,3)
            case .taco:
                oval(4,11,36,27,gold,2.4)
                for i in 0..<5 { oval(CGFloat(i*7+4), i%2 == 0 ? 17:12,11,13,leaf,2) }
                oval(14,16,9,8,red,1.5)
                oval(28,15,8,9,red,1.5)
                paint(Path { p in
                    p.move(to:.init(x:7,y:38))
                    p.addCurve(to:.init(x:45,y:35),control1:.init(x:5,y:13),control2:.init(x:43,y:7))
                    p.closeSubpath()
                },Color(rgb:0xffca3b))
                for (x,y) in [(14,32),(20,26),(26,31),(35,26)] { oval(CGFloat(x),CGFloat(y),2.5,2.5,brown) }
            case .fish:
                line([17,20,24,9,30,10,30,18],ink,2.3,fill:red)
                line([34,22,44,15,43,25,45,34,34,29],ink,2.5,fill:gold)
                oval(3,14,34,23,Color(rgb:0xff8b57),2.6)
                curve(18,16,25,25,18,35,ink)
                oval(9,22,5,5,ink)
                curve(25,21,31,24,25,27,cream)
                curve(30,25,35,28,30,30,cream)
            case .egg:
                paint(Path { p in
                    p.move(to:.init(x:10,y:14))
                    p.addCurve(to:.init(x:35,y:9),control1:.init(x:18,y:14),control2:.init(x:23,y:-3))
                    p.addCurve(to:.init(x:42,y:33),control1:.init(x:41,y:15),control2:.init(x:34,y:19))
                    p.addCurve(to:.init(x:17,y:40),control1:.init(x:46,y:42),control2:.init(x:29,y:47))
                    p.addCurve(to:.init(x:10,y:14),control1:.init(x:0,y:35),control2:.init(x:0,y:18))
                },.white)
                oval(15,15,19,19,gold,2.2)
                curve(20,22,21,19,24,19,cream,2.7)
            case .greens:
                oval(5,13,18,17,dark,2.3)
                oval(15,6,17,21,leaf,2.3)
                oval(28,10,14,20,dark,2.3)
                oval(10,19,14,12,red,2)
                oval(23,15,12,14,Color(rgb:0xb5e75b),2)
                paint(Path { p in
                    p.move(to:.init(x:4,y:25))
                    p.addLine(to:.init(x:44,y:25))
                    p.addCurve(to:.init(x:4,y:25),control1:.init(x:42,y:48),control2:.init(x:6,y:48))
                },cream)
                curve(11,30,13,34,17,35,Color(rgb:0x52b8c6),3)
            case .burger:
                for (y, color) in [(30,gold),(24,brown),(19,leaf),(15,red)] {
                    paint(Path(roundedRect:CGRect(x:5,y:y,width:38,height:10),cornerRadius:5),color,2.3)
                }
                line([15,24,32,24,23,31],ink,1.8,fill:.yellow)
                paint(Path { p in
                    p.move(to:.init(x:5,y:19))
                    p.addCurve(to:.init(x:43,y:19),control1:.init(x:5,y:-1),control2:.init(x:43,y:-1))
                    p.closeSubpath()
                },gold)
                for (x,y) in [(14,12),(23,8),(29,13),(20,14)] { oval(CGFloat(x),CGFloat(y),3,2,cream) }
            case nil: // lemon pin
                let rim = Color(rgb:0x98600a)
                paint(Path { p in
                    p.move(to:.init(x:4,y:34))
                    p.addCurve(to:.init(x:36,y:10),control1:.init(x:4,y:18),control2:.init(x:19,y:6))
                    p.addQuadCurve(to:.init(x:43,y:16),control:.init(x:45,y:6))
                    p.addCurve(to:.init(x:10,y:41),control1:.init(x:43,y:34),control2:.init(x:29,y:46))
                    p.addQuadCurve(to:.init(x:4,y:34),control:.init(x:0,y:43))
                },Color(rgb:0xffce15),2,rim)
                curve(10,28,13,18,24,16,Color(rgb:0xfff196),4)
                for (x,y) in [(28,34),(33,29),(27,29),(23,36)] { oval(CGFloat(x),CGFloat(y),2,2,Color(rgb:0xe79505)) }
                paint(Path { p in
                    p.move(to:.init(x:34,y:11))
                    p.addQuadCurve(to:.init(x:15,y:3),control:.init(x:28,y:-1))
                    p.addQuadCurve(to:.init(x:34,y:11),control:.init(x:19,y:15))
                },leaf,1.8,Color(rgb:0x25623b))
            }
        }.aspectRatio(1,contentMode:.fit).accessibilityHidden(true)
    }
}

struct Enamel: View {
    let radius: CGFloat
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius, style:.continuous)
        shape.fill(LinearGradient(colors:[Color(rgb:0xe5edef),.white,Color(rgb:0xf5f9fa),Color(rgb:0xdce6ea)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(shape.strokeBorder(.white.opacity(0.85),lineWidth:2))
            .overlay(shape.strokeBorder(Color.ink.opacity(0.18),lineWidth:0.7))
    }
}

struct Chrome: View {
    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                Capsule().fill(LinearGradient(colors:[.gray,.white,.gray,.ink],startPoint:.top,endPoint:.bottom))
                Capsule().fill(LinearGradient(colors:[0x46545b,0xc4cdd3,0xffffff,0xe2e9ef,0x82929c,0x53626e,0xdbe3e6].map { Color(rgb:$0) },startPoint:.leading,endPoint:.trailing))
                    .overlay(Capsule().strokeBorder(Color.ink.opacity(0.34),lineWidth:0.7))
                    .padding(.vertical,w*0.4)
            }.shadow(color:.ink.opacity(0.36),radius:w*0.28,x:w*0.21,y:w*0.3)
        }.accessibilityHidden(true)
    }
}

struct Rubber: View {
    let color: Color
    var radius: CGFloat = 12
    var depth: CGFloat = 3
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:radius,style:.continuous)
        ZStack {
            shape.fill(color).brightness(-0.23)
                .shadow(color:.ink.opacity(0.25),radius:depth*0.7,x:0.4,y:depth)
            shape.fill(color)
                .overlay(shape.fill(LinearGradient(colors:[.white.opacity(0.34),.white.opacity(0.05),.black.opacity(0.04)],startPoint:.top,endPoint:.bottom)))
                .overlay(shape.strokeBorder(Color.white.opacity(0.42),lineWidth:1.4).padding(1))
                .overlay(shape.strokeBorder(.black.opacity(0.13),lineWidth:0.9))
                .padding(.bottom,depth)
        }
    }
}

struct Magnet: View {
    let dish: Dish
    var body: some View {
        HStack(spacing:5) {
            FoodArt(drawing:dish.drawing).frame(width:33,height:33)
            Text(dish.name).font(.round(14,.bold)).lineLimit(2).minimumScaleFactor(0.8)
                .multilineTextAlignment(.leading).frame(maxWidth:.infinity,alignment:.leading)
        }.padding(.horizontal,8).padding(.bottom,3)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(Rubber(color:dish.drawing.tint))
            .contentShape(Rectangle()).help(dish.name + " • " + dish.items.joined(separator:", "))
    }
}
