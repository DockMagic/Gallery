import SwiftUI
import DockMagicKit

extension Color {
    init(rgb: Int) {
        self.init(red: Double((rgb>>16)&255)/255, green: Double((rgb>>8)&255)/255, blue: Double(rgb&255)/255)
    }
    static let ink = Color(rgb: 0x31251f)
    static let walnut = Color(rgb: 0x302824)
    static let cream = Color(rgb: 0xfff6e4)
    static let butter = Color(rgb: 0xffdf78)
}

extension Paper {
    var base: Color {
        switch self {
        case .lemon: Color(rgb: 0xffe771)
        case .peach: Color(rgb: 0xffad72)
        case .rose: Color(rgb: 0xff96aa)
        case .lilac: Color(rgb: 0xc8afff)
        case .sky: Color(rgb: 0x8dceff)
        case .mint: Color(rgb: 0x8fe4ba)
        }
    }
}

struct Cork: View {
    // The grain is a bundled static texture, also used by the small Dock faces.
    static let grain = DMResources.image("Cork.jpg")
    var body: some View {
        GeometryReader { g in
            ZStack {
                Color(rgb: 0xb97e48)
                Self.grain?.resizable().scaledToFill()
                    .frame(width:g.size.width,height:g.size.height).clipped()
                LinearGradient(colors: [.orange.opacity(0.10), .clear, .ink.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
                Rectangle().fill(.shadow(.inner(color:.black.opacity(0.48), radius:min(10,g.size.height/12), y:2))).foregroundStyle(.clear)
            }
        }.allowsHitTesting(false)
    }
}

struct PushPin: View {
    var size: CGFloat = 17
    var body: some View {
        ZStack {
            Circle().fill(Color(rgb:0x790f0f)).offset(y:size*0.12)
            Circle().fill(RadialGradient(colors: [Color(rgb:0xff9281),Color(rgb:0xf93123),Color(rgb:0xb90912),Color(rgb:0x78060a)], center:UnitPoint(x:0.32,y:0.24), startRadius:0,endRadius:size*0.8))
            Ellipse().fill(.white.opacity(0.76)).frame(width:size*0.32,height:size*0.19)
                .rotationEffect(.degrees(-32)).offset(x:-size*0.16,y:-size*0.22)
        }
        .frame(width:size,height:size)
        .shadow(color:.black.opacity(0.47),radius:size*0.13,x:size*0.1,y:size*0.23)
        .accessibilityHidden(true)
    }
}

struct Tape: Shape {
    func path(in r: CGRect) -> Path {
        Path { p in
            p.move(to:.zero)
            p.addLine(to:CGPoint(x:r.width,y:0))
            for i in 1...10 { p.addLine(to:CGPoint(x:r.width-(i%2==0 ? 0:2),y:r.height*CGFloat(i)/10)) }
            for i in (0...10).reversed() { p.addLine(to:CGPoint(x:i%2==0 ? 0:2,y:r.height*CGFloat(i)/10)) }
            p.closeSubpath()
        }
    }
}

struct Sheet: View {
    let paper: Paper
    var fold: CGFloat = 16
    var small = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let outline = Path { p in
                p.move(to:.zero)
                p.addLine(to:CGPoint(x:w,y:0))
                p.addLine(to:CGPoint(x:w,y:h-fold))
                p.addQuadCurve(to:CGPoint(x:w-fold,y:h),control:CGPoint(x:w-fold*0.45,y:h-fold*0.25))
                p.addQuadCurve(to:CGPoint(x:0,y:h),control:CGPoint(x:w*0.45,y:h-fold*0.24))
                p.closeSubpath()
            }
            ZStack {
                outline.fill(paper.base)
                outline.fill(LinearGradient(stops:[
                    .init(color:small ? .white.opacity(0.18) : .ink.opacity(0.055),location:0),
                    .init(color:small ? .white.opacity(0.22) : .clear,location:0.155),
                    .init(color:.white.opacity(0.23),location:0.16),
                    .init(color:.white.opacity(0.32),location:0.77),
                    .init(color:.white.opacity(0.10),location:1)
                ],startPoint:.top,endPoint:.bottom))
                outline.stroke(.white.opacity(0.3),lineWidth:0.6)
                Path { p in
                    p.move(to:CGPoint(x:w,y:h-fold))
                    p.addQuadCurve(to:CGPoint(x:w-fold,y:h),control:CGPoint(x:w-fold*0.45,y:h-fold*0.25))
                    p.addQuadCurve(to:CGPoint(x:w-fold,y:h-fold),control:CGPoint(x:w-fold*0.94,y:h-fold*0.4))
                    p.closeSubpath()
                }.fill(LinearGradient(colors:[paper.base,.white.opacity(0.72),paper.base],startPoint:.topLeading,endPoint:.bottomTrailing))
                    .shadow(color:.ink.opacity(0.4),radius:fold*0.16,x:-1,y:-1)
            }.compositingGroup()
        }
    }
}

struct NoteStack: View {
    var body: some View {
        ZStack {
            Sheet(paper:.rose,fold:4).rotationEffect(.degrees(10)).offset(x:3,y:1)
            Sheet(paper:.lemon,fold:5).rotationEffect(.degrees(-7)).offset(x:-2,y:1)
            PushPin(size:8).offset(y:-9)
        }
        .frame(width:23,height:22).shadow(color:.black.opacity(0.33),radius:1,y:2)
    }
}
