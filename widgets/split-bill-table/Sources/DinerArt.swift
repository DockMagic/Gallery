import SwiftUI

extension Color {
    static let ink = Color(red: 0.10, green: 0.18, blue: 0.17)
    static let pine = Color(red: 0.025, green: 0.33, blue: 0.29)
    static let tomato = Color(red: 0.76, green: 0.16, blue: 0.105)
    static let paper = Color(red: 1, green: 0.977, blue: 0.916)
    static let muted = Color(red: 0.36, green: 0.38, blue: 0.33)
    static let honey = Color(red: 1, green: 0.78, blue: 0.34)
}

struct Checks: View {
    var step: CGFloat = 14
    var body: some View {
        Canvas { ctx, size in
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.paper))
            let paint = GraphicsContext.Shading.color(Color(red: 0.86, green: 0.095, blue: 0.075).opacity(0.58))
            for x in stride(from: 0.0, to: size.width, by: step*2) {
                ctx.fill(Path(CGRect(x: x, y: 0, width: step, height: size.height)), with: paint)
            }
            for y in stride(from: 0.0, to: size.height, by: step*2) {
                ctx.fill(Path(CGRect(x: 0, y: y, width: size.width, height: step)), with: paint)
            }
        }
    }
}

// Painted in a 100-point square so the same pie can fit a tiny Dock.
struct Pie: View {
    var body: some View {
        Canvas { ctx, size in
            let scale = min(size.width, size.height)/100
            ctx.scaleBy(x: scale, y: scale)
            func dot(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ color: Color) {
                ctx.fill(Path(ellipseIn: CGRect(x: x-r, y: y-r, width: 2*r, height: 2*r)), with: .color(color))
            }
            let toast = Color(red: 0.62, green: 0.245, blue: 0.07)
            dot(50,51,49,toast)
            dot(50,49,48,.orange)
            dot(50,48,46,.honey)
            dot(50,49,40,.tomato)
            dot(50,49,37,Color(red: 1,green: 0.72,blue: 0.17))
            for i in 0..<32 {
                let angle = CGFloat(i)*CGFloat.pi/16
                let dist: CGFloat = i % 3 == 1 ? 43 : 45
                dot(50+cos(angle)*dist,49+sin(angle)*dist,i%3 == 1 ? 1.6 : 1,toast.opacity(0.54))
            }
            for i in 0..<6 {
                let angle = CGFloat(i)*CGFloat.pi/3 + 0.22
                func spot(_ d: CGFloat, _ turn: CGFloat, _ r: CGFloat, _ color: Color) {
                    dot(50+cos(angle+turn)*d,49+sin(angle+turn)*d,r,color)
                }
                spot(24,0.25,8.6,.paper.opacity(0.88))
                spot(29,0.66,7.1,.tomato)
                spot(28,0.68,5.2,Color(red: 0.99, green: 0.28, blue: 0.12))
                spot(30,0.77,1.4,.honey)
                spot(14,0.52,4.8,i%2 == 0 ? .tomato : .paper)
                spot(35,0.23,1.3,toast)
                var basil = ctx
                basil.translateBy(x: 50+cos(angle+0.87)*20, y: 49+sin(angle+0.87)*20)
                basil.rotate(by: .radians(angle + 0.28))
                basil.fill(Path(ellipseIn: CGRect(x: -6,y: -3,width: 12,height: 6)), with: .color(.pine))
                basil.fill(Path(ellipseIn: CGRect(x: -4,y: -2,width: 8,height: 2)), with: .color(.green))
                let cut = Path { p in
                    p.move(to: CGPoint(x: 50,y: 49))
                    p.addLine(to: CGPoint(x: 50+cos(angle)*47,y: 49+sin(angle)*47))
                }
                ctx.stroke(cut,with: .color(toast.opacity(0.84)),lineWidth: 1.7)
            }
        }.aspectRatio(1, contentMode: .fit)
    }
}

struct Silverware: View {
    var body: some View {
        Canvas { ctx, _ in
            func metal(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat) {
                ctx.fill(Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),
                         with: .linearGradient(Gradient(colors:[.gray,.white,Color(white:0.75)]),
                                               startPoint: CGPoint(x:x,y:y), endPoint:CGPoint(x:x+w,y:y)))
            }
            for x: CGFloat in [0, 2.6, 5.2, 7.8] { metal(x,0,1.55,13,0.7) }
            metal(0,11,9.35,7,3)
            metal(3,15,3.4,35,1.7)
            metal(92,0,6,26,3)
            metal(94,17,4,33,2)
        }.frame(width: 98, height: 50)
    }
}
struct Setting: View {
    let crowded: Bool
    let guest: Guest
    let amount: String
    let active: Bool
    let targeted: Bool
    let plateAction: () -> Void
    let nameAction: () -> Void
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var hover = false
    var body: some View {
        VStack(spacing: -1) {
            Button(action: plateAction) {
                ZStack {
                    if !crowded { Silverware().shadow(color: .black.opacity(0.36),radius: 1,y: 1) }
                    Circle().fill(LinearGradient(colors:[.white, .paper, Color(white:0.79)],startPoint:.topLeading,endPoint:.bottomTrailing))
                        .shadow(color: .black.opacity(0.36),radius: 3,y: 3)
                    Circle().strokeBorder(active ? Color.tomato : .pine.opacity(0.75),lineWidth: active ? 3 : 1.2).padding(3)
                    Circle().fill(Color.paper).padding(9)
                    Circle().strokeBorder(Color.ink.opacity(0.14),lineWidth: 1).padding(9)
                    VStack(spacing: 2) {
                        if active {
                            Image(systemName:"checkmark.circle.fill").font(.system(size: 15,weight:.bold)).foregroundStyle(Color.tomato)
                        } else {
                            HStack(spacing: 2) {
                                ForEach(0..<3, id:\.self) { _ in
                                    Image(systemName:"star.fill").font(.system(size: 7)).foregroundStyle(Color.tomato)
                                }
                            }.frame(height: 13)
                        }
                        if amount.count > 8 {
                            Text(amount).font(.system(size:12,weight:.bold).width(.condensed)).monospacedDigit()
                                .lineLimit(1).minimumScaleFactor(0.87).foregroundStyle(Color.ink)
                                .frame(width:83,height:18).background(Color.paper,in:RoundedRectangle(cornerRadius:3))
                        } else {
                            Text(amount).font(.system(size:16,weight:.bold,design:.rounded)).monospacedDigit()
                                .lineLimit(1).minimumScaleFactor(0.67).foregroundStyle(Color.ink)
                                .frame(width:55)
                        }
                    }.offset(y:-2)
                    if targeted || hover {
                        Circle().strokeBorder(Color.honey, lineWidth: 3)
                    }
                }.frame(width: crowded ? 73 : 78,height: crowded ? 73 : 78).frame(width: 100).contentShape(Rectangle())
            }.accessibilityLabel("\(guest.name), \(amount)").onHover { hover = $0 }
            Button(action: nameAction) {
                Text(guest.name).font(.custom("Georgia-BoldItalic",size: 13)).lineLimit(1).minimumScaleFactor(0.83)
                    .foregroundStyle(Color.ink).frame(width: 74,height: 21)
                    .background(Color.paper, in: RoundedRectangle(cornerRadius: 2))
                    .background(alignment:.trailing) {
                        Path { p in
                            p.move(to:CGPoint(x:72,y:0)); p.addLine(to:CGPoint(x:79,y:20))
                            p.addLine(to:CGPoint(x:70,y:20)); p.closeSubpath()
                        }.fill(Color(red:0.77,green:0.64,blue:0.47))
                    }
                    .shadow(color:.black.opacity(0.32),radius:2,y:2)
                    .rotationEffect(.degrees(-3))
            }.help("Edit \(guest.name) • \(amount)")
        }.buttonStyle(.plain)
            .scaleEffect(targeted ? 1.055 : hover ? 1.025 : 1)
            .animation(reduce ? nil : .easeOut(duration: 0.16),value:targeted)
            .animation(reduce ? nil : .easeOut(duration: 0.16),value:hover)
    }
}
