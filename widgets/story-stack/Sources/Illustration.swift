import SwiftUI

extension Color {
    init(ink n: Int) {
        self.init(red: Double(n >> 16 & 255)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
    }
    static let cream = Color(ink: 0xffefd0)
    static let brass = Color(ink: 0xffcd78)
    static let dusk = Color(ink: 0x171931)
    static let lavender = Color(ink: 0xbfbddc)
}

func storySeed(_ title: String) -> Int {
    StoryRules.key(title).utf8.reduce(17) { ($0 * 31 + Int($1)) % 100003 }
}

private extension GraphicsContext {
    func box(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ r: CGFloat,_ color: Color) {
        fill(Path(roundedRect: CGRect(x:x,y:y,width:w,height:h),cornerRadius:r),with:.color(color))
    }
    func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat,_ color: Color) {
        fill(Path(ellipseIn: CGRect(x:x,y:y,width:w,height:h)),with:.color(color))
    }
    func wash(_ path: Path, _ start: CGPoint, _ end: CGPoint, _ colors: [Color]) {
        fill(path, with: .linearGradient(Gradient(colors:colors),startPoint:start,endPoint:end))
    }
    func glow(_ p: CGPoint, _ radius: CGFloat, _ color: Color) {
        let area = CGRect(x:p.x-radius,y:p.y-radius,width:2*radius,height:2*radius)
        fill(Path(ellipseIn:area),with:.radialGradient(Gradient(colors:[color,color.opacity(0)]),center:p,startRadius:0,endRadius:radius))
    }
    func thread(_ x: CGFloat,_ y: CGFloat,_ a: CGFloat,_ b: CGFloat,_ width: CGFloat,_ color: Color) {
        var p = Path()
        p.move(to:CGPoint(x:x,y:y))
        p.addLine(to:CGPoint(x:a,y:b))
        stroke(p,with:.color(color),lineWidth:width)
    }
    func star(_ x: CGFloat,_ y: CGFloat,_ r: CGFloat,_ color: Color, points: Int = 4) {
        var p = Path()
        for i in 0..<(points*2) {
            let angle = CGFloat(i) * .pi / CGFloat(points) - .pi/2
            let length = i%2 == 0 ? r : r * (points == 4 ? 0.28 : 0.48)
            let v = CGPoint(x:x+cos(angle)*length, y:y+sin(angle)*length)
            if i == 0 { p.move(to:v) } else { p.addLine(to:v) }
        }
        p.closeSubpath()
        fill(p,with:.color(color))
    }
}

struct ClothBook {
    let title: String
    var seed: Int { storySeed(title) }
    var color: Color {
        let colors = [0xb73753,0x227673,0xb74246,0x276d87,0x387d98,0xb35129,0x7458ae,0x387456,0xae3643,0x215789]
        return Color(ink:colors[seed % colors.count])
    }

    // The rounded binding, inset page block, cover boards and foil are separate layers.
    func draw(_ source: GraphicsContext, width w: CGFloat, height h: CGFloat, unitColor: Color? = nil) {
        var g = source
        g.translateBy(x:-w/2,y:-h/2)
        let r = min(h*0.29,w*0.08)
        let cloth = unitColor ?? color
        let page = min(w*0.15,max(2,h*0.72))
        let b = w-page
        let trim = max(0.55,h*0.11)
        let gilt = Color(ink:0xffdf86)
        g.box(0,0,w,h,r,cloth)
        g.box(b-1,trim,page+0.5,h-2*trim,trim*0.5,.cream)
        g.wash(Path(CGRect(x:b,y:trim,width:page-0.5,height:h-2*trim)),CGPoint(x:b,y:0),CGPoint(x:w,y:0),[Color(ink:0xa06b43),.cream,.brass.opacity(0.35)])
        if h > 6 {
            for j in [0.32,0.54,0.71] as [CGFloat] {
                g.thread(b,h*j,w-1,h*j,0.45,Color(ink:0x81452a).opacity(0.55))
            }
        }
        let binding = Path(roundedRect:CGRect(x:0,y:0,width:b+trim,height:h),cornerRadius:r)
        g.fill(binding,with:.color(cloth))
        g.wash(binding,.zero,CGPoint(x:0,y:h),[.black.opacity(0.4),.white.opacity(0.28),.white.opacity(0.025),.black.opacity(0.06),.black.opacity(0.48)])
        if h >= 10 {
            var weave = g
            weave.clip(to:binding)
            for i in stride(from:0 as CGFloat,to:b,by:2) {
                weave.thread(i,0,i-1.5,h,0.6,.white.opacity(0.105))
            }
            for i in stride(from:1 as CGFloat,to:h,by:2) {
                weave.thread(0,i,b,i,0.5,.black.opacity(0.13))
            }
        }
        let edge = unitColor == nil ? min(h*0.55,b*0.14) : 1.5
        for x in [edge,b-edge] {
            g.thread(x+0.6,0.6,x+0.6,h-0.5,1,.black.opacity(0.35))
            g.thread(x,0.5,x,h-0.45,max(0.9,trim*0.69),gilt)
            if h > 8 && unitColor == nil {
                let x2 = x + (x < b/2 ? -1 : 1)*min(3,edge*0.45)
                g.thread(x2,0.6,x2,h-0.6,0.7,gilt)
            }
        }
        if unitColor != nil {
            let word = Text(title).font(.system(size:max(10,h*0.77),weight:.bold)).fontWidth(.compressed).foregroundColor(.cream)
            g.draw(word,at:CGPoint(x:b/2,y:h*0.46))
            return
        }
        if h >= 11.8 && b >= 48 {
            var size = max(10,min(h*0.79,13.5))
            let available = b - 2*edge - 5
            func label(_ s:String) -> GraphicsContext.ResolvedText {
                g.resolve(Text(s).font(.system(size:size,weight:.bold,design:.serif)).foregroundColor(Color(ink:0xffe79d)))
            }
            var name = String(title.prefix(60))
            if name != title { name += "…" }
            let space = CGSize(width:1000,height:h+6)
            while size > 10 && label(name).measure(in:space).width > available {
                size = max(10,size-0.5)
            }
            while name.count > 1 && label(name).measure(in:space).width > available {
                name = String(name.dropLast(2)) + "…"
            }
            if name == title || name.count >= 3 {
                g.draw(label(name),at:CGPoint(x:b/2,y:h*0.47))
                return
            }
        }
        if h >= 5 { g.star(b*0.5,h*0.5,h*0.39,gilt) }
        if b > 22 {
            for x in [b*0.31,b*0.69] { g.thread(x-b*0.08,h/2,x+b*0.08,h/2,0.8,gilt.opacity(0.88)) }
        }
    }
}

private func drawLamp(_ source: GraphicsContext, at foot: CGPoint, height: CGFloat) {
    var g = source
    g.translateBy(x:foot.x,y:foot.y)
    g.scaleBy(x:height/100,y:height/100)
    let bronze = Color(ink:0x874322)
    let metal: [Color] = [bronze,.brass,.cream,.brass,bronze]
    g.oval(-25,-5,52,8,.black.opacity(0.4))
    g.wash(Path(ellipseIn:CGRect(x:-19,y:-10,width:38,height:11)),CGPoint(x:-19,y:0),CGPoint(x:19,y:0),metal)
    g.oval(-17,-10,34,7,Color(ink:0x542944))
    g.wash(Path(CGRect(x:-3,y:-64,width:6,height:35)),CGPoint(x:-3,y:0),CGPoint(x:3,y:0),metal)
    g.thread(19,-60,19,-30,1.7,.brass)
    g.oval(16,-33,6,7,.brass)
    let body = Path { p in
        p.move(to:CGPoint(x:-6,y:-38))
        p.addCurve(to:CGPoint(x:-11,y:-6),control1:CGPoint(x:-5,y:-26),control2:CGPoint(x:-27,y:-23))
        p.addQuadCurve(to:CGPoint(x:11,y:-6),control:CGPoint(x:0,y:-2))
        p.addCurve(to:CGPoint(x:6,y:-38),control1:CGPoint(x:27,y:-23),control2:CGPoint(x:5,y:-26))
        p.closeSubpath()
    }
    g.fill(body,with:.radialGradient(Gradient(colors:[Color(ink:0xb3edcb),Color(ink:0x479596),Color(ink:0x274065),Color(ink:0x171c3b)]),center:CGPoint(x:-7,y:-25),startRadius:1,endRadius:27))
    g.oval(-10,-26,4,7,.cream.opacity(0.7))
    g.wash(Path(roundedRect:CGRect(x:-8,y:-40,width:16,height:5),cornerRadius:2),CGPoint(x:-8,y:0),CGPoint(x:8,y:0),metal)
    g.star(3,-17,5.5,.brass)
    g.oval(-3.5,-100,7,8,.brass)
    g.glow(CGPoint(x:0,y:-53),52,.brass.opacity(0.56))
    g.oval(-33,-62,66,14,Color(ink:0xfff6ba))
    let shade = Path { p in
        p.move(to:CGPoint(x:-21,y:-92))
        p.addQuadCurve(to:CGPoint(x:21,y:-92),control:CGPoint(x:0,y:-98))
        p.addLine(to:CGPoint(x:34,y:-55))
        p.addQuadCurve(to:CGPoint(x:-34,y:-55),control:CGPoint(x:0,y:-45))
        p.closeSubpath()
    }
    g.wash(shade,CGPoint(x:-34,y:0),CGPoint(x:34,y:0),[Color(ink:0xea802f),.brass,Color(ink:0xfff4a8),.brass,Color(ink:0xd7682d)])
    var pleats = g
    pleats.clip(to:shade)
    for i in -4...4 {
        let x = CGFloat(i)
        pleats.thread(x*5,-96,x*8.8,-49,1.5,bronze.opacity(0.22))
    }
    for i in -1...1 { g.star(CGFloat(i)*17,-71,5.2,bronze.opacity(0.73),points:5) }
    g.stroke(shade,with:.color(Color(ink:0xffb955)),lineWidth:1.8)
    g.thread(-20,-92,20,-92,2.4,bronze.opacity(0.75))
}

struct Landing {
    var lift: CGFloat
    var tilt: Double
    var squash: CGFloat
    init(_ phase: Double) {
        let t = min(1,max(0,phase))*0.72
        if t < 0.4 {
            let u = t/0.4
            lift = 1 - u*u
            tilt = -10 + 7*u
            squash = 0
        } else if t < 0.46 {
            let u = (t-0.4)/0.06
            lift = 0
            tilt = -3*(1-u)
            squash = sin(u * .pi)
        } else if t < 0.64 {
            let u = (t-0.46)/0.18
            lift = 0.20 * 4*u*(1-u)
            tilt = 4*sin(u * .pi)
            squash = 0
        } else {
            let u = (t-0.64)/0.08
            lift = 0
            tilt = 0
            squash = max(0,sin(.pi * min(1,u)))*0.45
        }
    }
}

struct Bedroom: View {
    var readings: [Reading]
    var artWidth: CGFloat
    var artHeight: CGFloat
    var pulse: UUID
    var popup = false
    var stacked = false
    @Environment(\.accessibilityReduceMotion) private var reduced

    var body: some View {
        Color.clear.keyframeAnimator(initialValue: 1.0, trigger: pulse) { _,phase in
            Canvas { g, size in
                paint(&g,size,Landing(reduced ? 1 : phase))
            }
        } keyframes: { _ in
            MoveKeyframe(0)
            LinearKeyframe(1, duration: reduced ? 0 : 0.72)
        }
    }

    private func paint(_ g: inout GraphicsContext, _ size: CGSize, _ landing: Landing) {
        let w = size.width, h = size.height
        let floor = h - artHeight * 0.215
        let y = h - artHeight * 0.136
        let x = w - artWidth
        let tiny = artWidth < 60
        // Keep the lamp in place when the bottom tile widens the pile.
        let lampArea = popup || stacked ? artWidth : min(artWidth,w*0.515)
        let lampH = min(artHeight*(popup ? 0.68 : 0.77),lampArea*0.44)
        let lampX = w - max(lampH*0.45,lampArea*0.185)
        let lamp = CGPoint(x:lampX,y:y-lampH*0.028)
        g.wash(Path(CGRect(origin:.zero,size:size)),.zero,CGPoint(x:0,y:h),[Color(ink:0x151831),Color(ink:0x2c3161),Color(ink:0x624363)])
        do {
            for i in 0..<15 {
                let px = x + artWidth * CGFloat((i*37+7)%93)/100
                let py = h-artHeight+artHeight * CGFloat((i*17+10)%58)/100
                if i%4 == 0 { g.star(px,py,artHeight*0.027,.brass.opacity(0.85)) }
                else { g.oval(px,py,max(1,lampH*0.013),max(1,lampH*0.013),.cream.opacity(0.54)) }
            }
        }
        let board = max(1.0,artHeight*0.045)
        g.box(0,floor-board,w,board,0,Color(ink:0x30213e))
        g.thread(0,floor-board,w,floor-board,max(0.6,board*0.24),.brass.opacity(0.5))
        g.wash(Path(CGRect(x:0,y:floor,width:w,height:h-floor)),CGPoint(x:0,y:floor),CGPoint(x:0,y:h),[Color(ink:0x633445),Color(ink:0x9a5751),Color(ink:0x48243b)])
        for i in -10...10 {
            let a = w/2 + CGFloat(i)*max(12,artHeight*0.24)
            g.thread(a,floor,a+CGFloat(i)*artHeight*0.05,h, max(0.6,artHeight*0.006),.dusk.opacity(0.65))
        }
        g.thread(0,y+artHeight*0.051,w,y+artHeight*0.051,1,.dusk.opacity(0.42))
        if !stacked {
            let veil = Path(CGRect(x:0,y:0,width:x+0.1*w,height:h))
            g.wash(veil,CGPoint(x:x-0.08*w,y:0),CGPoint(x:x+0.093*w,y:0),[Color.dusk.opacity(popup ? 0.28 : 0.63),.clear])
        }
        do {
            g.glow(CGPoint(x:lampX,y:y-lampH*0.55),lampH*0.88,Color(ink:0xff993f).opacity(0.6))
            g.oval(lampX-lampH*0.8,y-lampH*0.088,lampH*1.4,lampH*0.18,.brass.opacity(0.25))
            drawLamp(g,at:lamp,height:lampH)
        }
        guard !readings.isEmpty else { return }
        let area = lampX - lampH*0.32 - x
        let spineW = area * 0.91
        let center = x + area * 0.5
        let thickness: CGFloat = popup ? 19 : max(4,min(14.5,artHeight*0.145))
        let capacity = max(1,Int(artHeight * (popup ? 0.405 : (tiny ? 0.40 : stacked ? 0.45 : 0.51)) / thickness))
        let visible = readings.suffix(capacity)
        let hidden = readings.count - visible.count
        var baseline = y
        g.oval(x+area*0.01,y-thickness*0.32,area,thickness*0.62,.black.opacity(0.42))
        for (i,item) in visible.enumerated() {
            let book = ClothBook(title:item.title)
            let seed = book.seed
            let top = i == visible.count-1
            let variation: CGFloat = artWidth > lampArea ? 0.005 : 0.01
            let bw = spineW * (1 - CGFloat(seed%13)*variation)
            let bh = thickness*(0.94+CGFloat(seed%5)*0.03)*(1-landing.squash*(top ? 0.21 : 0.037))
            let cx = center + CGFloat(seed%9-4)*area*0.009
            let tilt = top ? landing.tilt : 0
            // Reserve space for both raised corners and the side Dock caption.
            let clearance = baseline - bh - (h-artHeight) - (stacked ? 3 : 2)
            let range = max(0,clearance-bw*0.174)
            let travel = min(popup ? CGFloat(85) : 40,range)
            let lift = top ? travel*landing.lift + abs(sin(tilt * .pi/180))*bw/2 : 0
            var layer = g
            let lean = top && !popup ? min(cx-x-bw*0.31,area*0.18)*landing.lift : 0
            layer.translateBy(x:cx-lean,y:baseline-bh/2-lift)
            if top && !popup { layer.scaleBy(x:1-0.4*landing.lift,y:1) }
            layer.rotate(by:.degrees(tilt))
            book.draw(layer,width:bw,height:bh)
            baseline -= bh
        }
        if hidden > 0 && landing.lift == 0 && landing.tilt == 0 && landing.squash < 0.01 {
            let label = Text("+"+StoryRules.number(hidden)).font(.system(size:popup ? 12 : 10,weight:.bold,design:tiny ? .default : .rounded)).fontWidth(tiny || hidden >= 1000 ? .compressed : .standard).foregroundColor(.cream)
            let measure = g.resolve(label).measure(in:CGSize(width:200,height:20))
            let pos = CGPoint(x:center,y:popup ? y+(h-y)*0.38 : baseline - (stacked || tiny ? 6.4 : 8))
            let tag = CGRect(x:pos.x-measure.width/2-3,y:pos.y-measure.height/2,width:measure.width+6,height:measure.height)
            if tag.width <= area+1 {
                g.box(tag.minX,tag.minY,tag.width,tag.height,4,.dusk)
                g.draw(label,at:pos)
            }
        }
    }
}
