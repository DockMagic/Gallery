import DockMagicKit
import SwiftUI
import AppKit

struct RegexLens: DockWidget {
    let id = "regex-lens"
    let name = "Regex Lens"
    let symbol = "magnifyingglass"
    var tileWidth: TileWidth { .extraWide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 650, height: 590),
                    min: CGSize(width: 570, height: 520), max: CGSize(width: 720, height: 700))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Breakdown","Replace","Cheat sheet","Saved","Invalid","Long pattern"] }
    func tile(_ c: TileContext) -> some View {
        LensTile(c: c, lab: c.isPreview ? Lab(preview: c.previewState, example: c.previewExample) : Lab.shared)
    }
    func popup(_ c: PopupContext) -> some View {
        Workbench(c: c, lab: c.isPreview ? Lab(preview: c.previewState, example: c.previewExample) : Lab.shared)
    }
}

extension Color {
    init(ink: UInt32) {
        self.init(red: Double(ink >> 16)/255, green: Double(ink >> 8 & 255)/255, blue: Double(ink & 255)/255)
    }
    static let baseInk = Color(ink: 0x0C1421)
    static let well = Color(ink: 0x08111C)
    static let frost = Color(ink: 0xEFF8FF)
    static let labelInk = Color(ink: 0xA8BBD0)
    static let mintInk = Color(ink: 0x65F2D1)
    static let roseInk = Color(ink: 0xFF92AE)
    static let lilacInk = Color(ink: 0xBFA3FF)
    static let goldInk = Color(ink: 0xFFC882)
    static let stains: [Color] = [.mintInk, .roseInk, .lilacInk, .goldInk, Color(ink: 0x77C8FF)]
    static let rim = Color(ink: 0x35475B)
}

// A static glass field with dyed cells around a clear central readout.
struct Optic: View {
    var value: Int?
    var symbol = "asterisk"
    var detail = false
    var focus = false
    var seed = 0
    private func draw(_ ctx: inout GraphicsContext, d: CGFloat, digits: Int) {
        let radius = d / 2
        let center = CGPoint(x: radius, y: radius)
        let cells = detail ? 17 : 7
        for i in 0..<cells {
            let a: CGFloat = CGFloat(i)*6.283185 / CGFloat(cells) + 0.28 + CGFloat(seed % 9)*0.07
            if abs(sin(a)) < (digits > 2 ? 0.79 : 0.52) { continue }
            let r = d * (0.024 + CGFloat((i*7 + 3) % 5)*0.011)
            let orbit = d * (i.isMultiple(of: 3) ? 0.34 : 0.375)
            let p = CGPoint(x: radius + cos(a)*orbit, y: radius + sin(a)*orbit)
            let dye = Color.stains[(i*3+seed)%Color.stains.count]
            let outline = Path(ellipseIn: CGRect(x:p.x-r, y:p.y-r, width:2*r, height:2*r))
            ctx.fill(outline, with: .radialGradient(Gradient(colors:[dye.opacity(0.9), dye.opacity(0.22), dye.opacity(0.64)]), center:p, startRadius:0, endRadius:r))
            ctx.stroke(outline, with: .color(dye.opacity(0.85)), lineWidth: max(0.5,d*0.005))
            ctx.fill(Path(ellipseIn: CGRect(x:p.x-r*0.6,y:p.y-r*0.5,width:r*0.7,height:r*0.7)), with: .color(dye))
            if detail {
                for j in 1...4 {
                    let b = a + CGFloat(j)*0.048
                    let t = d * (0.30 + 0.028*CGFloat((i+j*3)%5))
                    ctx.fill(Path(ellipseIn: CGRect(x:radius+cos(b)*t,y:radius+sin(b)*t,width:1.6,height:1.6)), with:.color(dye.opacity(0.75)))
                }
            }
        }
        if detail {
            for i in 0..<72 {
                let a = CGFloat(i)*CGFloat.pi/36
                let t = i.isMultiple(of: 6) ? 0.435 : 0.46
                var tick = Path()
                tick.move(to: CGPoint(x: center.x+cos(a)*d*t, y:center.y+sin(a)*d*t))
                tick.addLine(to: CGPoint(x:center.x+cos(a)*d*0.478, y:center.y+sin(a)*d*0.478))
                ctx.stroke(tick, with: .color(.frost.opacity(i.isMultiple(of: 6) ? 0.9 : 0.45)),lineWidth:1)
            }
        }
    }
    var body: some View {
        GeometryReader { proxy in
            let d = min(proxy.size.width, proxy.size.height)
            let radius = d / 2
            let number = value.map(String.init) ?? ""
            let thin = d < 34
            ZStack {
                Circle().fill(RadialGradient(colors: [.well, Color(ink: 0x102738), Color(ink: 0x205965), .well],
                                             center: .center, startRadius: d*0.16, endRadius: radius))
                if !thin {
                    Canvas { ctx, size in
                        draw(&ctx, d: size.width, digits: number.count)
                    }.blur(radius: focus ? 4 : 0).scaleEffect(focus ? 0.94 : 1)
                }
                Circle().strokeBorder(LinearGradient(colors:[.frost,.mintInk.opacity(0.6),.rim,.lilacInk], startPoint:.topLeading,endPoint:.bottomTrailing), lineWidth: max(1, d*0.015))
                if let value {
                    VStack(spacing: 0) {
                        Text(String(value))
                            .font(.system(size: max(10,min((detail ? d * 0.28 : max(d >= 24 ? 13 : 11,d * 0.49)), (d-6) / (CGFloat(number.count)*0.7))),weight:.bold, design:.rounded))
                            .monospacedDigit().fixedSize()
                        if detail {
                            Text(value == 1 ? "match" : "matches").font(.system(size:13,weight:.medium)).foregroundStyle(Color.mintInk)
                        }
                    }.blur(radius: focus ? 1.6 : 0)
                } else {
                    Image(systemName:symbol).font(.system(size:max(10,d*0.34),weight:.semibold)).foregroundStyle(Color.mintInk)
                }
            }
            .foregroundStyle(Color.frost)
            .frame(width:d,height:d)
            .position(x:proxy.size.width/2,y:proxy.size.height/2)
        }
    }
}

struct LensTile: View {
    let c: TileContext
    @ObservedObject var lab: Lab

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var refocusing = false
    @State private var focusTask: Task<Void,Never>?

    private func typeSize(_ pattern:String, width:CGFloat, preferred:CGFloat) -> CGFloat {
        let font = NSFont.monospacedSystemFont(ofSize:preferred,weight:.semibold)
        let measured = pattern.size(withAttributes:[.font:font]).width
        return max(10,min(preferred,preferred * width / max(1,measured)))
    }

    // Reserve a real ellipsis and keep the type size fixed even for long patterns.
    private func snippet(_ pattern: String, width: CGFloat, font: CGFloat) -> String {
        let face = NSFont.monospacedSystemFont(ofSize:font,weight:.semibold)
        let attributes: [NSAttributedString.Key:Any] = [.font:face]
        let source = pattern.replacingOccurrences(of:" ",with:"·").replacingOccurrences(of:"\n",with:"↵")
        if source.size(withAttributes:attributes).width <= width { return source }
        var prefix = ""
        for ch in source {
            if (prefix + String(ch) + "…").size(withAttributes:attributes).width > width { break }
            prefix.append(ch)
        }
        return prefix + "…"
    }
    var body: some View {
        let w = c.size.width, h = c.size.height
        let wide = w > 1.85*h
        let stacked = !wide && h >= 49 && w >= 45
        let slide = lab.last
        let label = lab.phase == .failed ? "Retry" : lab.phase == .loading ? "Loading" : "Regex Lens"
        let icon = lab.phase == .failed ? "exclamationmark" : lab.phase == .loading ? "hourglass" : "magnifyingglass"
        let value = slide?.count
        let length = value.map { String($0).count } ?? 1
        let edge = min(w,h)
        let d = wide ? h-10 : stacked ? min(w-10,h-27) : edge-6
        let frame = RoundedRectangle(cornerRadius:min(15,edge*0.26), style:.continuous)
        ZStack {
            frame.fill(LinearGradient(colors:[Color(ink:0x192F40), .baseInk, Color(ink:0x141933)], startPoint:.topLeading,endPoint:.bottomTrailing))
            frame.strokeBorder(c.isPopupOpen ? Color.mintInk : c.isHovered ? .frost : .rim,lineWidth:c.isPopupOpen ? 2 : 1)
            if wide {
                HStack(spacing: max(5,h*0.15)) {
                    if let value, CGFloat(length)*7 > d-5 {
                        Text(String(value)).font(.system(size:max(13,d*0.47),weight:.bold,design:.rounded)).monospacedDigit().fixedSize()
                    } else {
                        Optic(value:value, symbol:icon).frame(width:d,height:d)
                    }
                    VStack(alignment:.leading,spacing:2) {
                        if let slide {
                            if h >= 44 {
                                let width = w - d - max(12,h*0.24) - max(5,h*0.15) - 5
                                let font = typeSize(slide.item.pattern,width:width,preferred:min(16,h*0.23))
                                Text(snippet(slide.item.pattern,width:width,font:font))
                                    .font(.system(size:font,weight:.semibold,design:.monospaced))
                                    .foregroundStyle(Color.mintInk).fixedSize()
                            }
                            Text(h < 36 && length >= 3 ? "hits" : slide.count == 1 ? "match" : "matches").font(.system(size:max(10,min(13,h*0.21)),weight:.medium))
                                .foregroundStyle(h >= 44 ? Color.labelInk : Color.mintInk)
                        } else {
                            Text(h < 44 && lab.phase == .ready ? "Regex" : label).font(.system(size:max(10,min(17,h*0.26)),weight:.bold,design:.rounded))
                            if h >= 48 {
                                Text(lab.phase == .ready ? "Try a pattern" : "Regex Lens").foregroundStyle(Color.mintInk).font(.system(size:max(10,min(13,h*0.2))))
                            }
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal, max(6,h*0.12))
            } else {
                VStack(spacing: 2) {
                    if CGFloat(length)*8 > d-4, let value {
                        Text(String(value)).font(.system(size:max(10,min((w-10)/(0.7*CGFloat(length)),d*0.72)),weight:.bold,design:.rounded)).monospacedDigit()
                            .frame(height:d)
                    } else {
                        Optic(value:value,symbol:icon).frame(width:d,height:d)
                    }
                    if stacked {
                        let font = typeSize(slide?.item.pattern ?? label,width:w-17,preferred:min(13,h*0.16))
                        Text(slide.map { snippet($0.item.pattern,width:w-17,font:font) } ?? (w < 72 && lab.phase == .ready ? "Regex" : label))
                            .font(.system(size:font,weight:.semibold,design:slide == nil ? .rounded : .monospaced))
                            .foregroundStyle(Color.mintInk).padding(.horizontal,6)
                    }
                }
            }
        }.foregroundStyle(Color.frost).lineLimit(1)
            .frame(width:w-3,height:h-3).scaleEffect(c.isPressed ? 0.93 : 1)
            .brightness(c.isHovered ? 0.07 : 0).frame(width:w,height:h)
            .blur(radius:refocusing ? 1.6 : 0)
            .onChange(of:slide?.item.pattern) { _,_ in
                guard !c.isPreview, c.dockVisible, !reduceMotion else { return }
                focusTask?.cancel()
                focusTask = Task { @MainActor in
                    withAnimation(.easeIn(duration:0.07)) { refocusing = true }
                    do { try await Task.sleep(for:.milliseconds(85)) } catch { return }
                    withAnimation(.easeOut(duration:0.32)) { refocusing = false }
                }
            }
            .onDisappear { focusTask?.cancel(); refocusing = false }
            .tileValue(slide.map { "\($0.item.notation), \($0.count) matches" } ?? label)
    }
}
