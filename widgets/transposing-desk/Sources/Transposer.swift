import DockMagicKit
import SwiftUI
import Combine

final class Book: ObservableObject {
    static let shared = Book()
    @Published var desk = Desk() { didSet { score = desk.render(); Task {await save()} } }
    @Published var score = Score()
    @Published var ready = false
    @Published var issue = ""
    var writing = false
    init() { Task { await load() } }
    @MainActor func load() async {
        issue = ""
        do {
            if let raw = try await DM.storageGet("desk") {
                guard let value = Desk.restore(raw) else {issue = "Cannot read saved music"; return}
                desk = value
            }
            ready = true
        } catch {issue = "Cannot open saved music"}
    }
    @MainActor func save() async {
        guard ready, !writing else {return}
        writing = true
        defer {writing = false}
        while true {
            let value = desk
            guard let raw = value.saved(), raw.utf8.count < 490000 else {issue = "Too long to save. Copy your line."; return}
            do {try await DM.storageSet("desk",raw); issue = ""}
            catch {issue = "Changes unsaved"}
            if value == desk {return}
        }
    }
}
private let ink = Color(red:0.16,green:0.105,blue:0.07)
private let wine = Color(red:0.52,green:0.10,blue:0.08)
private let cream = Color(red:1,green:0.966,blue:0.85)
private let gold = Color(red:0.73,green:0.48,blue:0.19)
private struct Paper:View {
    var body:some View {
        RoundedRectangle(cornerRadius:6).fill(LinearGradient(colors:[gold.opacity(0.68),cream,Color(red:0.96,green:0.88,blue:0.71),cream],startPoint:.topLeading,endPoint:.bottomTrailing))
            .background(cream,in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ink.opacity(0.32)))
            .overlay(alignment:.bottom){ Capsule().fill(ink.opacity(0.32)).frame(height:1).padding(.horizontal,5).padding(.bottom,2) }
    }
}
private struct Brass:View {
    var body:some View {
        RoundedRectangle(cornerRadius:4).fill(LinearGradient(colors:[gold,cream,gold,Color(red:0.99,green:0.8,blue:0.4)],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(ink.opacity(0.65)))
            .overlay(RoundedRectangle(cornerRadius:4).inset(by:1).strokeBorder(cream.opacity(0.65)))
            .shadow(color:ink.opacity(0.46),radius:0.6,y:1)
    }
}
private struct Staff: View {
    let tones: [Tone]
    let desk: Desk
    var large = false
    var preview = false
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var progress = 1.0

    var body: some View {
        Engraving(tones: tones, fifths: desk.destination, large: large,
                  progress: reduced || preview ? 1 : progress)
            .task(id: desk) {
                guard !preview, !reduced, !tones.isEmpty, desk.part != .flute else {
                    progress = 1
                    return
                }
                progress = 0
                try? await Task.sleep(for: .milliseconds(65))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: 0.52)) { progress = 1 }
            }
    }
}

private struct Engraving: View, Animatable {
    let tones: [Tone]
    let fifths: Int
    let large: Bool
    var progress: Double
    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    // The spiral wraps the second line from the bottom (G4).
    func clef(_ context: inout GraphicsContext, at point: CGPoint, unit: CGFloat) {
        var c = context
        c.translateBy(x:point.x,y:point.y)
        c.scaleBy(x:unit,y:unit)
        var p = Path()
        p.move(to:CGPoint(x:-0.18,y:0.63))
        p.addCurve(to:CGPoint(x:0.96,y:0.14),control1:CGPoint(x:-1.4,y:-0.16),control2:CGPoint(x:0.7,y:-1.7))
        p.addCurve(to:CGPoint(x:-1.24,y:-0.29),control1:CGPoint(x:1.24,y:1.74),control2:CGPoint(x:-1.27,y:1.46))
        p.addCurve(to:CGPoint(x:0.31,y:-4.37),control1:CGPoint(x:-1.32,y:-1.95),control2:CGPoint(x:1.39,y:-2.31))
        p.addCurve(to:CGPoint(x:-0.29,y:-2.64),control1:CGPoint(x:-0.16,y:-4.07),control2:CGPoint(x:-0.44,y:-3.55))
        p.addLine(to:CGPoint(x:0.39,y:1.68))
        p.addCurve(to:CGPoint(x:-0.82,y:1.82),control1:CGPoint(x:0.57,y:2.84),control2:CGPoint(x:-0.84,y:2.79))
        p.addLine(to:CGPoint(x:-0.69,y:1.76))
        p.addCurve(to:CGPoint(x:0.23,y:1.68),control1:CGPoint(x:-0.74,y:2.62),control2:CGPoint(x:0.4,y:2.68))
        p.addLine(to:CGPoint(x:-0.45,y:-2.62))
        p.addCurve(to:CGPoint(x:0.27,y:-3.99),control1:CGPoint(x:-0.61,y:-3.36),control2:CGPoint(x:-0.09,y:-3.98))
        p.addCurve(to:CGPoint(x:-1.08,y:-0.02),control1:CGPoint(x:1.04,y:-2.74),control2:CGPoint(x:-1.53,y:-2.01))
        p.addCurve(to:CGPoint(x:0.73,y:0.25),control1:CGPoint(x:-0.82,y:1.36),control2:CGPoint(x:0.96,y:1.18))
        p.addCurve(to:CGPoint(x:-0.18,y:0.63),control1:CGPoint(x:0.61,y:-0.68),control2:CGPoint(x:-0.83,y:-0.22))
        p.closeSubpath()
        c.fill(p,with:.color(ink),style:FillStyle(eoFill:true))
        c.fill(Path(ellipseIn:CGRect(x:-0.83,y:1.46,width:0.59,height:0.59)),with:.color(ink))
    }

    var body: some View {
        Canvas { context, size in
            let w = size.width, h = size.height
            let signature = Treble.signature(fifths)
            let unit: CGFloat = min(large ? 11 : 6.5, h/7.8, w/(8 + CGFloat(signature.count)*1.25))
            guard unit > 0 else { return }
            let start = unit*(3.7 + CGFloat(signature.count)*1.18)
            let capacity = max(1,Int((w-start-4)/(large ? 44 : 3.05*unit)))
            let overflow = large && tones.count > capacity
            let end = overflow ? w-85 : w
            let count = min(tones.count,overflow ? max(1,capacity-2) : capacity)
            if overflow {
                let label = Text("+\(tones.count-count) notes").font(.system(size:12,weight:.medium)).foregroundColor(ink)
                context.draw(label,at:CGPoint(x:w,y:h/2),anchor:.trailing)
            }
            let shown = tones.prefix(count)
            var low = -1.6, high = 13.6
            for t in shown {
                low = min(low,Double(min(t.step,t.sourceStep))-2)
                high = max(high,Double(max(t.step,t.sourceStep))+2)
            }
            let gap: CGFloat = min(unit,2*h/CGFloat(high-low))
            let center: CGFloat = h/2 + CGFloat((high+low)/2-6)*gap/2
            func y(_ step:Double) -> CGFloat { Treble.y(step,middle:center,gap:gap) }
            func rule(_ a:CGFloat,_ b:CGFloat,_ x:CGFloat,_ z:CGFloat,_ thickness:CGFloat) {
                var path = Path()
                path.move(to:CGPoint(x:a,y:b))
                path.addLine(to:CGPoint(x:x,y:z))
                context.stroke(path,with:.color(ink.opacity(0.82)),lineWidth:thickness)
            }
            func bar(_ x:CGFloat,_ n:Int) {
                for j in 0..<min(2,n) {
                    let bx = x+CGFloat(j)*gap*0.38
                    rule(bx,y(2),bx,y(10),max(0.8,gap*0.14))
                }
            }
            func symbol(_ mark:String,_ x:CGFloat,_ py:CGFloat) {
                let flat = mark.contains("♭")
                let text = Text(mark).font(.system(size:gap*2.6,weight:.medium)).foregroundColor(ink)
                context.draw(text,at:CGPoint(x:x,y:py-(flat ? gap*0.42:0)))
            }
            for step in [2,4,6,8,10] {
                let py = y(Double(step))
                rule(1,py,end-1,py,max(0.5,gap*0.09))
            }
            bar(1,1)
            clef(&context,at:CGPoint(x:1.85*gap,y:y(4)),unit:gap)
            for (i,step) in signature.enumerated() {
                symbol(fifths > 0 ? "♯":"♭",gap*(3.9+1.18*CGFloat(i)),y(Double(step)))
            }
            if shown.isEmpty {
                context.fill(Path(CGRect(x:(start+w)/2-gap*0.85,y:y(8),width:gap*1.7,height:gap*0.58)),with:.color(ink))
            }
            let slot = (end-start-4)/CGFloat(max(1,count))
            for (i,t) in shown.enumerated() {
                let left = start + CGFloat(i)*slot
                if t.barsBefore > 0 { bar(left,t.barsBefore) }
                let x = left + slot*0.56 + (t.mark.isEmpty ? 0 : gap*0.45)
                let py = y(t.position(progress))
                let color = i == 0 ? wine : ink
                func head(_ cy:CGFloat,_ fill:Color) {
                    var c = context
                    c.translateBy(x:x,y:cy)
                    c.rotate(by:.degrees(-22))
                    c.fill(Path(ellipseIn:CGRect(x:-gap*0.68,y:-gap*0.47,width:gap*1.36,height:gap*0.94)),with:.color(fill))
                }
                if progress < 1 {
                    head(y(Double(t.sourceStep)),ink.opacity(0.32*min(1,(1-progress)*5)))
                }
                for line in Treble.ledgers(t.step) {
                    let ly = y(Double(line))
                    rule(x-gap,ly,x+gap,ly,max(0.7,gap*0.13))
                }
                if !t.mark.isEmpty {symbol(t.mark,x-gap*(t.mark.count>1 ? 2.05:1.52),py)}
                let up = t.position(progress) < 6
                let stem = gap*2.9
                let width = max(0.65,gap*0.14)
                context.fill(Path(CGRect(x:x+(up ? 0.59:-0.59)*gap-width/2,y:up ? py-stem:py,width:width,height:stem)),with:.color(color))
                head(py,color)
            }
            if let last = shown.last, last.barsAfter > 0 { bar(end-gap*0.6-1,last.barsAfter) }
            else { bar(end-1,1) }
        }
    }
}
private func sample(_ state:PreviewState?, _ example:String?) -> Desk {
    if example == "Reverse" {
        return Desk(line:"D4 G4 | D5 B5 F6",part:.tenor,reverse:true)
    }
    return Desk(line:state == .empty || state == .loading || state == .failed ? "" : "C4 E4 G4 B♭4 | A4 G4 F4 D4")
}
struct Transposer:DockWidget {
    let id = "transposer"
    let name = "Transposer"
    let symbol = "music.note"
    var handlesGlyphTier:Bool {true}
    var tileWidth:TileWidth {.extraWide}
    var tileChrome:TileChrome {.fullBleed}
    var previewExamples:[String] {["Reverse"]}
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let size = CGSize(width:510,height:468)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    func tile(_ c:TileContext)->some View { Leaf(c:c) }
    func popup(_ c:PopupContext)->some View { Page(c:c) }
}
private struct Leaf:View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    var body:some View {
        let d = c.isPreview ? sample(c.previewState,c.previewExample):book.desk
        let s = c.isPreview ? d.render():book.score
        let wide = c.edge == .bottom
        let h = c.size.height
        let label = c.isPreview ? (c.previewState == .failed ? "Retry":c.previewState == .loading ? "Loading":"") : (!book.ready ? (book.issue.isEmpty ? "Loading":"Retry") : "")
        let pair = s.tones.first.map{$0.source+"→"+$0.target} ?? (label.isEmpty ? (s.error.isEmpty ? (h < 40 ? "Enter":d.chords ? "Enter chords":"Enter notes"):"Check line"):label)
        let full = c.tier == .full
        let size = min(34,h*(full ? 0.34:0.49))
        HStack(spacing:3) {
            if wide && full {
                VStack(spacing:2) {
                if h > 84 {Text(d.reverse ? "Written → Concert":"Concert → Written").font(.system(size:13,weight:.bold,design:.serif))}
                Staff(tones:s.tones,desk:d,preview:c.isPreview).frame(width:c.size.width*0.43)
                }
            }
            VStack(spacing:0) {
                let small = c.size.width < 60 || wide && c.size.width < 125
                let narrow = c.size.width < 40
                Text(small || !wide || (d.part.rawValue.count > 10 && c.size.width < 220) ? d.part.short:d.part.rawValue)
                    .font(.system(size:min(wide ? 15:13,max(10,h*0.19)),weight:.bold,design:.serif))
                    .fixedSize().scaleEffect(x:narrow ? 0.56:small ? 0.78:0.94,y:1)
                    .frame(minWidth:0,maxWidth:.infinity).padding(.vertical,h>50 ? 2:0).background(Brass())
                if !wide && full {Staff(tones:s.tones,desk:d,preview:c.isPreview)}
                HStack(spacing:1) {
                    
                    Text(pair).font(.system(size:s.tones.isEmpty ? min(14,max(10,size)):max(11,size),weight:.bold,design:.serif)).minimumScaleFactor(0.6).foregroundStyle(wine)
                }.frame(maxHeight:wide ? .infinity:nil)
            }
        }.lineLimit(1).foregroundStyle(ink).padding(.horizontal,c.size.width < 40 ? 2:4).padding(.vertical,full ? 4:h < 26 ? 0:1)
        .frame(width:c.size.width,height:h).background(Paper())
        .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(c.isPopupOpen ? wine:c.isHovered ? gold:.clear,lineWidth:2))
        .scaleEffect(c.isPressed ? 0.93:1)
        .tileValue(d.part.rawValue+" "+pair)
    }
}
private struct Press:ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.padding(.horizontal,10).frame(height:29)
            .foregroundStyle(primary ? cream:ink)
            .background(RoundedRectangle(cornerRadius:5).fill(primary ? wine:gold.opacity(0.19)))
            .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink.opacity(0.36)))
            .opacity(configuration.isPressed ? 0.55:1)
    }
}
private struct Page:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    @State private var clearing = false
    @State private var copied = false
    var body:some View {
        let d = c.isPreview ? sample(c.previewState,c.previewExample):book.desk
        let s = c.isPreview ? d.render():book.score
        let ready = c.isPreview ? c.previewState != .loading && c.previewState != .failed:book.ready
        let issue = c.isPreview ? (c.previewState == .failed ? "Cannot open saved music":""):book.issue
        VStack(spacing:12) {
            HStack {
                Text("Transposer").font(.system(size:31,weight:.bold,design:.serif))
                Spacer()
                HStack {Text("•"); Spacer();Text(d.part.rawValue); Image(systemName:"chevron.down").font(.caption); Spacer();Text("•")}
                    .padding(.horizontal,9).frame(width:202,height:35).background(Brass())
                    .overlay {
                        Menu {
                            ForEach(Part.allCases,id:\.self){p in Button(p.rawValue){book.desk.part=p}}
                        } label:{Text("Instrument").frame(width:200,height:34)}
                        .menuStyle(.borderlessButton).opacity(0.011).disabled(!ready)
                    }
            }
            Rectangle().frame(height:1)
            HStack {
                Button(d.reverse ? "Written → Concert":"Concert → Written"){book.desk.reverse.toggle()}.buttonStyle(Press(primary:true))
                Spacer()
                ForEach([false,true],id:\.self){chord in
                    Button(chord ? "Chords":"Notes"){book.desk.chords=chord}.buttonStyle(Press(primary:chord == d.chords))
                }
            }.disabled(!ready)
            HStack {
                Text("Source key")
                Menu {
                    ForEach(-7...7,id:\.self){ n in Button(d.key(n)){book.desk.fifths=n} }
                } label:{
                    HStack{Text(d.key(d.fifths)); Image(systemName:"chevron.down").font(.caption)}.padding(6).background(gold.opacity(0.2),in:RoundedRectangle(cornerRadius:4))
                }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                Button(d.minor ? "Use major":"Use minor"){book.desk.minor.toggle()}
                Spacer()
                if clearing {
                    Button("Clear line"){book.desk.line="";clearing=false}.buttonStyle(Press(primary:true))
                    Button("Keep"){clearing=false}
                } else if !d.line.isEmpty {Button("Clear"){clearing=true}}
            }.font(.system(size:13,weight:.semibold,design:.serif)).disabled(!ready)
            TextField(ready ? (d.chords ? "Enter chord symbols":"Enter notes"):"",text:c.isPreview ? .constant(d.line):$book.desk.line)
                .textFieldStyle(.plain).font(.system(size:19,design:.serif)).padding(10)
                .background(cream,in:RoundedRectangle(cornerRadius:5)).overlay(RoundedRectangle(cornerRadius:5).strokeBorder(gold)).disabled(!ready)
            HStack {
                Text(d.chords ? "Separate chords with spaces · / for bass":"Notes A–G · Optional octave −1 to 9")
                Spacer()
                Text(d.part.interval.3 + (d.part == .flute ? "":d.reverse ? " down":" up")).foregroundStyle(wine)
            }.font(.system(size:12,weight:.medium))
            HStack(spacing:16) {
                Staff(tones:s.tones,desk:d,large:true,preview:c.isPreview)
                if s.tones.isEmpty {
                    Text(!issue.isEmpty ? "Music unavailable" : !ready ? "Opening music…" : !s.error.isEmpty ? "Check your line" : d.chords ? "Enter chords" : "Enter notes")
                        .italic().foregroundStyle(wine).fixedSize()
                }
            }
            HStack {
                Text(d.reverse ? "Concert":"Written").italic()
                Text(d.key(d.destination)).foregroundStyle(wine)
                Spacer()
                Text(d.signature)
            }.font(.system(size:17,weight:.bold,design:.serif))
            Rectangle().frame(height:1)
            HStack {
                if !issue.isEmpty {
                    Text(issue).font(.system(size:12))
                    Spacer()
                    Button("Retry"){Task{if book.ready {await book.save()} else {await book.load()}}}
                } else if !ready {Text("Reading your saved line…");Spacer()}
                else if s.output.isEmpty {
                    Text(s.error.isEmpty ? "Your transposed line will appear here.":s.error).foregroundStyle(wine)
                    Spacer()
                } else {
                    ScrollView(.horizontal){Text(s.output).font(.system(size:21,weight:.bold,design:.serif)).textSelection(.enabled).fixedSize()}
                }
                if !s.output.isEmpty {
                    Button(copied ? "Copied":"Copy"){Task{do{try await DM.copy(s.output);copied=true}catch{copied=false}}}.buttonStyle(Press(primary:true))
                }
            }.frame(height:34)
        }.font(.system(size:15,weight:.semibold,design:.serif)).buttonStyle(Press()).foregroundStyle(ink).tint(wine).environment(\.colorScheme,.light)
        .padding(23).background(Paper().overlay(RoundedRectangle(cornerRadius:5).inset(by:8).strokeBorder(gold)))
        .onChange(of:book.desk){_,_ in copied=false;clearing=false}
    }
}
