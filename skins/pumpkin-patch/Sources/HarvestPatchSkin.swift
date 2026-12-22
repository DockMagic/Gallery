import SwiftUI
import DockMagicKit

func ink(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double(hex >> 8 & 255)/255, blue: Double(hex & 255)/255)
}

struct HarvestPatchSkin: DockSkin {
    let id = "harvest-patch"
    let name = "Harvest Patch"
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 5) }
    var colors: SkinColors {
        SkinColors(palette: .plum, hover: ink(0xffba55).opacity(0.015), pressed: ink(0x260f24).opacity(0.18),
                   selected: ink(0xffaf54).opacity(0.08), text: ink(0xfff5d9),
                   secondaryText: ink(0xffebc8), separator: ink(0xffcf91))
    }
    func background(_ c: SkinContext) -> some View { Field(c: c) }
}

typealias P = CGPoint
func point(_ x: CGFloat,_ y: CGFloat) -> P { P(x:x,y:y) }
func oval(_ x: CGFloat,_ y: CGFloat,_ w: CGFloat,_ h: CGFloat) -> Path {
    Path(ellipseIn: CGRect(x:x-w/2,y:y-h/2,width:w,height:h))
}
func line(_ g: inout GraphicsContext,_ path: Path,_ color: Int,_ width: CGFloat) {
    g.stroke(path, with:.color(ink(color)),style:StrokeStyle(lineWidth:width,lineCap:.round,lineJoin:.round))
}
func glow(_ g: inout GraphicsContext,_ p: P,_ r: CGFloat) {
    g.fill(oval(p.x,p.y,2*r,2*r),with:.radialGradient(Gradient(colors:[ink(0xffdb72),ink(0xff9239).opacity(0.38),.clear]),center:p,startRadius:0,endRadius:r))
}

struct Crop: View, Animatable {
    var amount: CGFloat
    let kind: Int
    let side: Bool
    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }
    static func roll(_ t: CGFloat) -> CGFloat { 0.48*sin(t * .pi) + 0.12*t }
    static func turns(_ t: CGFloat) -> CGFloat { 1.05 + 0.84*abs(t) }
    var body: some View {
        Canvas { ctx, size in
            let s = size.width/40
            ctx.scaleBy(x:s,y:s)
            ctx.translateBy(x:side ? 11 : 20,y:side ? 20 : 32)
            let a = Self.roll(amount)
            if abs(amount) > 0 {
                var light = ctx
                light.opacity = abs(amount)*0.65
                glow(&light,.zero,10)
            }
            var curl = Path()
            curl.move(to:point(0,-4))
            let center = side ? point(17,0) : point(0,-18)
            if side {
                curl.addCurve(to:point(12,0),control1:point(6,-9),control2:point(12,-6))
            } else {
                curl.addCurve(to:point(-5,-18),control1:point(-1,-10),control2:point(-5,-11))
            }
            for i in 0...64 {
                let u = CGFloat(i)/64
                let theta = u * 2 * .pi * Self.turns(amount)
                let r = 5-4.4*u
                curl.addLine(to:point(center.x-r*cos(theta),center.y+(side ? -1 : 1)*r*sin(theta)))
            }
            line(&ctx,curl,0x283525,2.6)
            line(&ctx,curl,abs(amount) > 0.4 ? 0xedff88 : 0xa7cf55,1.35)
            ctx.translateBy(x:4*a,y:0)
            ctx.rotate(by:.radians(a))
            ctx.scaleBy(x:side ? 0.52 : 0.417,y:0.46)
            Self.fruit(&ctx,kind)
        }
    }

    static func fruit(_ ctx: inout GraphicsContext,_ kind:Int) {
        var stem = Path()
        stem.move(to:point(0,-7))
        stem.addQuadCurve(to:point(4,-16),control:point(-2,-14))
        line(&ctx,stem,0x49311d,5)
        line(&ctx,stem,0xd1b45c,2.5)
        let colors = [[0xffdb85,0xff902f,0xc24416],[0xfffdec,0xffefc6,0xc89b67],[0xffe47b,0x719738,0x284526]][kind]
        if kind == 2 { ctx.scaleBy(x:0.98,y:1.06) }
        for i in [-2,2,-1,1,0] {
            let x = CGFloat(i)*4.8
            let h = 22-CGFloat(abs(i))*1.6
            let lobe = oval(x,0,11,h)
            line(&ctx,lobe,kind == 2 ? 0xffdb74 : colors[2],kind == 2 ? 3.4 : 1.65)
            ctx.fill(lobe,with:.linearGradient(Gradient(colors:colors.map(ink)),startPoint:point(x-3,-10),endPoint:point(x+3,10)))
        }
    }
}

struct Field: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduce
    var side: Bool { c.edge != .bottom }
    var active: Int? { c.pressedIndex ?? c.hoveredIndex }
    func start(_ r: CGRect) -> CGFloat { side ? r.minY : r.minX }
    func end(_ r: CGRect) -> CGFloat { side ? r.maxY : r.maxX }
    var breadth: CGFloat { side ? c.size.width : c.size.height }
    var length: CGFloat { side ? c.size.height : c.size.width }
    var limit: CGFloat { [c.separator,c.addButton,c.settingsButton].compactMap{$0}.map(start).min() ?? length }
    var first: CGFloat { c.pinButton.map(end) ?? 0 }
    func position(_ u: CGFloat,_ v: CGFloat) -> P { side ? point(v,u) : point(u,v) }
    // Neighbours sharing a pumpkin roll it in opposite directions.
    static func phase(_ i:Int,_ count:Int,_ hovered:Int?) -> CGFloat {
        guard let hovered else { return 0 }
        let target = min(hovered,max(0,count-2))
        if target == i { return hovered == i ? 1 : -1 }
        return target == i+1 && i%6 == 1 ? -1 : 0
    }

    static func scale(_ b: CGFloat, _ span: CGFloat, _ clearance: CGFloat) -> CGFloat {
        min(1.32,b/32,span/23,clearance/10)
    }
    var body: some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                landscape(&g,size)
                plates(&g)
                accents(&g,size)
            }
            ForEach(c.tiles.indices,id:\.self) { i in
                let r = c.tiles[i]
                let last = i+1 == c.tiles.count
                let u = last ? min(limit-9,end(r)-8) : (end(r)+start(c.tiles[i+1]))/2
                let k = min(side ? min(1.1,breadth/39) : 1.32, Self.scale(breadth,end(r)-start(r),min(limit-u,u-first)))
                if k >= 0.58 && (!last || c.tiles.count == 1) {
                    let motion = Self.phase(i,c.tiles.count,active)
                    let kind = [0,1,2,0,1,0][i%6]
                    Crop(amount:motion,kind:kind,side:side)
                        .frame(width:40*k,height:40*k)
                        .animation(reduce ? nil : .easeInOut(duration:0.66),value:motion)
                        .position(position(u,side ? 20*k : breadth-20*k))
                }
            }
        }.frame(width:c.size.width,height:c.size.height)
    }

    func landscape(_ g: inout GraphicsContext,_ size: CGSize) {
        let b = breadth
        g.fill(Path(CGRect(origin:.zero,size:size)),with:.linearGradient(Gradient(colors:[ink(0x392941),ink(0x795061),ink(0xe89255)]),startPoint:.zero,endPoint:position(0,b)))
        var hay = Path()
        var vine = Path()
        for i in 0...Int(ceil(length/2)) {
            let u = CGFloat(i)*2
            let p = position(u,b-5+1.6*sin(u/15))
            let v = position(u,b-5+3*sin(u/10)+1.5*cos(u/6))
            if i == 0 { hay.move(to:p); vine.move(to:v) }
            else { hay.addLine(to:p); vine.addLine(to:v) }
        }
        hay.addLine(to:position(length,b)); hay.addLine(to:position(0,b))
        g.fill(hay,with:.color(ink(0xe8b358)))
        for u in stride(from:CGFloat(0),to:length-7,by:9) {
            line(&g,Path { $0.move(to:position(u,b-1)); $0.addLine(to:position(u+6,b-5-2*cos(u))) },0xffdf88,1.4)
        }
        line(&g,vine,0x364328,3.8)
        line(&g,vine,0x92b945,2)
        // A second winding runner links the stems above the straw.
        var runner = Path()
        let inset = min(16,b*0.33)
        for i in 0...Int(length/3) {
            let u = CGFloat(i)*3
            let taper = max(0,min(1,(limit-u)/20,(u-first)/20))
            let v = b-3-taper*(inset-3-inset*0.54*sin(u/22))
            let p = position(u,v)
            if i == 0 { runner.move(to:p) } else { runner.addLine(to:p) }
        }
        line(&g,runner,0x344228,3.6)
        line(&g,runner,0xacca51,1.9)
        if side {
            g.fill(Path(CGRect(x:0,y:length-5,width:b,height:5)),with:.color(ink(0xe9b759)))
        }
    }

    func accents(_ g: inout GraphicsContext,_ size:CGSize) {
        let b = breadth
        let obstacles = [c.pinButton,c.separator,c.addButton,c.settingsButton].compactMap{$0}
        func clear(_ rect: CGRect) -> Bool { !obstacles.contains { $0.intersects(rect) } }
        if !side && b >= 68 {
            for i in c.tiles.indices where i%4 == 0 && i+1 < c.tiles.count {
                let x = (end(c.tiles[i])+start(c.tiles[i+1]))/2
                if clear(CGRect(x:x-7,y:0,width:14,height:23)) {
                    lantern(&g,point(x,13),0.95)
                }
            }
        }
        if !side, let add = c.addButton, let divider = c.separator {
            let x = (divider.maxX+add.minX)/2
            let stack = b >= 49 && add.minX-divider.maxX >= 19
            let p = point(x,b-(stack ? 33 : 15))
            if b >= 27 && clear(CGRect(x:p.x-7,y:p.y-13,width:14,height:25)) { lantern(&g,p,stack ? 1.3 : 1) }
            if stack { smallFruit(g,point(x,b-9),0) }
        }
        if side && b >= 48 {
            if let pin = c.pinButton, b-pin.maxX >= 20, pin.maxY >= 16 {
                smallFruit(g,point(b-11,11),0)
            }
            for i in c.tiles.indices where i%3 == 0 && i+1 < c.tiles.count {
                let p = point(b-9,(end(c.tiles[i])+start(c.tiles[i+1]))/2)
                if clear(CGRect(x:p.x-6,y:p.y-9,width:12,height:18)) { lantern(&g,p,0.88) }
            }
        }
        for tail in [false,true] {
            let h = side ? min(26,b*0.46) : min(52,b-3)
            let w:CGFloat = side ? 12 : 10
            let x = side ? 0.6 : (tail ? length-w-1 : 1)
            let y = side && !tail ? 1 : size.height-h-1
            guard clear(CGRect(x:x,y:y,width:w,height:h)) else { continue }
            var post = Path()
            post.addLines([point(x,y+h),point(x,y+4),point(x+w*0.5,y),point(x+w,y+4),point(x+w,y+h)])
            post.closeSubpath()
            g.fill(post,with:.linearGradient(Gradient(colors:[ink(0xffdc95),ink(0xd78b48),ink(0x864124)]),startPoint:point(x,y),endPoint:point(x+w,y)))
            line(&g,post,0x562e23,1)
            line(&g,Path { $0.move(to:point(x+3,y+h-2)); $0.addQuadCurve(to:point(x+3,y+11),control:point(x+5,y+h*0.68)) },0x9b502c,1)
            g.fill(oval(x+w/2,y+7,3,3),with:.color(ink(0x452622)))
        }
    }

    func smallFruit(_ context: GraphicsContext,_ p:P,_ kind:Int) {
        var g = context
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:0.56,y:0.56)
        Crop.fruit(&g,kind)
    }

    func lantern(_ context: inout GraphicsContext,_ p:P,_ k:CGFloat) {
        var g = context
        g.translateBy(x:p.x,y:p.y)
        g.scaleBy(x:k,y:k)
        glow(&g,.zero,17)
        var glass = Path()
        glass.addLines([point(-6,-6),point(6,-6),point(4,7),point(-4,7)])
        glass.closeSubpath()
        g.fill(glass,with:.linearGradient(Gradient(colors:[ink(0xff9c19),ink(0xfff59a),ink(0xffad24)]),startPoint:point(0,-6),endPoint:point(0,7)))
        line(&g,glass,0x87351a,1.2)
        g.fill(oval(0,1,5,9),with:.color(ink(0xfffee0)))
        var cap = Path()
        cap.addLines([point(-7,-6),point(0,-12),point(7,-6)])
        g.fill(cap,with:.color(ink(0x813522)))
        line(&g,Path { $0.move(to:point(-6,-6)); $0.addLine(to:point(0,-11)) },0xffce76,1.5)
        line(&g,Path { $0.move(to:point(-5,8)); $0.addLine(to:point(5,8)) },0x632c20,2.5)
    }

    func plates(_ g: inout GraphicsContext) {
        for (i,r) in c.tiles.enumerated() {
            let hot = active == i
            let shape = Path(roundedRect:r,cornerRadius:min(9,breadth*0.16))
            g.fill(shape,with:.color(ink(hot ? 0x350f21 : 0x201326).opacity(hot ? 0.675 : 0.665)))
            line(&g,shape,hot ? 0xffcc60 : 0x956672,hot ? 2.4 : 0.8)
        }
        for r in [c.addButton,c.settingsButton,c.pinButton].compactMap({$0}) {
            g.fill(Path(roundedRect:r,cornerRadius:4),with:.color(ink(0x28152b).opacity(0.73)))
        }
    }
}
