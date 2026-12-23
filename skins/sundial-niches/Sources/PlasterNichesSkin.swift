import DockMagicKit
import SwiftUI

struct PlasterNichesSkin: DockSkin {
    let id = "plaster-niches"
    let name = "Plaster Niches"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: chalk(0x352b27), secondaryText: chalk(0x58483f), separator: chalk(0x948476))
    }
    var shell: SkinShell { SkinShell(material: false, cornerRadius: 4) }
    func background(_ c: SkinContext) -> some View { Wall(c: c) }
}

private func chalk(_ rgb: Int) -> Color {
    Color(red: Double(rgb >> 16)/255, green: Double((rgb >> 8)&255)/255, blue: Double(rgb&255)/255)
}

private struct Wall: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var side: Bool { c.edge != .bottom }
    var sun: Double? {
        if let i = c.hoveredIndex, c.tiles.indices.contains(i) {
            let r = c.tiles[i]
            return 2 * Double(side ? r.midY/c.size.height : r.midX/c.size.width) - 1
        }
        if let control = c.hoveredControl { return control == .pin ? -1 : 1 }
        return nil
    }
    var body: some View {
        ZStack(alignment: .topLeading) {
            Canvas { g,s in
                let d = side ? s.width : s.height
                let length = side ? s.height : s.width
                // Work along the slab, with the bevel on the screen edge.
                if side {
                    g.concatenate(CGAffineTransform(a:0,b:1,c:c.edge == .left ? -1 : 1,d:0,
                                                    tx:c.edge == .left ? d : 0,ty:0))
                }
                let box = CGRect(x:0,y:0,width:length,height:d)
                g.fill(Path(box),with:.linearGradient(Gradient(colors:[
                    chalk(0xd0c5b9),chalk(0xc4b8aa),chalk(0xc8bcae)]),
                    startPoint:.zero,endPoint:CGPoint(x:0,y:d)))
                var seed: UInt64 = 67
                func sample() -> Double {
                    seed = seed &* 6364136223846793005 &+ 1
                    return Double(seed >> 40)/16777216
                }
                for _ in 0..<Int(s.width*s.height/24) {
                    let r = CGRect(x:sample()*length-4,y:sample()*d-3,width:2+sample()*10,height:1+sample()*6)
                    g.fill(Path(ellipseIn:r),with:.color(sample()>0.4 ? .white.opacity(0.065) : chalk(0x805838).opacity(0.032)))
                }
                let lip = min(5,d*0.11)
                let y = d-lip
                g.fill(Path(CGRect(x:0,y:y,width:length,height:lip)),with:.linearGradient(
                    Gradient(colors:[chalk(0xb6a797),chalk(0x897b70),chalk(0x645950)]),
                    startPoint:CGPoint(x:0,y:y),endPoint:CGPoint(x:0,y:d)))
                for right in [false,true] {
                    let x = right ? length : 0
                    let inner = right ? x-lip : lip
                    var cap = Path()
                    cap.addLines([CGPoint(x:x,y:0),CGPoint(x:inner,y:lip),
                                  CGPoint(x:inner,y:y),CGPoint(x:x,y:d)])
                    cap.closeSubpath()
                    g.fill(cap,with:.linearGradient(Gradient(colors:right ?
                        [chalk(0x77695d),chalk(0xb6aa9c)] : [chalk(0xc6b9ab),.white]),
                        startPoint:CGPoint(x:x,y:0),endPoint:CGPoint(x:inner,y:0)))
                }
            }
            DMAnimation(c, fps: 6) { t in
                let drift = SunCut.drift(t)
                ZStack(alignment:.topLeading) {
                    ForEach(c.tiles.indices,id:\.self) { i in
                        cut(c.tiles[i],i,c.hoveredIndex == i,c.pressedIndex == i,drift)
                    }
                    if let r = c.addButton { cut(r,-1,c.hoveredControl == .add,c.pressedControl == .add,drift) }
                    if let r = c.settingsButton { cut(r,-2,c.hoveredControl == .settings,c.pressedControl == .settings,drift) }
                    if let r = c.pinButton { cut(r,-3,c.hoveredControl == .pin,c.pressedControl == .pin,drift) }
                }.frame(width:c.size.width,height:c.size.height,alignment:.topLeading)
            }
        }
    }

    func cut(_ r:CGRect,_ i:Int,_ hot:Bool,_ down:Bool,_ drift:Double) -> some View {
        let button = i < 0
        let compact = !side && r.width <= r.height*1.15
        let gauge = side && r.height < r.width*0.89
        let rect: CGRect
        if button {
            rect = r.insetBy(dx:0.6,dy:0.6)
        } else if side {
            let outer = 8.0
            rect = CGRect(x:c.edge == .left ? outer : 3, y:r.minY-(gauge ? 1.5 : 0),
                          width:max(1,c.size.width-outer-3),height:r.height+(gauge ? 3 : 0))
        } else {
            rect = CGRect(x:r.minX-1.7,y:4,width:r.width+3.4,height:max(1,c.size.height-13))
        }
        let light = hot || down ? (c.isPreview ? 0.72 : 1.0) : 0
        let bearing = sun.map { min(1,max(-1,$0*1.35)) } ?? drift
        let direction = bearing < 0 ? 1.0 : -1.0
        let swing = direction * (0.76 + 0.24*abs(bearing))
        let target = down ? -direction : hot ? swing : bearing
        let fixed = reduced || c.isPreview
        return Recess(side:side,button:button,compact:compact || gauge,topRoom:Double(r.minY-rect.minY)+8,variation:sin(Double(i)*4.1+1),
                      angle:target,light:light,pressure:down ? 1 : 0)
            .frame(width:rect.width,height:rect.height)
            .animation(fixed ? nil : .easeInOut(duration:0.2),value:down)
            .animation(fixed ? nil : .easeInOut(duration:0.7),value:light)
            .animation(fixed ? nil : .easeInOut(duration:0.6),value:sun)
            .offset(x:rect.minX,y:rect.minY)
    }
}

struct SunCut {
    let dx, dy, tip: Double

    static func drift(_ seconds: Double) -> Double {
        0.69 + 0.31*cos(seconds * .pi / 45)
    }

    init(_ angle: Double, _ depth: Double, _ limit: Double) {
        let low = min(1,abs(angle))
        let extent = sin(low * .pi/2)
        dx = (angle < 0 ? -1 : 1) * limit * extent
        let noon = min(2.3,depth*0.4)
        dy = noon + (depth-noon)*extent
        tip = noon + (min(1.5,depth*0.24)-noon)*extent
    }

    init(angle:Double, size:CGSize, side:Bool, compact:Bool, button:Bool,
         topRoom:Double, variation:Double) {
        let maximum = compact ? 5.6 : min(topRoom,9.85 + variation*0.15)
        let depth = button ? min(size.width,size.height)*0.17 : min(size.height*0.19, max(0,maximum))
        let limit = button ? depth : min(size.width*0.16,compact ? (side ? 4.2 : 5.2) : side ? 7.5 : 4.5)
        self.init(angle,depth,limit)
    }

    // Only the projected corner connects the two inner edges.
    func outline(_ size:CGSize, rim:Double, sill:Double) -> [CGPoint] {
        [.zero, CGPoint(x:size.width,y:0), CGPoint(x:size.width-rim,y:tip),
         CGPoint(x:abs(dx),y:dy), CGPoint(x:abs(dx)*0.26,y:size.height-sill),
         CGPoint(x:0,y:size.height)]
    }
}

private struct Recess: View, Animatable {
    let side,button,compact: Bool
    let topRoom, variation: Double
    var angle,light,pressure:Double
    var animatableData: AnimatablePair<Double,AnimatablePair<Double,Double>> {
        get { .init(angle,.init(light,pressure)) }
        set { angle = newValue.first; light = newValue.second.first; pressure = newValue.second.second }
    }
    var body: some View {
        Canvas { g,s in
            let w = s.width, h = s.height
            let cut = SunCut(angle:angle,size:s,side:side,compact:compact,button:button,
                             topRoom:topRoom,variation:variation)
            let box = Path(CGRect(origin:.zero,size:s))
            let face = chalk(0xfaf7f0)
            g.fill(box,with:.color(face))
            if light > 0 {
                let reach = side ? h : w
                let a = reach*(light*1.6-0.6)
                let b = a+0.6*reach
                let warm = Gradient(colors:[chalk(0xffbf80),chalk(0xffd39f),face])
                let from = CGPoint(x:side ? 0 : a,y:side ? a : 0)
                let to = CGPoint(x:side ? 0 : b,y:side ? b : 0)
                g.fill(box,with:.linearGradient(warm,startPoint:from,endPoint:to))
                g.fill(box,with:.color(chalk(0xff893c).opacity(pressure*0.36)))
            }
            if cut.dx < 0 { g.translateBy(x:w,y:0); g.scaleBy(x:-1,y:1) }
            let sill = button ? 1.1 : 1.9
            let rim = sill * min(1,abs(angle)*3)
            let edge = CGPoint(x:w-rim,y:h-sill)
            func facet(_ points:[CGPoint], _ shading:GraphicsContext.Shading) {
                var p = Path()
                p.addLines(points)
                p.closeSubpath()
                g.fill(p,with:shading)
            }
            // Sunlit plaster returns meet in a mitre opposite the cast shadow.
            if rim > 0 {
                facet([CGPoint(x:w,y:0),CGPoint(x:w,y:h),edge,CGPoint(x:w-rim,y:0)],
                      .linearGradient(Gradient(colors:[chalk(0xc4b6a3),.white]),
                        startPoint:edge,endPoint:CGPoint(x:w,y:h-sill)))
            }
            facet([CGPoint(x:0,y:h-sill),edge,CGPoint(x:w,y:h),CGPoint(x:0,y:h)],
                  .linearGradient(Gradient(colors:[chalk(0xc4b6a3),.white,.white]),
                    startPoint:edge,endPoint:CGPoint(x:w-rim,y:h)))
            let points = cut.outline(s,rim:rim,sill:sill)
            let shadow = Gradient(colors:[chalk(0x40362f),chalk(0x68594e),chalk(0x927e6d)])
            facet(points,.linearGradient(shadow,startPoint:.zero,endPoint:CGPoint(x:w*0.78*min(1,abs(angle)*3),y:h*0.67)))
            if light > 0 {
                facet(points,.color(chalk(0xb54d17).opacity(light*0.54)))
            }
            // Keep the arris entirely within the shaded lip.
            let thickness = min(button ? 0.55 : 0.9,cut.tip*0.65)
            let sideWidth = min(thickness,abs(cut.dx)*0.26)
            let ink = GraphicsContext.Shading.color(chalk(0x30251f).opacity(0.86))
            facet([.zero,CGPoint(x:w,y:0),CGPoint(x:w-rim*thickness/max(0.001,cut.tip),y:thickness),
                   CGPoint(x:sideWidth,y:thickness),CGPoint(x:sideWidth,y:h-sill),
                   CGPoint(x:0,y:h)],ink)
        }
    }
}
