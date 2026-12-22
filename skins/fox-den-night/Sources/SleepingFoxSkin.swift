import SwiftUI
import DockMagicKit

func ink(_ n: Int) -> Color {
    Color(red: Double(n >> 16)/255, green: Double(n >> 8 & 255)/255, blue: Double(n & 255)/255)
}

struct SleepingFoxSkin: DockSkin {
    let id = "sleeping-fox"
    let name = "Sleeping Fox"
    var shell: SkinShell { SkinShell(cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .mocha, hover: .clear, pressed: .clear, selected: ink(0xffb259).opacity(0.12),
                   text: ink(0xfff2d4), secondaryText: ink(0xf6dcb7), separator: ink(0xb18b5a))
    }
    func background(_ c: SkinContext) -> some View { Den(c: c) }
}

struct Clearing {
    let size: CGSize
    let side: Bool
    let obstacles: [CGRect]
    var bounds: CGRect { CGRect(origin: .zero, size: size) }

    // Find a complete pocket between adjacent controls, even when their spacing changes.
    func pocket(_ target: CGPoint, width: CGFloat, height: CGFloat) -> CGRect {
        var r = bounds.insetBy(dx: 0.5, dy: 0.5)
        for b in obstacles where b.minY <= target.y && b.maxY >= target.y {
            if b.maxX <= target.x { r.origin.x = max(r.minX,b.maxX); r.size.width = size.width-r.minX-0.5 }
        }
        for b in obstacles where b.minY <= target.y && b.maxY >= target.y && b.minX >= target.x { r.size.width = min(r.width,b.minX-r.minX) }
        let left = max(r.minX,min(target.x-width/2,r.maxX-width))
        r.size.width = min(width,r.maxX-left)
        r.origin.x = left
        for b in obstacles where b.minX < r.maxX && b.maxX > r.minX {
            if b.maxY <= target.y {
                let end = r.maxY
                r.origin.y = max(r.minY,b.maxY)
                r.size.height = end-r.minY
            } else if b.minY >= target.y { r.size.height = min(r.height,b.minY-r.minY) }
            else { return .zero }
        }
        guard width > 0, height > 0 else { return .zero }
        let scale = max(0,min(1,r.width/width,r.height/height))
        let w = width*scale, h = height*scale
        return CGRect(x:max(r.minX,min(target.x-w/2,r.maxX-w)),y:max(r.minY,min(target.y-h/2,r.maxY-h)),width:w,height:h)
    }
    func fox(pin: CGRect?, divider: CGRect?, button: CGRect?) -> CGRect {
        if side {
            let x = pin?.maxX ?? size.width/2
            return pocket(CGPoint(x:(size.width+x)/2,y:pin?.midY ?? 9),width:max(0,size.width-x-1),height:max(0,size.width-x-1)*0.77)
        }
        let x = button?.minX ?? size.width
        let start = divider?.maxX ?? x-20
        let room = max(0,x-start-0.6)
        return pocket(p((start+x)/2,size.height*0.52),width:room,height:min(size.height-3,room*1.65))
    }
}

func breath(_ t: Double) -> Double { (1-cos(t * .pi/2.4))/2 }
func pulse(_ t: Double, _ i: Int) -> Double {
    let phase = t * (0.88 + Double(i%5)*0.13) + Double(i)*2.4
    return 0.09 + 0.91*pow((1+cos(phase))/2,4)
}

func p(_ x: CGFloat,_ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> Path {
    Path(ellipseIn:CGRect(x:x,y:y,width:w,height:h))
}
func shape(_ coords: [CGFloat]) -> Path {
    Path { a in
        a.move(to:p(coords[0],coords[1]))
        for i in stride(from:2,to:coords.count,by:2) { a.addLine(to:p(coords[i],coords[i+1])) }
        a.closeSubpath()
    }
}

struct Kit: View, Animatable {
    var alert: Double
    let rise: Double
    var animatableData: Double {
        get { alert }
        set { alert = newValue }
    }
    var body: some View {
        Canvas { g,s in
            let tall = s.height > s.width
            let designHeight: CGFloat = tall ? 92:42
            let scale = min(s.width/56,s.height/designHeight)
            g.translateBy(x:(s.width-56*scale)/2,y:(s.height-designHeight*scale)/2)
            g.scaleBy(x:scale,y:scale)
            var face = g
            if tall {
                face.translateBy(x:1,y:19)
                face.scaleBy(x:1.82,y:1.82)
                g.scaleBy(x:1,y:2.55)
            } else {
                face.translateBy(x:1,y:1)
                face.scaleBy(x:1.38,y:1.38)
                g.scaleBy(x:1,y:1.16)
            }
            let dark = ink(0x260f17)
            let milk = ink(0xffedc0)
            let fur = ink(0xff933b)
            let top = (tall ? 5:8)-4*rise
            g.fill(oval(2,28,52,8),with:.color(dark.opacity(0.6)))
            g.fill(oval(tall ? 3:10,top,tall ? 51:44,34-top),with:.linearGradient(Gradient(colors:[ink(0xffb853),ink(0xc0441b),ink(0x852513)]),startPoint:p(30,top),endPoint:p(30,31)))
            for i in 0..<3 {
                let x = CGFloat(i)*5+31
                g.fill(shape([x,top+4,x+3,top+5,x+1,top+9]),with:.color(ink(0xffda81).opacity(0.64)))
            }

            // Ears pivot at the temples.
            face.fill(shape([2,13,1,2,11,9]),with:.color(fur))
            face.fill(shape([4,11,3,5,9,10]),with:.color(dark))
            var ear = face
            ear.translateBy(x:17,y:10)
            ear.rotate(by:.degrees(44*(1-alert)))
            ear.fill(shape([-5,0,3,-10,4,3]),with:.color(fur))
            ear.fill(shape([-2,0,2,-6,2,2]),with:.color(dark))
            face.fill(oval(0,7,23,16),with:.color(fur))
            let cheeks = Path { a in
                a.move(to:p(0,14))
                a.addQuadCurve(to:p(11,20),control:p(7,13))
                a.addQuadCurve(to:p(23,14),control:p(16,13))
                a.addQuadCurve(to:p(11,24),control:p(22,22))
                a.addQuadCurve(to:p(0,14),control:p(1,22))
            }
            face.fill(cheeks,with:.color(milk))
            for x: CGFloat in [4,14] {
                let lid = Path { a in
                    a.move(to:p(x,14))
                    a.addQuadCurve(to:p(x+4,14),control:p(x+2,16.7))
                }
                face.stroke(lid,with:.color(dark),style:StrokeStyle(lineWidth:1.65,lineCap:.round))
            }
            let h = 6*alert
            face.fill(oval(13.6,15-h,4.8,h),with:.color(dark))
            face.fill(oval(14.5,15-0.85*h,1.7,1.7*alert),with:.color(.white))
            face.fill(oval(9,18,4,3),with:.color(dark))
            let tail = Path { a in
                a.move(to:p(50,14))
                a.addCurve(to:p(5,26),control1:p(68,38),control2:p(18,42))
                a.addCurve(to:p(50,14),control1:p(20,31),control2:p(41,15))
            }
            g.stroke(tail,with:.color(ink(0x8a3218)),lineWidth:1.2)
            g.fill(tail,with:.linearGradient(Gradient(colors:[ink(0xffc361),ink(0xe65119)]),startPoint:p(28,20),endPoint:p(30,35)))
            g.clip(to:tail)
            g.fill(shape([0,19,28,20,21,28,27,27,22,32,26,32,23,36,0,36]),with:.color(milk))
        }
    }
}

func fern(_ context: GraphicsContext,_ base: CGPoint,_ length: CGFloat,_ angle: Double,_ color: Color) {
    var g = context
    g.translateBy(x:base.x,y:base.y)
    g.rotate(by:.degrees(angle))
    g.scaleBy(x:length/30,y:length/30)
    var stem = Path()
    stem.move(to:.zero)
    stem.addQuadCurve(to:p(6,-29),control:p(-2,-18))
    g.stroke(stem,with:.color(color),lineWidth:1)
    for i in 0..<6 {
        let t = CGFloat(i)/6
        let x = 6*t*t, y = -4-4*CGFloat(i)
        for sign: CGFloat in [-1,1] {
            let tip = x+sign*(8-5*t)+2*t
            var leaf = Path()
            leaf.move(to:p(x,y))
            leaf.addQuadCurve(to:p(tip,y-6),control:p(tip,y-1))
            leaf.addQuadCurve(to:p(x,y),control:p(x,y-5))
            g.fill(leaf,with:.color(color))
        }
    }
}

func nut(_ context: GraphicsContext,_ r: CGRect) {
    guard r.width >= 6 else { return }
    var g = context
    g.translateBy(x:r.midX,y:r.midY)
    g.scaleBy(x:r.width/12,y:r.height/14)
    g.rotate(by:.degrees(22))
    g.fill(oval(-4.6,-3,9.2,10),with:.color(ink(0xe29444)))
    g.fill(oval(-3,0,1.6,4),with:.color(ink(0xffd481)))
    g.fill(oval(-5.5,-5,11,6),with:.color(ink(0x955032)))
    g.fill(oval(-4,-5,8,2),with:.color(ink(0xd3945a)))
    g.fill(oval(-1,-7,2,4),with:.color(ink(0xe3ae65)))
}

func rootBed(_ g: inout GraphicsContext,_ w: CGFloat,_ h: CGFloat,_ scale: CGFloat) {
    var bed = g
    bed.translateBy(x:0,y:h)
    bed.scaleBy(x:scale,y:scale)
    for j in 0...Int(w/(116*scale)) {
        var b = bed
        b.translateBy(x:CGFloat(j)*116,y:0)
        var root = Path()
        root.move(to:p(0,-4))
        root.addCurve(to:p(53,-5),control1:p(23,-1),control2:p(25,-18))
        root.addCurve(to:p(116,-4),control1:p(72,3),control2:p(86,-8))
        b.stroke(root,with:.color(ink(0x552918)),lineWidth:9)
        b.stroke(root,with:.color(ink(0xae6030)),lineWidth:5)
        b.stroke(root,with:.color(ink(0x74371f)),lineWidth:2)
        b.translateBy(x:0,y:-3)
        b.stroke(root,with:.color(ink(0x758638)),lineWidth:2)
        for k in 0..<8 {
            let x = CGFloat(k)*4
            b.fill(oval(14+x,-8-4*sin(x/10),7,4+cos(x)),with:.color(ink(k%2 == 0 ? 0x97aa49:0x82933b)))
        }
    }
}

struct Den: View {
    let c: SkinContext
    var side: Bool { c.edge != .bottom }
    var awake: Bool { c.hoveredIndex != nil || c.hoveredControl != nil || c.pressedIndex != nil || c.pressedControl != nil }
    var body: some View {
        let land = Clearing(size:c.size,side:side,obstacles:c.occupied + [c.separator].compactMap{$0})
        let fox = land.fox(pin:c.pinButton,divider:c.separator,button:c.addButton)
        let w = c.size.width, h = c.size.height
        let flies = c.tiles.enumerated().compactMap { i,r -> CGPoint? in
            guard i < 12 else { return nil }
            let point = side ? p(r.width*(i%2 == 0 ? 0.33:0.72),r.maxY+2) : p(r.maxX+3,h*(i%2 == 0 ? 0.36:0.66))
            let box = land.pocket(point,width:4,height:4)
            return box.width >= 3.8 && !box.intersects(fox) ? p(box.midX,box.midY) : nil
        }
        ZStack(alignment:.topLeading) {
            Canvas { g,s in
                g.fill(Path(land.bounds),with:.linearGradient(Gradient(colors:[ink(0x635242),ink(0x41271f),ink(0x241312)]),startPoint:.zero,endPoint:p(0,side ? 100:h)))
                let length = side ? h:w
                for j in 0...Int(length/70) {
                    let u = CGFloat(j)*70+21+13*sin(CGFloat(j)*4)
                    let center = side ? p(j%2 == 0 ? 12:w-12,u) : p(u,0)
                    g.fill(Path(land.bounds),with:.radialGradient(Gradient(colors:[ink(0xffeca9).opacity(side ? 0.27:0.18),.clear]),center:center,startRadius:0,endRadius:44))
                }
                rootBed(&g,w,h,1)
                if side {
                    let sprig = land.pocket(p(11,9),width:19,height:16)
                    if sprig.height >= 12 { fern(g,p(sprig.midX+3,sprig.maxY),sprig.height*0.89,-38,ink(0xb1c66a)) }
                    for x in [CGFloat(8),w-8] {
                        nut(g,land.pocket(p(x,h-11),width:11,height:14))
                    }
                } else {
                    let sprig = land.pocket(p(w-8,h-15),width:15,height:26)
                    if sprig.width >= 10 { fern(g,p(sprig.midX,sprig.maxY),sprig.width*1.4,-9,ink(0xb4c765)) }
                    nut(g,land.pocket(p(w-8,10),width:11,height:14))
                }
                for (i,r) in c.tiles.enumerated() {
                    plate(&g,r,c.hoveredIndex == i,c.pressedIndex == i,false)
                }
                if let r = c.pinButton { plate(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin,true) }
                if let r = c.addButton { plate(&g,r,c.hoveredControl == .add,c.pressedControl == .add,true) }
                if let r = c.settingsButton { plate(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings,true) }
            }
            DMAnimation(c,fps:8) { t in
                ZStack(alignment:.topLeading) {
                    Canvas { g,_ in
                        for (i,q) in flies.enumerated() {
                            g.opacity = 0.62 + 0.38*pulse(t,i)
                            g.fill(oval(q.x-8,q.y-8,16,16),with:.radialGradient(Gradient(colors:[ink(0xffcd37).opacity(0.92*pulse(t,i)),.clear]),center:q,startRadius:0,endRadius:8))
                            g.fill(oval(q.x-1.9,q.y-1.9,3.8,3.8),with:.color(ink(0xfffa94)))
                        }
                    }
                    Kit(alert:awake ? 1:0,rise:breath(t))
                        .frame(width:fox.width,height:fox.height)
                        .animation(.easeInOut(duration:awake ? 0.32:0.65),value:awake)
                        .offset(x:fox.minX,y:fox.minY)
                }
            }
        }
    }

    func plate(_ g: inout GraphicsContext,_ r: CGRect,_ hover: Bool,_ down: Bool,_ small: Bool) {
        let active = hover || down
        let path = Path(roundedRect:r.insetBy(dx:0.45,dy:0.45),cornerRadius:small ? 4:9)
        g.fill(path,with:.color(active ? ink(down ? 0x81411e:0x683219).opacity(0.85):ink(0x1b0e0d).opacity(0.49)))
        g.stroke(path,with:.color(active ? ink(0xffc366):ink(0xefba71).opacity(0.26)),lineWidth:active ? 2:0.8)
        if active && !small {
            for sign: CGFloat in [1,-1] {
                var vine = g
                vine.translateBy(x:r.midX,y:r.midY)
                vine.scaleBy(x:sign,y:sign)
                let x = -r.width/2+10, y = -r.height/2
                for k in 0..<3 {
                    let u = x+CGFloat(k)*6
                    var leaf = Path()
                    leaf.move(to:p(u,y))
                    leaf.addQuadCurve(to:p(u+7,y-2.6),control:p(u+2,y-3.1))
                    leaf.addQuadCurve(to:p(u,y),control:p(u+5,y+1.8))
                    vine.fill(leaf,with:.color(ink(0xffed98)))
                }
            }
        }
    }
}
