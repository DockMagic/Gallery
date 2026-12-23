import SwiftUI
import DockMagicKit

struct MiniGlass: View, Animatable {
    var position: CGFloat
    var mark: String
    var target: String = "%"
    var animatableData: CGFloat {
        get { position }
        set { position = newValue }
    }
    var body: some View {
        Canvas { g, size in
            let r = min(size.height/2.87, size.width/4.55)
            let mid = CGPoint(x: size.width/2-r*0.34, y: size.height/2-r*0.22)
            let a = CGPoint(x: mid.x-r*0.74,y:mid.y)
            let b = CGPoint(x: mid.x+r*0.74,y:mid.y)
            func draw(_ ctx: inout GraphicsContext) {
                // Two engraved currency medallions are fixed to the note.
                let note = CGRect(x: mid.x-1.55*r,y:mid.y-0.74*r,width:3.10*r,height:1.48*r)
                let bank = Path(roundedRect:note,cornerRadius:r*0.12)
                ctx.fill(bank.offsetBy(dx:0,dy:0.09*r),with:.color(.ink.opacity(0.6)))
                ctx.fill(bank,with:.linearGradient(Gradient(colors:[.mint,.parchment,.mint]),
                          startPoint:a,endPoint:b))
                ctx.stroke(bank,with:.color(.jade),lineWidth:max(0.5,r*0.05))
                if r > 10 {
                    ctx.stroke(Path(roundedRect:note.insetBy(dx:r*0.1,dy:r*0.09),cornerRadius:0.1*r),
                               with:.color(.jade.opacity(0.75)),lineWidth:r*0.025)
                }
                for (point, sign) in [(a,mark),(b,target)] {
                    let stamp = Seal(line:sign,caption:"",magnitude:nil,color:.ink,detail:false)
                    stamp.draw(&ctx,at:point,radius:r*0.49)
                }
            }
            draw(&g)
            let center = CGPoint(x: mid.x + (position-0.5)*r*1.48, y: mid.y)
            Optics.paint(&g, center: center, radius: r, zoom: 1.44, under: draw)
        }
    }
}

struct RateTile: View {
    let c: TileContext
    @ObservedObject private var model = Ledger.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var sweep = false
    private var data: Display {
        if c.isPreview { return .preview(c.previewState, c.previewExample) }
        return Display(sheet: model.book.draft, phase: model.live, rate: model.book.latest)
    }
    var body: some View {
        let d = data
        let w = c.size.width, h = c.size.height
        let pair = d.sheet.pair
        let ref = d.tileReference
        let note = d.cacheNote
        let cached = note != nil
        let value = ref.map { Figures.rate($0.rate) }
        let tiny = c.edge != .bottom && h < (cached ? 58 : 43)
        let wide = c.edge == .bottom
        let stacked = !wide && !tiny
        let active = c.isHovered || c.isPopupOpen
        let failed = ref == nil && [.locked,.offline,.denied,.failed].contains(d.phase)
        let corner = min(h,w)*0.17
        let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
        let bh = wide ? h-4 : tiny ? (cached && h >= 30 ? h*0.35 : h*0.48) : h-(cached ? 41 : 30)
        let bw = wide ? min(w*(cached && h < 48 ? 0.34 : 0.415),h*1.33) :
            tiny ? w*(cached && h < 30 ? 0.30 : 0.39) : min(w*0.88,bh*1.69)
        let iconX = wide ? bw/2+2 : tiny ? bw/2+0.7 : w*0.5
        let iconY = wide ? h*0.5 : tiny ? (cached && h >= 30 ? h*0.195 : h*0.276) : bh/2+1.5
        let position: CGFloat = c.isPopupOpen ? 1 : (c.isHovered != sweep ? 1 : 0)
        let symbols = ["INR":"₹","GBP":"£","USD":"$","EUR":"€","JPY":"¥","KRW":"₩","TRY":"₺","PHP":"₱","THB":"฿","ILS":"₪"]
        let stamp = failed ? "!" : (value == nil ? "?" : symbols[pair.from] ?? "%")
        let other = failed ? "!" : (value == nil ? "?" : symbols[pair.to] ?? "%")
        let tint: Color = failed ? .rust : .ink
        let name = pair.valid ? pair.title : "Exchange"
        let speech = ref.map { (cached ? d.phase.label + ", cached daily reference, one" : "Daily reference, one") + " \(Pair.name(pair.from)) equals \(Figures.rate($0.rate)) \(Pair.name(pair.to)), \(Days.display($0.day))" } ?? d.phase.label
        ZStack {
            shape.fill(LinearGradient(colors: [.parchment, Color(hex: c.isPressed ? 0xe3bf79 : 0xf5e8c6), .parchment], startPoint: .topLeading, endPoint: .bottomTrailing))
            if !tiny {
                Canvas { ctx, _ in
                    for i in 0..<14 {
                        var wave = Path()
                        let shift = CGFloat(i)*bw/26
                        let left = iconX - bw*0.46 + shift
                        wave.move(to: CGPoint(x: left,y: 2))
                        wave.addCurve(to: CGPoint(x: left+bw*0.45,y: bh-1),
                                      control1: CGPoint(x: left+bw*0.95,y: bh*0.43),
                                      control2: CGPoint(x: left-bw*0.5,y: bh*0.56))
                        ctx.stroke(wave, with: .color(.jade.opacity(0.20)), lineWidth: 0.65)
                    }
                }.frame(height: min(h,bh+4)).position(x: w/2,y: iconY).clipShape(shape)
            }
            if cached && tiny && h < 30 {
                Image(systemName:d.phase == .offline ? "wifi.slash" : "clock")
                    .font(.system(size:9,weight:.bold)).foregroundStyle(Color.rust)
                    .position(x:w-6,y:iconY)
            }
            MiniGlass(position: position, mark: stamp, target: other)
                .frame(width: bw,height: bh)
                .animation(reduced ? nil : .easeInOut(duration: 0.30), value: position)
                .position(x: iconX,y: iconY)
            Canvas { g, _ in
                func line(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ size: CGFloat, _ color: Color, bold: Bool = false) {
                    var ctx = g
                    let t = ctx.resolve(Text(text).font(.system(size: size,weight: bold ? .bold : .semibold, design: bold ? .rounded : .default)).foregroundColor(color))
                    let measured = t.measure(in: CGSize(width: 1000,height: 100))
                    ctx.translateBy(x: x,y: y)
                    ctx.scaleBy(x: min(1,width/max(1,measured.width)), y: 1)
                    ctx.draw(t, at: .zero)
                }
                let short = switch d.phase {
                case .empty: "Set pair"
                case .loading: "Loading"
                case .ready: "Daily rate"
                case .failed: "No rate"
                case .denied: "Blocked"
                case .offline: "Offline"
                case .locked: "Read error"
                }
                if tiny {
                    let label = pair.valid ? "\(symbols[pair.from] ?? pair.from)→\(symbols[pair.to] ?? pair.to)" : "Rate"
                    if let note, h >= 30 {
                        line(label,(bw+w)/2-0.8,h*0.18,w-bw-2.5,10,.jade)
                        line(value ?? short,w/2,h*0.50,w-5,max(11,h*0.37),tint,bold:true)
                        line(note,w/2,h*0.82,w-6,10,.rust)
                    } else {
                        let right = cached ? w-11 : w
                        line(label, (bw+right)/2-0.8,h*0.256,right-bw-2.5,10,.jade)
                        line(value ?? short, w/2,h*0.715,w-4,value == nil ? 10 : max(11,h*0.42),tint,bold:true)
                    }
                } else if stacked {
                    let offset: CGFloat = cached ? 11 : 0
                    line(name, w/2,h-23-offset,w-8, min(12,w*0.157),.jade)
                    line(value ?? short, w/2,h-10-offset,w-8,value == nil ? 11 : min(17,w*0.225),tint,bold:true)
                    if let note { line(note,w/2,h-7,w-9,10,.rust) }
                } else {
                    let left = bw+3
                    let width = w-left-5
                    let x = left+width/2
                    let big = h >= 75 || cached
                    let label = !pair.valid ? "Exchange rate" : big ? pair.title : pair.from+"→"+pair.to
                    line(label,x,h*(big ? 0.205 : 0.29),width,max(10,h*0.17),.jade)
                    line(value ?? (width > 92 ? d.phase.label : short),x,h*(big ? 0.515 : 0.675),width,
                         value == nil ? min(15,max(10,h*0.25)) : max(12,h*0.37),tint,bold:true)
                    if big {
                        let caption = note ?? ref.map { "Daily ECB · "+Days.display($0.day) } ?? "Fee Magnifier"
                        line(caption,x,h*0.815,width,max(10,h*0.12),cached ? .rust : .ink)
                    }
                }
            }
            shape.strokeBorder(c.isPressed ? Color.rust : c.isPopupOpen ? .jade : active ? .brass : .ink.opacity(0.32),
                               lineWidth: c.isPressed || c.isPopupOpen ? 2 : active ? 1.6 : 0.65)
        }
        .frame(width:w,height:h)
        .tileValue(speech)
        .help(speech)
        .onChange(of: model.book.latest) { _, _ in
            if !c.isPopupOpen && c.dockVisible && !c.isPreview { sweep.toggle() }
        }
    }
}
