import SwiftUI
import DockMagicKit

private func icing(_ hex: Int) -> Color {
    Color(red: Double(hex >> 16)/255, green: Double((hex >> 8)&255)/255, blue: Double(hex&255)/255)
}
private func wash(_ colors: [Int], _ a: CGPoint, _ b: CGPoint) -> GraphicsContext.Shading {
    .linearGradient(Gradient(colors: colors.map(icing)), startPoint: a, endPoint: b)
}
private func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x:x,y:y) }
private func noise(_ i: Int) -> CGFloat {
    let v = sin(CGFloat(i)*78.233+1.71)*43758.54
    return v-floor(v)
}

struct GanacheDripSkin: DockSkin {
    let id = "ganache-drip"
    let name = "Ganache Drip"
    var shell: SkinShell { SkinShell(material:false, cornerRadius: 13) }
    var colors: SkinColors {
        SkinColors(hover:.clear, pressed:.clear, selected:.clear, text:icing(0x490924),
                   secondaryText:icing(0x77213e), separator:icing(0x942445))
    }
    func background(_ c: SkinContext) -> some View {
        ZStack(alignment:.topLeading) {
            Canvas { g,size in
                let side = c.edge != .bottom
                buttercream(&g,size,side)
                if let r = c.pinButton { seat(&g,r,c.hoveredControl == .pin,c.pressedControl == .pin) }
                if let r = c.settingsButton { seat(&g,r,c.hoveredControl == .settings,c.pressedControl == .settings) }
                if let r = c.addButton { seat(&g,r,c.hoveredControl == .add,c.pressedControl == .add) }
            }
            ForEach(c.tiles.indices,id: \.self) { i in
                let r = c.tiles[i]
                let side = c.edge != .bottom
                let down = c.pressedIndex == i
                let over = c.hoveredIndex == i || down
                Pour(side:side, seed:i*53, amount:over ? 1 : 0,
                     pressure:down ? 1 : 0)
                    .frame(width:r.width+20,height:r.height+20)
                    .position(x:r.midX,y:r.midY)
                    .modifier(Flow(enabled:c.dockVisible && !c.isPreview, over:over, down:down))
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}

private struct Flow: ViewModifier {
    @Environment(\.accessibilityReduceMotion) var reduce
    let enabled, over, down: Bool
    func body(content: Content) -> some View {
        content.animation(enabled && !reduce ? .easeInOut(duration:over ? 0.82 : 0.69) : nil,value:over)
            .animation(enabled && !reduce ? .easeOut(duration:0.16) : nil,value:down)
            .id(enabled && !reduce)
    }
}

private func seat(_ g: inout GraphicsContext,_ r: CGRect,_ hot: Bool,_ down: Bool) {
    let pad = Path(ellipseIn:r.insetBy(dx:-0.8,dy:-0.8))
    let a = p(0,r.minY), b = p(0,r.maxY)
    g.stroke(pad,with:wash([0xab3257,0xffedd4],a,b),lineWidth:3)
    g.fill(pad,with:wash(down ? [0xe98094,0xffc6af] : hot ? [0xffbaae,0xffebca] : [0xffe6cb,0xffafa8],a,b))
}

// A knife leaves a broad curved hollow and a raised lip on the return stroke.
private func buttercream(_ ctx: inout GraphicsContext,_ size: CGSize,_ side: Bool) {
    var g = ctx
    let w = side ? size.height : size.width
    let h = side ? size.width : size.height
    if side { g.translateBy(x:h,y:0); g.rotate(by:.degrees(90)) }
    let bar = Path(roundedRect:CGRect(x:0,y:0,width:w,height:h),cornerRadius:13)
    g.clip(to:bar)
    g.fill(bar,with:wash([0xffbdb1,0xf77e93,0xffaba5,0xd55479],p(0,0),p(0,h)))
    // Long scoops overlap along the bar. Each has a shaded belly and a soft ridge.
    for i in 0..<Int(w/52+3) {
        var k = g
        k.translateBy(x:CGFloat(i)*52-28,y:h*(0.24+0.44*noise(i)))
        k.rotate(by:.degrees(-22+noise(i+7)*33))
        let l = 60+noise(i+10)*20
        var scoop = Path()
        scoop.move(to:p(-l,-17))
        scoop.addCurve(to:p(l,-6),control1:p(-24,7),control2:p(22,-34))
        scoop.addCurve(to:p(-l,-17),control1:p(17,37),control2:p(-29,29))
        k.opacity = 0.77
        k.fill(scoop,with:wash([0xffa4a1,0xeb798c,0xffa6a5,0xffc7b5],p(0,-12),p(0,19)))
        var lip = Path()
        lip.move(to:p(-l,-17))
        lip.addCurve(to:p(l,-6),control1:p(-29,29),control2:p(17,37))
        lip.addCurve(to:p(-l,-17),control1:p(15,26),control2:p(-26,25))
        k.fill(lip,with:wash([0xffaeaa,0xffd5bd,0xffa3a1],p(-l,0),p(l,0)))
    }
    // Continuous twisted piping follows the bends as well as the straight runs.
    let radius: CGFloat = 8.3
    let dx = max(0,w-26), dy = max(0,h-26)
    let quarter = CGFloat.pi*radius/2
    let length = 2*(dx+dy)+4*quarter
    let count = max(1,Int(length/15.5))
    let corners = [p(w-13,13),p(w-13,h-13),p(13,h-13),p(13,13)]
    for i in 0..<count {
        var d = (CGFloat(i)+noise(i)*0.12)*length/CGFloat(count)
        var k = g
        for j in 0..<4 {
            let straight = j%2 == 0 ? dx : dy
            if d > straight+quarter { d -= straight+quarter; continue }
            let angle = CGFloat(j)*CGFloat.pi/2 + max(0,d-straight)/radius
            let offset = min(0,d-straight)
            let x = corners[j].x+sin(angle)*radius+cos(angle)*offset
            let y = corners[j].y-cos(angle)*radius+sin(angle)*offset
            k.translateBy(x:x,y:y)
            k.rotate(by:.radians(angle))
            break
        }
        k.scaleBy(x:1.24,y:0.89+noise(i+27)*0.13)
        // Pipe a rounded head, then taper the tail under the next shell.
        var shell = Path()
        shell.move(to:p(-8,0))
        shell.addCurve(to:p(11,0),control1:p(-8,-9),control2:p(5,-4))
        shell.addCurve(to:p(-8,0),control1:p(4,5),control2:p(-7,8))
        k.fill(shell.offsetBy(dx:-0.6,dy:1.7),with:.color(icing(0xbc566d).opacity(0.32)))
        k.fill(shell,with:wash([0xf29d9d,0xffd5bf,0xffc7b6,0xe78b93],p(-2,-5),p(-3,5)))
        var crest = Path()
        crest.move(to:p(-7,1))
        crest.addCurve(to:p(8,0),control1:p(-5,-5),control2:p(0,-3))
        crest.addCurve(to:p(-7,1),control1:p(1,-1),control2:p(-4,5))
        k.fill(crest,with:wash([0xffead3,0xffc6b4,0xf19899],p(-4,-2),p(-3,3)))
    }
}

struct Pour: View, Animatable {
    let side: Bool
    let seed: Int
    var amount, pressure: CGFloat
    var animatableData: AnimatablePair<CGFloat,CGFloat> {
        get { .init(amount,pressure) }
        set { amount = newValue.first; pressure = newValue.second }
    }
    var body: some View {
        Canvas { g,size in
            g.translateBy(x:10,y:10)
            let w = size.width-20, h = size.height-20
            let scale = min(1,w/52,h/52)
            if scale > 0 {
                g.scaleBy(x:scale,y:scale)
                paint(&g,w/scale,h/scale)
            }
        }
    }
    struct Drop {
        let x, tip, half, lip: CGFloat
    }

    func drops(_ w: CGFloat,_ h: CGFloat) -> [Drop] {
        let small = h<59 || (!side && w<90)
        let narrow = side || w<145
        let count = small ? 2 : (narrow ? 3 : max(5,Int(w/38)))
        let margin: CGFloat = small ? 10.5 : (narrow ? 12 : 16)
        let step = (w-2*margin)/CGFloat(count-1)
        var result: [Drop] = []
        for i in 0..<count {
            let j = i+seed
            let outer = i==0 || i==count-1
            let jitter = outer || (!narrow && i==count/2 && w<180) ? 0 : (noise(j+4)-0.5)*step*0.38
            let x = margin+CGFloat(i)*step+jitter
            let deep = narrow ? (seed%2==0 ? i==0 : i==count-1) : i==count/2 || (i%3==1 && abs(i-count/2)>1)
            let strength = deep ? 1 : noise(j+8)*0.5
            let half = min(step*0.29,(small ? 5.5 : 6.5)+strength*2.45)
            let lip: CGFloat = small ? (side ? 1.1 : 2.2) : (side ? 2.4 : 3.6)+noise(j+3)*1.3+amount*0.4
            // Reserve the centre for real tile content, including at full pressure.
            let cap = min(14+4*amount,h*(0.25+0.03*amount))
            let limit: CGFloat
            if side {
                limit = min(cap,h*0.15)
            } else if small {
                limit = min(cap,12)
            } else if x<74 || x>w-74 {
                limit = min(cap,x<74 ? 11 : 8)
            } else {
                limit = cap
            }
            let reach = lip+1.2+strength*(small ? 4.2 : (side ? 4.7 : 8.2))
            let y = min(limit,reach+amount*(0.7+strength*4.3)+pressure*0.55)
            result.append(Drop(x:x,tip:y,half:half,lip:lip))
        }
        return result
    }

    func flood(_ g: inout GraphicsContext,_ w: CGFloat,_ bottom: CGFloat,_ top: CGFloat,_ compact: Bool) {
        guard amount>0 else { return }
        let wall: CGFloat = side ? 1.8 : -2.3
        let width: CGFloat = (compact ? 3.6 : (side ? 5 : 5.6))*min(1,amount*3)+pressure*1.4
        let depth: CGFloat = compact ? 0.6 : (side ? 1.9 : 3.1)
        let progress = min(1,amount*1.07)
        for sign in [-1,1] {
            var k = g
            if sign<0 { k.translateBy(x:w,y:0); k.scaleBy(x:-1,y:1) }
            let x = w-wall
            let bend = sign == 1 ? 0.85 : -0.65
            var rim = Path()
            rim.move(to:p(w-10,top+3))
            rim.addQuadCurve(to:p(x,top+12),control:p(x,top+2))
            rim.addCurve(to:p(x,bottom-10),control1:p(x+bend*2,bottom*0.36),control2:p(x-bend*2,bottom*0.63))
            rim.addQuadCurve(to:p(w-10,bottom),control:p(x,bottom))
            let span = w/2-10
            let count = max(1,Int(span/38))
            let length = span/CGFloat(count)
            for i in 0..<count {
                let start = w-10-CGFloat(i)*length
                let cx = start-length*(0.42+0.19*noise(i+sign+seed))
                let d = depth*(0.78+0.22*noise(i+sign))
                let neck = min(7,length*0.28)
                rim.addLine(to:p(cx+neck,bottom))
                rim.addCurve(to:p(cx,bottom+d),control1:p(cx+neck*0.43,bottom),control2:p(cx+3,bottom+d))
                rim.addCurve(to:p(cx-neck,bottom),control1:p(cx-3,bottom+d),control2:p(cx-neck*0.43,bottom))
                rim.addQuadCurve(to:p(start-length,bottom),control:p(start-length+2,bottom-1.3))
            }
            let flow = rim.trimmedPath(from:0,to:progress)
            let dark = pressure>0.5 ? 0x690325 : 0x87032d
            k.stroke(flow,with:.color(icing(dark)),style:StrokeStyle(lineWidth:width,lineCap:.round))
            k.stroke(flow.offsetBy(dx:-0.3,dy:-0.45),with:wash([0xf33152,0xba0036,0xf52e50],p(0,top),p(0,bottom)),style:StrokeStyle(lineWidth:width*0.72,lineCap:.round))
            k.stroke(flow.offsetBy(dx:-0.65,dy:-0.95),with:.color(icing(0xffb196).opacity(0.78)),style:StrokeStyle(lineWidth:width*0.23,lineCap:.round))
        }
    }

    func paint(_ g: inout GraphicsContext,_ w: CGFloat,_ h: CGFloat) {
        guard w>0,h>0 else { return }
        let compact = h<59 || (!side && w<90)
        let inset: CGFloat = side ? 2 : 0
        let top: CGFloat = side ? -1.6 : -3.8
        let bottom = h-(compact ? (side ? 0 : 1) : (side ? 2 : 4))
        let rect = CGRect(x:inset,y:top,width:w-2*inset,height:bottom-top)
        let face = Path(roundedRect:rect,cornerRadius:10)
        g.stroke(face,with:wash([0xffc2b1,0xb34259],p(0,0),p(0,h)),lineWidth:3)
        g.fill(face,with:wash([0xffb8a6,0xffebd3,0xfff1dd,0xffe1c5,0xf39a91],p(0,-h*0.23),p(0,h*1.17)))
        g.stroke(face,with:wash([0xffdec1,0xfff4da,0xf9ad99],p(0,0),p(0,h)),lineWidth:1.8)
        flood(&g,w,bottom,top,compact)

        let tongues = drops(w,h)
        var glaze = Path()
        glaze.move(to:p(inset,top+8))
        glaze.addQuadCurve(to:p(inset+9,top),control:p(inset,top))
        for i in tongues.indices {
            let d = tongues[i]
            let next = i+1<tongues.count ? (d.x+tongues[i+1].x)/2 : w-inset-9
            let lift = noise(i+seed)*1.7
            glaze.addQuadCurve(to:p(next,top),control:p(d.x,top+lift))
        }
        glaze.addQuadCurve(to:p(w-inset,top+8),control:p(w-inset,top))
        var previous = w-inset
        for d in tongues.reversed() {
            let b = d.half, x = d.x, y = d.tip
            let shoulder = b*1.22
            let start = min(previous,x+shoulder)
            let end = max(inset,x-shoulder)
            glaze.addQuadCurve(to:p(start,d.lip),control:p((previous+start)/2,d.lip-2.4))
            // A narrow stem flares out again into a rounded drop.
            let bead = b*0.69
            let cy = y-min(bead,(y-d.lip)*0.47)
            glaze.addCurve(to:p(x+bead,cy),control1:p(x+b*0.15,d.lip),control2:p(x+bead,cy-(cy-d.lip)*0.36))
            glaze.addCurve(to:p(x,y),control1:p(x+bead,cy+(y-cy)*0.6),control2:p(x+bead*0.55,y))
            glaze.addCurve(to:p(x-bead,cy),control1:p(x-bead*0.55,y),control2:p(x-bead,cy+(y-cy)*0.6))
            glaze.addCurve(to:p(end,d.lip),control1:p(x-bead,cy-(cy-d.lip)*0.36),control2:p(x-b*0.15,d.lip))
            previous = end
        }
        glaze.closeSubpath()
        var shade = g
        shade.addFilter(.shadow(color:icing(0x9a2842).opacity(0.48),radius:compact ? 1 : 1.7,x:0.35,y:compact ? 0.9 : 1.7))
        shade.fill(glaze,with:.color(icing(0x93002e)))
        let ridge: CGFloat = compact ? 2 : 5
        g.fill(glaze,with:wash([0x98002d,0xff4861,0xd2053a,0x990028],p(0,top),p(0,ridge+2)))
        g.clip(to:glaze)
        for d in tongues {
            let x = d.x, y = d.tip, b = d.half
            let neck = d.lip-2
            let bulb = Path(roundedRect:CGRect(x:x-b,y:neck,width:2*b,height:y-neck),cornerRadius:b)
            g.fill(bulb,with:.radialGradient(Gradient(colors:[icing(0xff4961),icing(0xdf003c),icing(0x98002e).opacity(0)]),center:p(x-b*0.32,y-b*0.57),startRadius:0,endRadius:b*1.32))
            guard y-d.lip>3 else { continue }
            var shine = Path()
            shine.move(to:p(x-b*0.42,neck+1.5))
            shine.addQuadCurve(to:p(x-b*0.32,y-2.5),control:p(x-b*0.24,(neck+y)/2))
            g.stroke(shine,with:wash([0xff8b91,0xffeed2,0xff8691],p(0,neck),p(0,y)),style:StrokeStyle(lineWidth:2.25,lineCap:.round))
        }
        // Continuous, tapered reflections follow the pour independently of the drops.
        let spans: [(CGFloat,CGFloat)] = w>140 ? [(0.04,0.41),(0.47,0.59),(0.72,0.95)] : [(0.06,0.55),(0.66,0.93)]
        let span = w-2*(inset+3)
        for (i,pair) in spans.enumerated() {
            let a = inset+3+span*(pair.0+noise(seed+i)*0.04)
            let b = inset+3+span*(pair.1-noise(seed+i+2)*0.04)
            let mid = a+(b-a)*(0.32+0.3*noise(seed-i))
            let y = top+(compact ? 1.55 : 2.1)
            let lift: CGFloat = i==1 ? -1 : 1.3
            var gleam = Path()
            gleam.move(to:p(a,y))
            gleam.addQuadCurve(to:p(b,y+0.55),control:p(mid,y+lift-1.3))
            gleam.addQuadCurve(to:p(a,y),control:p(mid,y+lift+(compact ? 1.6 : 2.8)))
            g.fill(gleam,with:wash([0xff8586,0xfff3da,0xffbeb0],p(a,0),p(b,0)))
        }
    }
}
