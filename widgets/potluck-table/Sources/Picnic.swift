import SwiftUI

extension Color {
    init(_ hex: Int) {
        self.init(red: Double((hex >> 16) & 255) / 255, green: Double((hex >> 8) & 255) / 255, blue: Double(hex & 255) / 255)
    }
    static let ink = Color(0x3D251D)
    static let paper = Color(0xFFF6DF)
    static let redInk = Color(0xA42B20)
    static let basil = Color(0x225E45)
    static let umber = Color(0x79503B)
}
func type(_ size: CGFloat, _ weight: Font.Weight = .semibold) -> Font {
    .system(size: size, weight: weight, design: .rounded)
}
func serif(_ size: CGFloat) -> Font { .system(size: size, weight: .bold, design: .serif) }

struct Gingham: View {
    var pitch: CGFloat
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(0xFFF0D8)))
            for i in stride(from: CGFloat.zero, to: max(w,h), by: pitch*2) {
                for r in [CGRect(x:i,y:0,width:pitch,height:h), CGRect(x:0,y:i,width:w,height:pitch)] {
                    ctx.fill(Path(r), with:.color(Color(0xC3211A).opacity(0.49)))
                }
            }
            for y in stride(from: CGFloat.zero, to: h, by: 2) {
                ctx.fill(Path(CGRect(x:0,y:y,width:w,height:0.6)),with:.color(.white.opacity(0.17)))
            }
            for x in stride(from: CGFloat.zero, to: w, by: 3) {
                ctx.fill(Path(CGRect(x:x,y:0,width:0.6,height:h)),with:.color(.ink.opacity(0.07)))
            }
        }
    }
}

struct Oak: View {
    var body: some View {
        Canvas { ctx, size in
            let w = size.width, h = size.height
            ctx.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[Color(0xF7D399),Color(0xDDA465),Color(0xCB894B)]),startPoint:.zero,endPoint:CGPoint(x:w*0.4,y:h)))
            for i in 0..<Int(h/3 + 1) {
                let y = CGFloat(i)*3
                var p = Path()
                for x in stride(from: CGFloat.zero, through: w+10, by: 10) {
                    let v = CGPoint(x:x, y:y + 1.5*sin(x/52+y/31) + 0.7*cos(x/22+y/19))
                    if x == 0 { p.move(to:v) } else { p.addLine(to:v) }
                }
                ctx.stroke(p,with:.color(i%3 == 0 ? .white.opacity(0.15) : .umber.opacity(0.11)),lineWidth: i%8 == 0 ? 2 : 0.7)
            }
        }
    }
}

// A 100-point ceramic setting. All the food is drawn in the plate's coordinates.
struct Paint {
    var g: GraphicsContext
    func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Int,_ opacity: Double = 1) {
        g.fill(Path(ellipseIn:CGRect(x:x-w/2,y:y-h/2,width:w,height:h)),with:.color(Color(color).opacity(opacity)))
    }
    func disc(_ r: CGFloat, _ a: Int, _ b: Int, y: CGFloat = 49) {
        let p = Path(ellipseIn:CGRect(x:50-r,y:y-r,width:r*2,height:r*2))
        g.fill(p,with:.linearGradient(Gradient(colors:[Color(a),Color(b)]),startPoint:CGPoint(x:30,y:y-r),endPoint:CGPoint(x:70,y:y+r)))
    }
    func line(_ points: [CGFloat], _ color: Int, _ width: CGFloat, fill: Bool = false) {
        guard points.count >= 4 else { return }
        var p = Path()
        p.move(to:CGPoint(x:points[0],y:points[1]))
        for i in stride(from:2,to:points.count-1,by:2) { p.addLine(to:CGPoint(x:points[i],y:points[i+1])) }
        if fill { p.closeSubpath(); g.fill(p,with:.color(Color(color))) }
        else { g.stroke(p,with:.color(Color(color)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round)) }
    }
    func slab(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ r: CGFloat, _ color: Int) {
        g.fill(Path(roundedRect:CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(Color(color)))
    }
    func at(_ x: CGFloat,_ y: CGFloat,_ angle: Double = 0) -> Paint {
        var c = g
        c.translateBy(x:x,y:y)
        c.rotate(by:.degrees(angle))
        return Paint(g:c)
    }
    func leaf(_ x: CGFloat,_ y: CGFloat,_ angle: Double, _ shade: Int = 0x448130) {
        let c = at(x,y,angle)
        c.oval(0,1,11,20,0x234723)
        c.oval(0,-1,11,19,shade)
        c.line([0,7,0,-6],0xACCA50,1.5)
    }
    func plate() {
        disc(46,0x967458,0x917357,y:52)
        disc(46,0xFFFFFF,0xDDD5BE)
        disc(43,0x296355,0x2F574F)
        disc(41,0xFFFEF5,0xF1EBD6)
        disc(34,0xBEBAA8,0xFFFFFF)
        disc(32,0xE7E0CF,0xFFFDF3)
    }
    func cutleryScaled() {
        var c = g
        c.scaleBy(x:1.23,y:1.23)
        Paint(g:c).cutlery()
    }
    func cutlery() {
        let fork = at(36,47,-9)
        let knife = at(61,47,9)
        for c in [fork,knife] {
            c.slab(-3,0,8,32,4,0x7B7464)
            c.slab(-4,-2,7,32,3,0x465452)
            c.slab(-3,0,2,26,1,0xC8D5CC)
        }
        fork.slab(-9,-13,17,14,7,0x465452)
        for x: CGFloat in [-7,0,7] { fork.line([x,-11,x,-26],0x465452,4) }
        knife.line([-4,1,-4,-27,2,-24,7,-13,7,1],0x465452,0,fill:true)
        knife.line([-2,-20,-2,-3],0xD3DBD6,2)
    }
    func miniature(_ d: Dish) {
        switch d.course {
        case .main:
            disc(39,0xD57B24,0x913D1D)
            disc(34,0xFFD968,0xFFAC27)
            oval(33,33,18,19,0xC62619)
            oval(65,40,20,20,0xBD2216)
            oval(41,68,19,19,0xBE1D11)
            oval(69,65,14,14,0xCD2714)
            leaf(44,48,-55)
            leaf(54,27,25)
        case .side:
            disc(37,0x82A934,0x2B651C)
            oval(35,54,24,25,0xE42B1F)
            oval(60,34,24,25,0xFFF7C3)
        case .starter:
            let c = at(50,49,32)
            c.slab(-23,-36,46,72,17,0xAA5523)
            c.slab(-19,-32,38,62,15,0xFFD283)
            c.oval(1,-9,28,26,0xC62917)
            c.oval(-3,13,16,19,0x377329)
        case .drinks:
            disc(38,0xB9DDDF,0x46809B)
            disc(31,0xFFCC21,0xEE741A)
            line([56,51,62,21,79,12],0xA51F21,8)
            oval(33,57,32,32,0xFFFBC2)
            oval(33,57,21,21,0xFFCC00)
        case .dessert:
            disc(38,0xEFAC47,0x9E4115)
            disc(32,0xCE1737,0x8F162A)
            for x: CGFloat in [38,62] {
                line([x,21,x,78],0xFFD264,9)
                line([21,x,78,x],0xFFD264,9)
            }
        case .supplies:
            slab(25,16,50,68,3,0x337A78)
            slab(20,45,60,14,2,0xFFCA50)
        }
    }
    func draw(_ d: Dish?, small: Bool) {
        plate()
        if small && d == nil {
            let silver = at(-12,-11)
            silver.cutleryScaled()
            return
        }
        guard let d else { cutlery(); return }
        if small { miniature(d); return }
        let n = min(9, 3 + Int(sqrt(Double(max(0,d.portions)))*1.3))
        let seed = d.name.utf8.reduce(0) { ($0 + Int($1)) % 33 }
        let food = at(50,49,Double(seed-16))
        switch d.course {
        case .starter:
            for i in 0..<min(5,n-1) {
                let c = food.at(0,0,Double(i)*360/Double(min(5,n-1))).at(0,-20)
                c.slab(-10,-14,22,31,9,0x8C3F19)
                c.slab(-11,-16,22,29,9,0xE09438)
                c.slab(-8,-14,16,23,7,0xFFDF8B)
                c.oval(0,0,14,15,0xB51D14)
                c.oval(-1,-2,13,12,0xF04D25)
                c.oval(-4,-4,4,3,0xFFB064)
                c.oval(4,-8,6,10,0x498021)
            }
            food.leaf(0,0,65)
        case .main:
            // Tomato, fresh cheese and basil on a raised golden crust.
            disc(37,0x843A12,0x7A3513,y:51)
            disc(37,0xFFD267,0xD6791F)
            disc(32,0xB42A13,0xE24B19)
            disc(29,0xFFDE75,0xFFB535)
            for i in 0..<n {
                let c = food.at(0,0,Double(i)*360/Double(n))
                c.oval(0,-21,13,14,0x942117)
                c.oval(0,-22,13,12,0xDD361D)
                c.oval(-2,-24,5,3,0xFF7450)
                c.oval(8,-12,8,9,0xFFF3C7)
                c.oval(-3,-34,6,2,0xB5611B)
            }
            food.leaf(-5,-3,-47)
            food.leaf(6,5,55)
        case .side:
            disc(33,0x779932,0x34602A)
            for i in 0..<n+3 {
                let c = food.at(0,0,Double(i)*360/Double(n+3))
                c.leaf(0,-26,35,i%2 == 0 ? 0x8BBF36 : 0x4E9427)
                if i%2 == 0 {
                    c.oval(-2,-17,14,15,0xAA231D)
                    c.oval(-3,-19,13,13,0xF7481D)
                    c.oval(-5,-21,5,4,0xFF9978)
                } else {
                    c.slab(-4,-21,9,10,2,0xFFF1C4)
                }
            }
            food.oval(0,1,19,17,0x19583D)
            food.oval(0,0,14,13,0xC9E56B)
        case .dessert:
            disc(36,0x8F391E,0x993619,y:51)
            disc(36,0xFFCC79,0xDB842F)
            disc(31,0x8F162D,0xC61E35)
            for i in 0..<n*3 {
                let c = food.at(0,0,Double(i)*360/Double(n*3))
                c.oval(0,-33,8,7,0xFFBE54)
                c.oval(0,-24,9,10,i%2 == 0 ? 0xF6444D : 0xAC133B)
            }
            for angle: Double in [40,130] {
                let c = food.at(0,0,angle)
                for i: CGFloat in [-18,0,18] {
                    let v: CGFloat = i == 0 ? 30 : 25
                    c.line([i+1,-v,i+1,v],0xA44D20,7)
                    c.line([i,-v,i,v],0xFFCB6F,6)
                    c.line([i-2,-v,i-2,v],0xFFEB98,1.5)
                }
            }
        case .drinks:
            disc(34,0xA0DCD9,0x4C7989)
            disc(31,0xFFDF64,0xED7E1D)
            food.line([9,3,16,-33,32,-40],0xAA352D,6)
            food.line([7,1,14,-34,30,-41],0xFFFCDF,2)
            for i in 0..<n/2 {
                let c = food.at(0,0,Double(i)*360/Double(n/2))
                c.slab(-7,-25,14,14,4,0xFFF3C2)
            }
            food.leaf(-14,-17,-20)
            food.oval(-15,11,34,34,0xFFFBDB)
            food.oval(-15,11,29,29,0xFFBF1A)
            for i in 0..<6 { food.at(-15,11,Double(i)*60).line([0,0,0,14],0xFFF8BD,2) }
        case .supplies:
            food.slab(-24,-31,48,66,3,0x253C45)
            food.slab(-26,-34,48,66,3,0x43868C)
            food.slab(-22,-34,3,66,0,0xB2DAD2)
            food.slab(-16,-34,2,66,0,0xB2DAD2)
            let c = food.at(-49,-48)
            c.cutlery()
            food.slab(-27,0,51,13,3,0xC65614)
            food.slab(-27,-2,51,11,3,0xFFB431)
            food.oval(0,3,14,14,0xFFE489)
        }
    }
}

struct Setting: View {
    var dish: Dish? = nil
    var body: some View {
        Canvas { ctx, size in
            let s = min(size.width,size.height)/100
            ctx.translateBy(x:(size.width-100*s)/2,y:(size.height-100*s)/2)
            ctx.scaleBy(x:s,y:s)
            Paint(g:ctx).draw(dish,small:s<0.23)
        }
        .aspectRatio(1,contentMode:.fit)
    }
}

struct Drop: AnimatableModifier {
    var time: CGFloat
    let distance: CGFloat
    var drift: CGFloat = 0
    var animatableData: CGFloat {
        get { time }
        set { time = newValue }
    }
    var lift: CGFloat {
        if time < 0.6 { return 1 - pow(time/0.6,2) }
        return max(0, sin((time-0.6)*2.5 * .pi)) * (6/56)
    }
    func body(content: Content) -> some View {
        content
            .scaleEffect(1 - (distance < 50 ? 0.52 : 0.20)*lift)
            .rotationEffect(.degrees(Double(lift)*(-21)))
            .offset(x:drift*lift,y:-distance*lift)
    }
}
struct Placed: View {
    let dish: Dish?
    var flight: CGFloat = 0
    var drift: CGFloat = 0
    @State private var t: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        ZStack {
            Circle().fill(.black.opacity(0.26)).scaleEffect(0.92).offset(y:1.4).blur(radius:1.7)
            Setting(dish:dish)
                .modifier(Drop(time:reduce || flight == 0 ? 1 : t,distance:flight,drift:drift))
        }
        .aspectRatio(1,contentMode:.fit)
        .onAppear {
            if flight > 0 && !reduce { withAnimation(.linear(duration:0.5)) { t = 1 } }
        }
    }
}
