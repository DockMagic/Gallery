import SwiftUI

extension Color {
    init(felt n: Int) {
        self.init(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
}
let pine = Color(felt: 0x104843)
let milk = Color(felt: 0xfff3d6)
let honey = Color(felt: 0xffcf62)
let petals = [0xff796f,0xffb247,0xff97bd,0xbda4ff,0xfff7d8,0x74dcff].map(Color.init(felt:))

func rounded(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }

struct Felt: View {
    var color: Color
    var radius: CGFloat = 16
    var inset: CGFloat = 5
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius)
        let thread: Color = color == milk || color == honey ? pine.opacity(0.38) : milk.opacity(0.62)
        let stitch = StrokeStyle(lineWidth:1.2,lineCap:.round,dash:[3,4])
        shape.fill(color.gradient)
            .overlay {
                Canvas { ctx, size in
                    var fuzz = Path()
                    for i in 0..<Int(size.width * size.height / 6) {
                        let u: Int = (i*15485863)%10007, v: Int = (i*i*17+i*211)%10009
                        let x: CGFloat = CGFloat(u)/10007 * size.width
                        let y: CGFloat = CGFloat(v)/10009 * size.height
                        let dy: CGFloat = i.isMultiple(of:2) ? 1 : -1
                        fuzz.move(to: CGPoint(x:x,y:y))
                        fuzz.addLine(to: CGPoint(x:x+1.6,y:y+dy))
                    }
                    ctx.stroke(fuzz, with:.color(.white.opacity(0.075)), lineWidth:0.7)
                }.clipShape(shape)
            }
            .overlay(shape.inset(by: inset).stroke(thread, style:stitch))
            .shadow(color:.black.opacity(0.24),radius:1,y:2)
            .allowsHitTesting(false)
    }
}

struct Plant: View, Animatable {
    let stage: Int
    let id: Int
    var open: CGFloat = 1
    var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }
    var body: some View {
        Canvas { ctx, size in draw(ctx, size) }.aspectRatio(1,contentMode:.fit)
    }
    func draw(_ context: GraphicsContext, _ size: CGSize) {
            var ctx = context
            let side = min(size.width,size.height)
            ctx.translateBy(x:size.width/2,y:size.height/2)
            ctx.scaleBy(x:side/100,y:side/100)
            let pink = petals[(id*5 + id/12*3 + id/4) % petals.count]
            func patch(_ c: GraphicsContext, _ rect: CGRect, _ color: Color) {
                let path = Path(ellipseIn: rect)
                c.fill(path.offsetBy(dx:0,dy:2),with:.color(.black.opacity(0.25)))
                c.fill(path,with:.linearGradient(Gradient(colors:[color,color.opacity(0.86)]),startPoint:CGPoint(x:0,y:rect.minY),endPoint:CGPoint(x:0,y:rect.maxY)))
                if side > 20 {
                    c.stroke(Path(ellipseIn:rect.insetBy(dx:3,dy:3)),with:.color(.white.opacity(0.52)),style:StrokeStyle(lineWidth:1.5,lineCap:.round,dash:[3,4]))
                }
            }
            if stage == 0 {
                ctx.rotate(by:.degrees(-35))
                patch(ctx,CGRect(x:-13,y:-20,width:26,height:40),Color(felt:0xe6b980))
                ctx.fill(Path(ellipseIn:CGRect(x:-7,y:-12,width:5,height:14)),with:.color(milk))
            } else {
                if stage < 3 {
                    ctx.fill(Path(roundedRect:CGRect(x:-4,y:stage == 1 ? 0 : -14,width:8,height:stage == 1 ? 34 : 52),cornerRadius:4),with:.color(Color(felt:0x9fcf58)))
                    for sign: Double in [-1.0,1.0] {
                        var leaf = ctx
                        leaf.translateBy(x:0,y:stage == 1 ? 15 : 30)
                        leaf.rotate(by:.degrees(sign*49))
                        patch(leaf,CGRect(x:-15,y:-49,width:30,height:51),Color(felt:sign < 0 ? 0x84d777 : 0xc2ec70))
                    }
                }
                if stage == 2 {
                    patch(ctx,CGRect(x:-19,y:-45,width:38,height:39),pink)
                } else if stage == 3 {
                    for i in 0..<6 {
                        var p = ctx
                        p.rotate(by:.degrees(Double(i)*60 + 16*(1-Double(open))))
                        let t = max(0,min(1,open*1.35-CGFloat(i)*0.07))
                        p.scaleBy(x:0.42+0.58*t,y:0.32+0.68*t)
                        patch(p,CGRect(x:-15,y:-48,width:30,height:43),pink)
                    }
                    patch(ctx,CGRect(x:-17,y:-17,width:34,height:34),id % 6 == 5 ? milk : honey)
                    ctx.fill(Path(ellipseIn:CGRect(x:-7,y:-8,width:7,height:7)),with:.color(milk))
                }
            }
    }
}
