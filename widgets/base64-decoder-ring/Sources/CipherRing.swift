import DockMagicKit
import SwiftUI

struct CipherRing: DockWidget {
    let id = "cipher-ring"
    let name = "Cipher Ring"
    let symbol = "dial.high"
    var handlesGlyphTier: Bool { true }
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        PopupSizing(preferred: CGSize(width: 586,height: 366), min: CGSize(width: 502,height: 328), max: CGSize(width: 720,height: 580))
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["URL","HTML","Hex"] }
    func tile(_ c: TileContext) -> some View { RingTile(c:c) }
    func popup(_ c: PopupContext) -> some View { Panel(c:c) }
}

private let gold = Color(red:0.94,green:0.79,blue:0.48)
private let pale = Color(red:1,green:0.95,blue:0.78)
private let bronze = Color(red:0.47,green:0.28,blue:0.09)
private let ink = Color(red:0.025,green:0.095,blue:0.076)
private let brass = LinearGradient(colors:[bronze,pale,gold,bronze,gold,pale,bronze],startPoint:.topLeading,endPoint:.bottomTrailing)

private struct Leather: View {
    var body: some View {
        LinearGradient(colors:[Color(red:0.09,green:0.26,blue:0.20), ink], startPoint:.topLeading,endPoint:.bottomTrailing)
            .overlay {
                Canvas { ctx,size in
                    var path = Path()
                    var seed: UInt64 = 243
                    func random() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1
                        return CGFloat(seed >> 48)/65536
                    }
                    for _ in 0..<Int(size.width*size.height/6) {
                        let x = random()*size.width, y = random()*size.height
                        path.move(to: CGPoint(x:x,y:y))
                        path.addLine(to: CGPoint(x:x+random()*2,y:y+random()*2-1))
                    }
                    ctx.stroke(path,with:.color(.black.opacity(0.22)),lineWidth:0.8)
                    ctx.translateBy(x:0,y:0.8)
                    ctx.stroke(path,with:.color(.white.opacity(0.065)),lineWidth:0.6)
                }.drawingGroup()
            }
    }
}

private struct Wheel: View {
    let d: CGFloat
    let turn: Int
    @Environment(\.accessibilityReduceMotion) var reduce
    var large: Bool { d >= 96 }
    var body: some View {
        ZStack {
            Circle().fill(brass).shadow(color:.black.opacity(0.65),radius:2,y:2)
            Circle().fill(ink).padding(d*0.045)
            Canvas { ctx,_ in
                ctx.translateBy(x:d/2,y:d/2)
                let alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
                let count = large ? 26 : (d > 28 ? 24 : 12)
                for i in 0..<count {
                    if large {
                        ctx.draw(Text(String(alphabet[i])).font(.system(size:d*0.093,weight:.bold,design:.serif)).foregroundColor(pale),at:CGPoint(x:0,y:-d*0.378))
                    } else {
                        ctx.fill(Path(CGRect(x:-d*0.02,y:-d*0.43,width:d*0.04,height:d*(i%3 == 0 ? 0.13 : 0.07))),with:.color(gold))
                    }
                    ctx.rotate(by:.degrees(360/Double(count)))
                }
            }.rotationEffect(.degrees(Double(turn)*103))
            Circle().fill(brass).padding(d*0.205)
            Circle().fill(ink).padding(d*0.232)
            Canvas { ctx,_ in
                ctx.translateBy(x:d/2,y:d/2)
                for i in 0..<8 {
                    let r = d*(i%2 == 0 ? 0.25 : 0.16)
                    for sign in [-1.0,1.0] {
                        var p = Path()
                        p.move(to:.zero)
                        p.addLine(to:CGPoint(x:sign*d*0.055,y:-d*0.055))
                        p.addLine(to:CGPoint(x:0,y:-r))
                        p.closeSubpath()
                        ctx.fill(p,with:.color(sign > 0 ? pale : bronze))
                    }
                    ctx.rotate(by:.degrees(45))
                }
            }.rotationEffect(.degrees(Double(turn)*(-137)))
            Circle().fill(brass).frame(width:d*0.105,height:d*0.105)
        }.frame(width:d,height:d).animation(reduce ? nil : .easeInOut(duration:0.62),value:turn)
        .accessibilityHidden(true)
    }
}

private struct RingTile: View {
    let c: TileContext
    @ObservedObject var m = RingModel.shared
    var body: some View {
        let w = c.size.width, h = c.size.height
        let mode = c.isPreview ? Format(rawValue:c.previewExample ?? "") ?? .base : m.mode
        let row = c.edge == .bottom && w >= h*1.55
        let tiny = w < 46 || h < 30 && !row
        let shape = RoundedRectangle(cornerRadius:min(13,h*0.22))
        ZStack {
            Leather().clipShape(shape)
            shape.strokeBorder(c.isPopupOpen ? pale : gold.opacity(0.68),lineWidth:c.isPopupOpen ? 2 : 1)
            if tiny {
                Wheel(d:min(w,h)-6,turn:m.turn)
            } else {
                let font = row ? min(h*0.31,w*0.14) : min(h*0.32,w*0.21)
                let label = Text(mode.rawValue).font(.system(size:max(10,font),weight:.bold,design:w < 80 ? .rounded : .serif)).foregroundStyle(pale).lineLimit(1)
                if row {
                    HStack(spacing:w*0.04) {
                        Wheel(d:min(h-8,w*0.32,max(10,w-14-max(10,font)*3.35)),turn:m.turn)
                        label
                    }
                } else {
                    VStack(spacing:0) {
                        Wheel(d:h < 40 ? h*0.36 : h*0.49,turn:m.turn)
                        label
                    }
                }
            }
        }.padding(1.5).brightness(c.isPressed ? -0.12 : c.isHovered ? 0.10 : 0)
        .scaleEffect(c.isPressed ? 0.93 : 1).tileValue(mode.rawValue)
    }
}

private struct Panel: View {
    let c: PopupContext
    @ObservedObject var m = RingModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @FocusState var focused: Bool
    @State private var scrambled: String?
    @State private var copied = false
    var mode: Format { c.isPreview ? Format(rawValue:c.previewExample ?? "") ?? .base : m.mode }
    var reverse: Bool { c.isPreview ? c.previewState == .failed : m.decode }
    var source: String {
        guard c.isPreview else { return m.input }
        switch c.previewState {
        case .empty,.loading: return ""
        case .failed: return "VGhl!?"
        default: return "Meet at dusk & bring the map."
        }
    }
    var body: some View {
        let input = source
        let result = Result { try mode.convert(input,decode:reverse) }
        let output = (try? result.get()) ?? ""
        let loading = c.isPreview && c.previewState == .loading
        VStack(spacing:14) {
            HStack(spacing:18) {
                Wheel(d:108,turn:m.turn)
                VStack(spacing:14) {
                    HStack {
                        Text("Cipher Ring").font(.system(size:26,weight:.bold,design:.serif)).foregroundStyle(pale)
                        Spacer()
                        HStack(spacing:0) {
                            choice("Encode",!reverse) { m.select(mode,false) }
                            choice("Decode",reverse) { m.select(mode,true) }
                        }.background(ink,in:Capsule()).clipShape(Capsule())
                    }
                    HStack(spacing:6) {
                        ForEach(Format.allCases,id:\.self) { f in
                            choice(f.rawValue,mode == f,expand:true) { m.select(f,reverse) }
                        }
                    }
                }
            }
            HStack(spacing:8) {
                well(reverse ? mode.rawValue : "Plain text",count:input.utf8.count) {
                    ZStack(alignment:.topLeading) {
                        TextEditor(text:c.isPreview ? .constant(input) : $m.input)
                            .scrollContentBackground(.hidden).focused($focused)
                            .autocorrectionDisabled().focusEffectDisabled()
                        if input.isEmpty {
                            Text(loading ? "Preparing editor" : "Paste or type here")
                                .foregroundStyle(pale.opacity(0.65)).padding(.horizontal,5).allowsHitTesting(false)
                        }
                    }
                }
                Button {
                    if !output.isEmpty { m.input = output }
                    m.select(mode,!reverse)
                } label: {
                    VStack(spacing:4) {
                        Image(systemName:"arrow.left.arrow.right").font(.system(size:16,weight:.bold))
                            .frame(width:32,height:32).foregroundStyle(ink).background(brass,in:Circle())
                        Text("Swap").font(.system(size:11,weight:.semibold))
                    }
                }.disabled(!input.isEmpty && output.isEmpty)
                well(reverse ? "Plain text" : mode.rawValue,count:output.utf8.count) {
                    if case .failure(let error) = result {
                        ScrollView {
                            VStack(alignment:.leading,spacing:6) {
                                Label("Cannot decode",systemImage:"exclamationmark.triangle.fill").font(.headline)
                                Text((error as? Format.Issue)?.message ?? "Check your input.").font(.body)
                            }.frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(Color(red:1,green:0.68,blue:0.51))
                        }
                    } else {
                        ScrollView {
                            Text(verbatim:output.isEmpty ? "Result appears here" : scrambled ?? output)
                                .frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                                .opacity(output.isEmpty ? 0.65 : 1)
                        }
                    }
                }
            }
            HStack {
                Button { m.input = ""; focused = true } label: {
                    Label("Clear",systemImage:"xmark.circle").padding(5)
                }.disabled(input.isEmpty)
                Spacer()
                Button {
                    Task { do { try await DM.copy(output); copied = true } catch { copied = false } }
                } label: {
                    Label(copied ? "Copied" : "Copy result",systemImage:copied ? "checkmark" : "doc.on.doc")
                        .fontWeight(.bold).foregroundStyle(ink).frame(width:132,height:32)
                        .background(LinearGradient(colors:[pale,gold],startPoint:.top,endPoint:.bottom),in:RoundedRectangle(cornerRadius:8))
                }.disabled(output.isEmpty).opacity(output.isEmpty ? 0.72 : 1)
            }
        }.buttonStyle(.plain).foregroundStyle(gold).padding(20)
        .background(Leather())
        .overlay(RoundedRectangle(cornerRadius:13).inset(by:6).stroke(gold.opacity(0.48),style:StrokeStyle(lineWidth:1,dash:[4,3])).allowsHitTesting(false))
        .onAppear { focused = !c.isPreview }
        .task(id:copied) {
            guard copied else { return }
            try? await Task.sleep(for:.seconds(1.3))
            if !Task.isCancelled { copied = false }
        }
        .task(id:output) {
            copied = false
            scrambled = nil
            guard !reduce, !c.isPreview, !output.isEmpty, output.utf8.count < 4096 else { return }
            let chars = Array(output.prefix(48))
            for step in 0..<5 {
                if Task.isCancelled { return }
                let fixed = step * chars.count / 5
                scrambled = String(chars.prefix(fixed)) + String(chars.dropFirst(fixed).shuffled()) + String(output.dropFirst(chars.count))
                try? await Task.sleep(for:.milliseconds(52))
            }
            if !Task.isCancelled { scrambled = nil }
        }
    }

    func choice(_ title:String,_ selected:Bool,expand:Bool = false,action:@escaping ()->Void) -> some View {
        Button(action:action) {
            Text(title).font(.system(size:13,weight:.semibold)).padding(.horizontal,expand ? 0 : 12)
                .frame(maxWidth:expand ? .infinity : nil).frame(height:31)
                .foregroundStyle(selected ? ink : pale)
                .background(selected ? gold : ink.opacity(0.5))
                .clipShape(RoundedRectangle(cornerRadius:expand ? 7 : 0))
                .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(gold.opacity(expand ? 0.45 : 0)))
        }.accessibilityAddTraits(selected ? .isSelected : [])
    }

    func well<V:View>(_ label:String,count:Int,@ViewBuilder contents:()->V) -> some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(label).font(.system(size:13,weight:.bold))
                Spacer()
                Text("\(count) \(count == 1 ? "byte" : "bytes")").font(.system(size:11)).monospacedDigit()
            }
            contents().font(.system(size:14,design:.monospaced)).foregroundStyle(pale)
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }.padding(12).background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:10))
        .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(gold.opacity(0.42)))
    }
}
