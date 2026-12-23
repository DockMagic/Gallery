import SwiftUI

extension Color {
    init(ice hex: Int) {
        self.init(red: Double(hex >> 16 & 255)/255,green: Double(hex >> 8 & 255)/255,blue: Double(hex & 255)/255)
    }
    static let ink = Color(ice: 0x103654)
    static let slate = Color(ice: 0x365b77)
    static let sea = Color(ice: 0x0068aa)
    static let pale = Color(ice: 0xc9ecff)
    static let amber = Color(ice: 0xa63e0a)
}

func face(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
    .system(size:size,weight:weight,design:.rounded)
}

extension GraphicsContext {
    func slab(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ colors: [Color], _ edge: Color = .clear, _ line: CGFloat = 1) {
        guard w > 0, h > 0 else { return }
        let shape = Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:min(r,min(w,h)/2))
        fill(shape,with:.linearGradient(Gradient(colors:colors), startPoint:CGPoint(x:x,y:y),endPoint:CGPoint(x:x,y:y+h)))
        stroke(shape,with:.color(edge),lineWidth:line)
    }
    func crystal(_ x: CGFloat, _ y: CGFloat, _ radius: CGFloat, _ tint: Color, _ width: CGFloat = 1.6) {
        var p = Path()
        for i in 0..<6 {
            let a = CGFloat(i) * .pi/3
            func pt(_ u: CGFloat,_ v: CGFloat) -> CGPoint {
                CGPoint(x:x+radius*(u*cos(a)-v*sin(a)),y:y+radius*(u*sin(a)+v*cos(a)))
            }
            p.move(to: pt(0,0)); p.addLine(to:pt(0,1))
            p.move(to: pt(-0.24,0.84)); p.addLine(to: pt(0,0.6)); p.addLine(to: pt(0.24,0.84))
            if radius > 10 {
                p.move(to: pt(-0.15,0.42)); p.addLine(to:pt(0,0.29)); p.addLine(to:pt(0.15,0.42))
            }
        }
        stroke(p,with:.color(tint),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
    }
}

struct Snow: View {
    var color: Color = .white
    var body: some View {
        Canvas { ctx,s in
            let r = min(s.width,s.height)*0.425
            ctx.crystal(s.width/2,s.height/2+1,r,.ink.opacity(0.28),max(1.4,r*0.16))
            ctx.crystal(s.width/2,s.height/2-0.5,r,color,max(1.4,r*0.16))
        }
    }
}

struct Frost: View {
    var body: some View {
        ZStack {
            LinearGradient(colors:[Color(ice:0xf2fbff),Color(ice:0xc9e7f6),Color(ice:0x9ecae4)],startPoint:.topLeading,endPoint:.bottomTrailing)
            Canvas { ctx,s in
                for i in 0..<510 {
                    let x = CGFloat((i*97+i*i*23)%1049)/1049*s.width
                    let y = CGFloat((i*149+i*i*11)%1601)/1601*s.height
                    let d = CGFloat(i%4+1)*0.7
                    ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.52)))
                }
                ctx.crystal(s.width-152,19,52,.white.opacity(0.42),4)
                ctx.crystal(s.width-14,s.height-30,64,.white.opacity(0.42),4)
                ctx.crystal(47,s.height-17,49,.white.opacity(0.55),3)
            }
        }.clipped()
    }
}

struct Paper: View {
    var body: some View {
        RoundedRectangle(cornerRadius:7)
            .fill(LinearGradient(colors:[Color(ice:0xfffef6),Color(ice:0xfff3d9)],startPoint:.top,endPoint:.bottom))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(.white.opacity(0.9),lineWidth:1.5))
            .shadow(color:.ink.opacity(0.28),radius:0.6,y:1.5)
            .shadow(color:.ink.opacity(0.12),radius:3,y:3)
    }
}
struct Eyelet: View {
    var body: some View {
        Circle().fill(LinearGradient(colors:[.white,Color(ice:0x93836c),Color(ice:0xf3daaf)],startPoint:.top,endPoint:.bottom))
            .overlay(Circle().fill(Color.slate.gradient).padding(2.5))
            .overlay(Circle().strokeBorder(Color(ice:0xbda789),lineWidth:0.8))
            .frame(width:11,height:11)
    }
}

// The back wall and packets stay put. Only the transparent front, lip,
// thumb recess and attached paper label travel down the runners.
struct IceBin: View, Animatable {
    var foods: [Frozen]
    var opening: CGFloat
    var mini = false
    var focus = false
    var basket = false
    var animatableData: CGFloat {
        get { opening }
        set { opening = newValue }
    }
    var body: some View {
        Canvas { ctx,s in
            let w = s.width, h = s.height
            guard w > 10, h > 10 else { return }
            let travel: CGFloat = mini ? h*0.33 : 40
            let lip: CGFloat = mini ? h*(0.275+0.33*opening) : 25+travel*opening
            let base: CGFloat = mini ? h-2 : lip+68
            let corner: CGFloat = mini ? min(7,h*0.14) : 11
            let inset: CGFloat = mini ? 2 : 4
            let cap = mini ? max(1,Int(w/(w<53 ? 8 : 12))) : 6
            let count = min(cap,foods.count)
            let rim = Color(ice:0x497d9f)
            ctx.slab(inset,2,w-inset*2,base-2,corner,[Color(ice:0x305471),Color(ice:0x609abe),.pale],focus ? .white : rim,2)
            ctx.slab(inset+2,3,w-inset*2-4,3,1.5,[.white,.pale])
            if count > 0 {
                let tw = (w-inset*2-5)/CGFloat(count)
                let pw = min(mini ? 27 : 55, tw*1.08)
                for i in 0..<count {
                    let food = foods[i]
                    let palette: [Color] = [Color(ice:0xff866b),Color(ice:0xffbd44),Color(ice:0x58ccab),Color(ice:0xad95f4),Color(ice:0x59baff),Color(ice:0xf18cae)]
                    let seed = food.name.utf8.reduce(0) { ($0 + Int($1))%palette.count }
                    let color = palette[(seed+i)%palette.count]
                    var bag = ctx
                    let shift = min(8,2*log2(CGFloat(food.portions)+1))
                    let top = mini ? 2.5+h*0.007*(8-shift) : 7+(8-shift)*1.4
                    bag.translateBy(x: w/2 + (CGFloat(i)-CGFloat(count-1)/2)*min(tw,pw*0.97), y:top)
                    bag.rotate(by:.degrees(i%2 == 0 ? -5 : 6))
                    let hh = mini ? h*0.64 : 64
                    bag.slab(-pw*0.5,0,pw,hh,3,[.white,color.opacity(0.95),color,color],.ink.opacity(0.38))
                    bag.slab(-pw*0.51,0,pw*1.02,mini ? 3 : 6,1.5,[color,.white,color])
                    bag.slab(-pw*0.42,mini ? 4 : 8,pw*0.84,mini ? 1 : 2,1,[.white.opacity(0.9),.white.opacity(0.65)])
                    if !mini || h>36 {
                        let amount = min(1,log2(CGFloat(food.portions)+1)/5)
                        bag.slab(-pw*0.33,hh*0.28,pw*0.66,hh*0.33,2,[.white,Color(ice:0xfff3cf)])
                        bag.slab(-pw*0.24,hh*0.38,pw*0.48,1.8,1,[.ink,.slate])
                        bag.slab(-pw*0.24,hh*0.47,pw*0.48*amount,2,1,[color,color])
                    }
                }
            }
            let fh = base-lip
            ctx.slab(1.5,lip,w-3,fh,corner,[Color(ice:0xf6ffff),Color(ice:0x91d8ff).opacity(0.9),Color(ice:0xc0edff),Color(ice:0x69add6),Color(ice:0x458bb9)],Color(ice:0x467da2),1.5)
            ctx.slab(3,lip+1,w-6,fh-4,corner-1,[.white.opacity(0.18),.pale.opacity(0.16)],.white.opacity(0.76),1)
            let lipH: CGFloat = mini ? min(fh*0.24,5) : 8
            ctx.slab(1.5,lip-1,w-3,lipH,lipH/2,[.white,.white,.pale,Color(ice:0x70b4d4)],.white.opacity(0.8))
            // Clusters of rime along the glass, kept inside the lip.
            for i in 0..<(mini ? 21 : 65) {
                let f = CGFloat((i*73)%101)/101
                let d = CGFloat(2+(i*17)%6)*(mini ? 0.53 : 1)
                let x = 4+f*(w-14)
                let y = lip-1.8+CGFloat(i%3)
                ctx.fill(Path(ellipseIn:CGRect(x:x,y:y,width:d,height:d)),with:.color(.white.opacity(0.82)))
            }
            if basket {
                let spacing: CGFloat = mini ? 7 : 14
                for col in 1..<max(2,Int((w-4)/spacing)) {
                    let x = 2+CGFloat(col)*spacing
                    ctx.slab(x,lip+lipH,mini ? 1.6 : 3,fh-lipH-3,1,[.white,.pale,.white],rim.opacity(0.42),0.7)
                }
                for j in 1...2 {
                    ctx.slab(3,lip+lipH+(fh-lipH)*CGFloat(j)/3,w-6,mini ? 1:2,1,[.white,.pale],rim.opacity(0.42),0.6)
                }
            }
            let hw = w*0.42
            let hy = lip + lipH + (mini ? 0.7 : 2)
            let hh = mini ? min(8,fh*0.26) : 11
            ctx.slab((w-hw)/2,hy,hw,hh,hh/2,[Color(ice:0x123a58),rim,Color(ice:0x7ec8e9)],.white.opacity(0.85))
            ctx.slab((w-hw)/2+1.5,hy,hw-3,hh*0.38,hh/5,[.white,.pale])
            let radius = min(w*0.122, fh*0.26)
            for k in 0..<2 {
                let x = k==0 ? radius+4 : w-radius-4
                let y = lip+fh*0.56
                let r = k == 0 ? radius*0.78 : radius
                let sw: CGFloat = max(1.1,r*0.15)
                ctx.crystal(x,y+1,r,.sea.opacity(0.47),sw)
                ctx.crystal(x,y,r,.white,sw)
            }
            if fh > 30 {
                for i in 0..<49 {
                    let px = 4 + CGFloat((i*193)%107)/107*(w-10)
                    let py = lip + fh - 6 - CGFloat((i*i+3*i)%31)/31*fh*0.26
                    let d = CGFloat(i%3)+0.75
                    ctx.fill(Path(ellipseIn:CGRect(x:px,y:py,width:d,height:d)),with:.color(.white.opacity(0.38)))
                }
            }
            if foods.count > count {
                let label = "+\(foods.count-count)"
                let mid = mini ? CGPoint(x:w/2,y:base-6.5) : CGPoint(x:w-31,y:lip+16)
                let width = min(w-3,CGFloat(label.count)*6.8+(mini ? 3:10))
                let height: CGFloat = mini ? 11.6 : 16
                ctx.slab(mid.x-width/2,mid.y-height/2,width,height,mini ? 3:8,
                         [.white,Color(ice:0xfff3d9)],mini ? .clear : rim)
                ctx.draw(Text(label).font(face(mini ? 10:12,.heavy).width(.condensed)).foregroundColor(.ink),at:mid)
            }
        }
    }
}

struct Vapor: View, Animatable {
    var phase: CGFloat
    var mini: Bool
    var animatableData: CGFloat {
        get { phase }
        set { phase = newValue }
    }
    var body: some View {
        Canvas { ctx,s in
            let t = phase
            guard t>0, t<1 else { return }
            for i in 0..<9 {
                let u = CGFloat(i-4)/4
                let scale = mini ? min(s.width/180,s.height/100) : 1
                let x = s.width/2 + u*(23+48*t)*scale
                let y = (mini ? s.height*0.53 : 55) - (34*t+CGFloat((i*7)%9))*scale
                let r = max(0,min(s.width/5,(12+15*t)*scale,y-0.5,x-0.5,s.width-x-0.5))
                if r <= 0 { continue }
                let center = CGPoint(x:x,y:y)
                let color = Color.white.opacity(0.64*sin(Double.pi*Double(t)))
                ctx.fill(Path(ellipseIn:CGRect(x:x-r,y:y-r,width:r*2,height:r*2)),with:.radialGradient(Gradient(colors:[color,.clear]),center:center,startRadius:0,endRadius:r))
            }
        }.allowsHitTesting(false)
    }
}
struct ColdBreath: View {
    let open: Bool
    var mini = false
    @Environment(\.accessibilityReduceMotion) var still
    @State private var phase: CGFloat = 0
    var body: some View {
        Vapor(phase:still ? 0 : phase,mini:mini)
            .onChange(of:open) { _,new in
                if new && !still {
                    withAnimation(.easeOut(duration:0.7)) { phase = 1 }
                } else {
                    var reset = Transaction(animation:nil)
                    reset.disablesAnimations = true
                    withTransaction(reset) { phase = 0 }
                }
            }
    }
}

