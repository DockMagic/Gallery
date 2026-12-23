import DockMagicKit
import SwiftUI

let ink = Color(red:0.19,green:0.105,blue:0.07)
let paper = Color(red:1,green:0.92,blue:0.74)
let rust = Color(red:0.64,green:0.21,blue:0.095)
let teal = Color(red:0.055,green:0.31,blue:0.28)
let brass = Color(red:0.97,green:0.69,blue:0.31)
struct Wood:View {
    var body:some View {
        Canvas { g,s in
            for i in 0..<Int(s.height/2) {
                let y = CGFloat(i)*2
                var p = Path()
                p.move(to:CGPoint(x:0,y:y))
                p.addCurve(to:CGPoint(x:s.width,y:y+sin(y)*3),control1:CGPoint(x:s.width*0.3,y:y+cos(y/9)*12),control2:CGPoint(x:s.width*0.8,y:y+sin(y/15)*8))
                g.stroke(p,with:.color((i%3 == 0 ? brass : .black).opacity(0.07)),lineWidth:1+cos(y)*0.7)
            }
        }.background(LinearGradient(colors:[ink,Color(red:0.48,green:0.25,blue:0.13),ink],startPoint:.topLeading,endPoint:.bottomTrailing))
    }
}
struct Sole:View {
    let wear:Double
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        Rubber(wear:wear).animation(reduce ? nil : .easeOut(duration:0.8),value:wear)
    }
}
struct Rubber:View,Animatable {
    var wear:Double
    var animatableData:Double {
        get { wear }
        set { wear = newValue }
    }
    var body:some View {
        Canvas { g,s in
                let k = min(s.width/104,s.height/42)
                g.translateBy(x:(s.width-104*k)/2,y:(s.height-42*k)/2)
                g.scaleBy(x:k,y:k)
                var outline = Path()
                outline.move(to:.init(x:2,y:23))
                outline.addCurve(to:.init(x:44,y:10),control1:.init(x:2,y:-2),control2:.init(x:29,y:12))
                outline.addCurve(to:.init(x:102,y:22),control1:.init(x:65,y:9),control2:.init(x:93,y:-15))
                outline.addCurve(to:.init(x:47,y:35),control1:.init(x:106,y:51),control2:.init(x:65,y:38))
                outline.addCurve(to:.init(x:2,y:23),control1:.init(x:30,y:32),control2:.init(x:2,y:49))
                let base = Color(red:0.14,green:0.135,blue:0.13)
                g.fill(outline,with:.color(base))
                var rubber = g
                rubber.clip(to:outline)
                // Each lug has its own contact pressure. Its two shoulders
                // survive longer than the raised ridge down the middle.
                let pressure = [0.73,1.0,0.92,0.44,0.18,0.26,0.63,0.98,1.0,0.84,0.48]
                for (i,h) in [7.0,10,9,7,5,7,11,14,14,11,7].enumerated() {
                    let x = Double(i)*8+9
                    let y = i > 6 ? 21.0 : 23.0
                    let abrasion = pressure[i]*wear
                    for side in [-1.0,1.0] {
                        let offset = side*(i < 4 ? 0.15 : -0.13)
                        let loss = abrasion*(1+offset+0.09*sin(x))
                        let gap = min(1,max(0,(loss-0.18)*1.55))
                        let end = 1-0.21*loss
                        guard end > gap else { continue }
                        let from = CGPoint(x:x+4*(1-gap),y:y+side*h*gap)
                        let to = CGPoint(x:x+4*(1-end),y:y+side*h*end)
                        let opacity = max(0,1-loss*1.03)
                        let edge = max(0,1-loss*4)
                        var ridge = Path()
                        ridge.move(to:from)
                        ridge.addLine(to:to)
                        let shades = Gradient(colors:[paper.opacity(edge),paper.opacity(opacity*0.85),paper.opacity(opacity)])
                        rubber.stroke(ridge,with:.linearGradient(shades,startPoint:from,endPoint:to),
                                      style:StrokeStyle(lineWidth:4.5-2.6*loss,lineCap:.round))
                    }
                }
                // Fine abrasion marks in the exposed flat rubber.
                for cx in [19.0,76.0] {
                    for j in 0..<17 {
                        let t = Double(j)
                        let x = cx + 13*sin(4*t)
                        let y = (cx < 40 ? 24.0 : 20.0) + 8*cos(7*t)
                        var scratch = Path()
                        scratch.move(to:.init(x:x-2,y:y+0.5))
                        scratch.addLine(to:.init(x:x+2+2*sin(t),y:y-0.5))
                        rubber.stroke(scratch,with:.color(paper.opacity(0.26*wear)),lineWidth:0.85)
                    }
                }
                g.stroke(outline,with:.color(brass),lineWidth:2.5)
        }.aspectRatio(104/42,contentMode:.fit)
    }
}
struct Swing: ViewModifier {
    let amount:Double
    var anchor:UnitPoint = .top
    @State private var tilted = false
    @Environment(\.accessibilityReduceMotion) var reduce
    func body(content:Content) -> some View {
        content.rotationEffect(.degrees(tilted ? 6 : 0),anchor:anchor)
            .onChange(of:amount) { _,_ in
                guard !reduce else { return }
                withAnimation(.easeOut(duration:0.1),completionCriteria:.logicallyComplete) { tilted = true } completion: {
                    withAnimation(.spring(duration:0.7,bounce:0.52)) { tilted = false }
                }
            }
    }
}
struct ShoeMiles: DockWidget {
    let id = "shoe-miles", name = "Shoe Miles", symbol = "shoeprints.fill"
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Memory shelf"] }
    var popupSizing:PopupSizing {
        let size = CGSize(width:444,height:574)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext) -> some View { ShoeTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Shop(c:c) }
}
struct ShoeTile:View {
    let c:TileContext
    @ObservedObject var model = Bench.shared
    var body:some View {
        let rack = c.isPreview ? (c.previewState == .empty ? Rack() : Rack.example(0)) : model.rack
        let error = c.isPreview ? c.previewState == .failed : model.failed
        let busy = c.isPreview ? c.previewState == .loading : !model.ready
        let pair = error || busy ? nil : rack.selected
        let title = c.size.width < 50 && pair == nil ? (error ? "Retry" : busy ? "Wait" : "Add") : error ? "Retry" : busy ? "Loading" : pair.map { rack.unit.label($0.total) } ?? "Add pair"
        let full = c.tier == .full
        let wide = c.size.width > c.size.height*1.65
        let h = c.size.height
        let glyph = c.tier == .glyph
        let text = VStack(spacing:0) {
            if full {
                Text(pair?.name ?? "Shoe Miles").font(.system(size:max(10,h*0.16),weight:.bold,design:.serif))
                    .lineLimit(1).truncationMode(.tail)
            }
            Group {
                if let pair { Rolling(km:pair.total,unit:rack.unit) }
                else { Text(title) }
            }.font(.system(size:pair == nil ? (full ? 14 : 11) : max(12,h*(wide ? (full ? 0.335 : 0.32) : 0.27)),weight:.heavy,design:.rounded))
                .fontWidth(!wide && !full ? .compressed : .standard)
                .monospacedDigit().lineLimit(1).minimumScaleFactor(0.43).padding(.horizontal,wide ? 2 : 0)
        }.foregroundStyle(ink)
        let sole = Sole(wear:pair?.wear ?? 0)
        ZStack {
            Wood()
            if wide {
                let r = max(2.6,h*0.064)
                HStack(spacing:2) {
                    sole.frame(width:c.size.width*(full ? 0.34 : 0.29))
                    text.padding(.top,r*2.8).frame(maxWidth:.infinity,maxHeight:.infinity)
                        .background(paper,in:Ticket())
                        .modifier(Hanging(amount:pair?.total ?? 0,radius:r,length:r*2.45))
                        .id(pair?.id)
                }.padding(.horizontal,4).padding(.vertical,2)
            } else {
                let r = full ? h*0.038 : 1.8
                if full || glyph {
                    VStack(spacing:0) {
                        if full { sole.frame(height:h*0.28) }
                        text.padding(.horizontal,full ? 4 : 1).padding(.top,r*2.7)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(paper,in:Ticket())
                            .modifier(Hanging(amount:pair?.total ?? 0,radius:r,length:r*2.35))
                            .id(pair?.id)
                    }.padding(.horizontal,full ? 2 : 1).padding(.vertical,full ? 1 : 0)
                } else {
                    let top = h*0.4
                    ZStack(alignment:.top) {
                        sole.frame(height:top-1).padding(.leading,6)
                        text.padding(.leading,8).padding(.trailing,2)
                            .frame(maxWidth:.infinity,maxHeight:.infinity)
                            .background(paper,in:Ticket())
                            .modifier(Hanging(amount:pair?.total ?? 0,radius:r,length:top,x:0.105))
                            .id(pair?.id)
                    }.padding(1)
                }
            }
        }.clipShape(RoundedRectangle(cornerRadius:h*0.16))
        .overlay(RoundedRectangle(cornerRadius:h*0.16).strokeBorder(c.isPopupOpen ? brass : .white.opacity(c.isHovered ? 0.85 : 0.15),lineWidth:c.isPopupOpen ? 3 : 1.5))
        .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.08 : 0)
        .tileValue((pair?.name ?? "Shoe Miles")+" "+title)
        .task { if !c.isPreview { await model.load() } }
    }
}
