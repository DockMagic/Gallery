import DockMagicKit
import SwiftUI

struct CumulusPillowsSkin: DockSkin {
    let id = "cumulus-pillows"
    let name = "Cumulus Pillows"
    var colors: SkinColors {
        SkinColors(hover: .clear, pressed: .clear, selected: .clear,
                   text: Color(red: 0.025, green: 0.075, blue: 0.21),
                   secondaryText: Color(red: 0.11, green: 0.20, blue: 0.39),
                   separator: Color.white.opacity(0.63))
    }

    func background(_ c: SkinContext) -> some View { Sky(c: c) }
}

struct Sky: View {
    let c: SkinContext
    @Environment(\.accessibilityReduceMotion) var reduced
    var body: some View {
        ZStack(alignment: .topLeading) {
            LinearGradient(colors: [Color(red: 0.28, green: 0.48, blue: 0.88),
                                    Color(red: 0.39, green: 0.59, blue: 0.96),
                                    Color(red: 0.52, green: 0.74, blue: 1)],
                           startPoint: c.edge == .bottom ? .top : .leading,
                           endPoint: c.edge == .bottom ? .bottom : .trailing)
            Atmosphere(c: c)
            DMAnimation(c, fps: 6) { t in
                ZStack(alignment: .topLeading) {
                    Color.clear
                    ForEach(c.tiles.indices, id: \.self) { i in
                        let r = c.tiles[i]
                        let hover = c.hoveredIndex == i
                        let press = c.pressedIndex == i
                        let drift = reduced || c.isPreview ? 0 : sin(t * 0.42 + Double(i) * 2.3)
                        Pillow(index: i, side: c.edge != .bottom,
                               bloom: hover ? (c.isPreview ? 0.78 : 1) : 0,
                               push: press ? 1 : 0)
                            .animation(reduced || c.isPreview ? nil : .easeInOut(duration: hover ? 0.85 : 1.1), value: hover)
                            .animation(reduced || c.isPreview ? nil : .easeOut(duration: 0.14), value: press)
                            .frame(width: r.width + 12, height: r.height + 12)
                            .position(x: r.midX + drift * 0.54, y: r.midY + drift * 0.32)
                    }
                }
            }
        }
    }
}

struct Pillow: View, Animatable {
    let index: Int
    let side: Bool
    var bloom: CGFloat
    var push: CGFloat
    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { .init(bloom, push) }
        set { bloom = newValue.first; push = newValue.second }
    }

    // Work in units of a 40-point Dock so the lobes grow on side Docks.
    func puffs(width w: CGFloat, rise: CGFloat) -> [CGRect] {
        let count = max(1, Int(((w-16)/23).rounded()))
        let weights = (0..<count).map { 1 + 0.34*cos(CGFloat($0)*2.47 + CGFloat(index)*1.81) }
        let step = (w-16)/weights.reduce(0,+)
        var left: CGFloat = 8
        var result = [CGRect]()
        for j in 0..<count {
            let phase = CGFloat(j)*2.47 + CGFloat(index)*1.81
            let size = count == 1 ? 0.88 : 0.5 + 0.5*cos(phase)
            let x = left + step*weights[j]/2 + 1.6*sin(phase)
            left += step*weights[j]
            let radius = min(x-2,w-x-2,8.6 + 10.8*size + rise*1.8)
            let top = 6 - 7.7*size - rise*1.85
            result.append(CGRect(x:x-radius,y:top,width:2*radius,height:13+7*size))
        }
        // A few broad bubbles rise through the valleys, centre first.
        let extras = max(1,Int(w/55))
        for j in 0..<extras {
            let fraction = (CGFloat(j)+0.5)/CGFloat(extras)
            let target = w*fraction
            let valley = result.prefix(count).min {
                abs($0.midX-target)-$0.minY*2 < abs($1.midX-target)-$1.minY*2
            }
            let x = count == 1 ? w*0.34 : (valley?.midX ?? target)+3
            let growth = min(1,max(0,(rise-abs(fraction-0.5)*0.32)*1.22))
            let radius = min(x-2,w-x-2,9+growth*4+sin(CGFloat(j)*2.2))
            let top = 9-growth*(11.4+0.65*cos(CGFloat(j)))
            result.append(CGRect(x:x-radius,y:top,width:radius*2,height:18))
        }
        return result
    }

    func ends(width w: CGFloat, base: CGFloat, rise: CGFloat) -> [CGRect] {
        var ends = [CGRect]()
        let count = max(2,Int((base-8)/14))
        for sign: CGFloat in [-1,1] {
            for j in 0..<count {
                let phase = CGFloat(index)*1.7+CGFloat(j)*2.8+sign
                let f = CGFloat(j)/CGFloat(count-1)
                let y = 14 + (base-22)*f + 1.1*sin(phase)
                let edge = -0.45 - 0.68*cos(phase) - 0.78*rise
                let width = 17 + 3*sin(phase) + 2*rise
                let height = 16.8 + 2.1*cos(phase) + rise
                let x = sign < 0 ? edge : w-edge-width
                ends.append(CGRect(x:x,y:min(y-height/2,base+1.7-height),width:width,height:height))
            }
        }
        return ends
    }

    var body: some View {
        Canvas { g, size in
            let width = size.width-12, height = size.height-12
            guard width > 0, height > 0 else { return }
            let u = min(side ? width/43 : height/40, width/36, height/34, 1.65)
            let w = width/u, h = height/u
            g.translateBy(x:6,y:6+2*u*push)
            g.scaleBy(x:u,y:u)
            let rise = bloom*(1-push*0.68)
            let base = h - (side ? 4.7 : 5) + rise*1.2 - push*2
            let core = CGRect(x:4,y:9,width:w-8,height:base-9)
            var outline = Path(roundedRect:core,cornerRadius:8)
            let crown = puffs(width:w,rise:rise)
            let edges = ends(width:w,base:base,rise:rise)
            for r in crown + edges { outline.addEllipse(in:r) }
            var shadow = g
            shadow.translateBy(x:0,y:1.6)
            shadow.fill(outline,with:.color(Color(red:0.12,green:0.22,blue:0.63).opacity(0.46)))
            g.fill(outline,with:.color(.white))
            let extras = max(1,Int(w/55))
            for r in crown.dropLast(extras) { billow(&g,r,sun:bloom) }
            if rise > 0 {
                var bubbles = g
                bubbles.opacity = min(1,rise*1.6)
                for r in crown.suffix(extras) { billow(&bubbles,r,sun:bloom) }
            }
            for r in edges { billow(&g,r,sun:bloom*0.76) }
            // Feather the lobes into a quiet white face from both axes.
            g.clip(to:outline)
            var face = g
            face.clipToLayer { mask in
                let fade = min(7/w,0.22)
                mask.fill(outline,with:.linearGradient(Gradient(stops:[
                    .init(color:.white.opacity(0),location:0),
                    .init(color:.white,location:fade),
                    .init(color:.white,location:1-fade),
                    .init(color:.white.opacity(0),location:1)
                ]),startPoint:.zero,endPoint:CGPoint(x:w,y:0)))
            }
            face.fill(outline,with:.linearGradient(Gradient(colors:[.white.opacity(0),.white]),
                startPoint:CGPoint(x:0,y:7),endPoint:CGPoint(x:0,y:15)))
            g.fill(outline,with:.linearGradient(Gradient(colors:[lilac.opacity(0),lilac]),
                startPoint:CGPoint(x:0,y:base-7),endPoint:CGPoint(x:0,y:base+1)))
        }
    }
}

private let lilac = Color(red:0.66,green:0.62,blue:0.90)

private func billow(_ g: inout GraphicsContext,_ rect: CGRect,sun: CGFloat) {
    var layer = g
    layer.translateBy(x:rect.minX,y:rect.minY)
    layer.scaleBy(x:rect.width,y:rect.height)
    let disc = Path(ellipseIn:CGRect(x:0,y:0,width:1,height:1))
    layer.fill(disc,with:.radialGradient(Gradient(stops:[
        .init(color:.white,location:0),
        .init(color:.white,location:0.38),
        .init(color:Color(red:0.91,green:0.91,blue:1),location:0.66),
        .init(color:lilac,location:1)
    ]),center:CGPoint(x:0.37,y:0.13),startRadius:0,endRadius:0.69))
    if sun > 0 {
        layer.opacity *= sun
        layer.fill(disc,with:.radialGradient(Gradient(colors:[
            .white.opacity(0),Color(red:1,green:0.97,blue:0.82),Color(red:1,green:0.78,blue:0.32)
        ]),center:CGPoint(x:0.5,y:0.61),startRadius:0.23,endRadius:0.65))
    }
}

struct Atmosphere: View {
    let c: SkinContext
    var body: some View {
        Canvas { g, size in
            let horizontal = c.edge == .bottom
            for (i,tile) in c.tiles.enumerated() where i % 2 == 0 {
                var mist = g
                mist.translateBy(x:horizontal ? tile.maxX : size.width*(i == 2 ? 0.7 : 0.3),
                                 y:horizontal ? size.height*(i == 2 ? 0.87 : 0.13) : tile.maxY)
                mist.rotate(by:.degrees(i == 2 ? 6 : -5))
                mist.scaleBy(x:horizontal ? 46 : 29,y:5)
                mist.fill(Path(ellipseIn:CGRect(x:-1,y:-1,width:2,height:2)),
                          with:.radialGradient(Gradient(colors:[.white.opacity(0.52),.white.opacity(0)]),
                                               center:.zero,startRadius:0,endRadius:1))
            }
            for r in [c.pinButton,c.addButton,c.settingsButton].compactMap({$0}) {
                let d = min(r.width,r.height)
                var puff = g
                puff.translateBy(x:r.midX,y:r.midY)
                puff.scaleBy(x:d/20,y:d/20)
                billow(&puff,CGRect(x:-7,y:-9,width:14,height:16),sun:0)
                billow(&puff,CGRect(x:-10,y:-4,width:11,height:12),sun:0)
                billow(&puff,CGRect(x:-3,y:-5,width:13,height:13),sun:0)
                puff.fill(Path(ellipseIn:CGRect(x:-7,y:-5,width:14,height:11)),with:.color(.white))
            }
        }
    }
}
