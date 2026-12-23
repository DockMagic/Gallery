import DockMagicKit
import SwiftUI

let red = Color(red:0.78,green:0.10,blue:0.14)
let ink = Color(red:0.12,green:0.19,blue:0.29)
let green = Color(red:0.02,green:0.41,blue:0.25)
let grey = Color(white:0.39)
struct SigFigs: DockWidget {
    let id = "sig-figs"
    let name = "Sig Figs"
    let symbol = "doc.text"
    var handlesGlyphTier: Bool {true}
    var tileChrome: TileChrome {.fullBleed}
    var tileWidth: TileWidth {.extraWide}
    var popupSizing: PopupSizing {
        let size = CGSize(width:520,height:558)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] {[.empty,.loading,.failed]}
    var previewExamples:[String] {["Sum","Product","Practice","Ambiguous","Clarify"]}
    func tile(_ c:TileContext)->some View { ExamTile(c:c) }
    func popup(_ c:PopupContext)->some View { PaperView(c:c) }
}
func samplePage(_ example:String?) -> Sheet {
    if example == "Product" { return Sheet(input:"50. × 20.") }
    if example == "Clarify" { return Sheet(input:"1200 + 1.5") }
    return Sheet(input:example == "Sum" ? "12.11 + 18.0 + 1.013" : example == "Ambiguous" ? "1200" : "0.04050", quiz:example == "Practice",order:Sheet.round.reversed())
}
struct Paper: View {
    var large = false
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            let f = large ? 27 : min(h*0.21,16)
            ZStack {
                RoundedRectangle(cornerRadius:large ? 10:4).fill(Color(red:0.72,green:0.64,blue:0.52))
                Path { p in
                    p.move(to:.zero); p.addLine(to:CGPoint(x:w-f,y:0)); p.addLine(to:CGPoint(x:w,y:f))
                    p.addLine(to:CGPoint(x:w,y:h-2)); p.addLine(to:CGPoint(x:0,y:h-2)); p.closeSubpath()
                }.fill(LinearGradient(colors:[Color(red:1,green:0.99,blue:0.94),Color(red:0.97,green:0.93,blue:0.83)],startPoint:.topLeading,endPoint:.bottomTrailing))
                Path { p in
                    for y in stride(from:large ? 24 : h/4,to:h-2,by:large ? 24 : h/4) {
                        p.move(to:CGPoint(x:0,y:y)); p.addLine(to:CGPoint(x:w,y:y))
                    }
                }.stroke(Color.blue.opacity(0.14),lineWidth:0.7)
                Rectangle().fill(red.opacity(0.36)).frame(width:1).position(x:large ? 23 : max(3,w*0.05),y:h/2)
                Path { p in
                    p.move(to:CGPoint(x:w-f,y:0)); p.addLine(to:CGPoint(x:w-f,y:f)); p.addLine(to:CGPoint(x:w,y:f)); p.closeSubpath()
                }.fill(LinearGradient(colors:[.white,Color(white:0.78)],startPoint:.bottomLeading,endPoint:.topTrailing)).shadow(color:.black.opacity(0.26),radius:1,y:1)
            }.clipShape(RoundedRectangle(cornerRadius:large ? 10:4))
        }
    }
}
struct Pen: Shape {
    let rule: Rule
    func path(in r:CGRect)->Path {
        var p = Path()
        let w = r.width,h = r.height
        if rule.counts {
            for i in 0...68 {
                let t = Double(i)*Double.pi/32 - 1.4
                let pt = CGPoint(x:w*(0.5+0.44*cos(t)-0.04*sin(t)),y:h*(0.5+0.44*sin(t)+0.02*cos(3*t)))
                if i == 0 {p.move(to:pt)} else {p.addLine(to:pt)}
            }
        } else if rule == .unsure {
            p.move(to:CGPoint(x:w*0.1,y:h*0.9)); p.addLine(to:CGPoint(x:w*0.9,y:h*0.85))
        } else if rule != .point && rule != .sign {
            p.move(to:CGPoint(x:0.1*w,y:h*0.86)); p.addLine(to:CGPoint(x:0.9*w,y:h*0.14))
        }
        return p
    }
}
struct Mark: View {
    let char:String
    let rule:Rule
    let size:CGFloat
    let delay:Double
    let preview:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var drawn = false
    var body:some View {
        Text(char).font(.system(size:size*0.65,weight:.bold,design:.serif))
            .foregroundStyle(rule.counts ? green : grey)
            .frame(width:size*0.89,height:size)
            .overlay {
                Pen(rule:rule).trim(from:0,to:drawn || reduce || preview ? 1:0)
                    .stroke(red,style:StrokeStyle(lineWidth:max(1.35,size*0.055),lineCap:.round,lineJoin:.round))
            }.onAppear {
                if !preview && !reduce { withAnimation(.linear(duration:0.15).delay(delay)){drawn = true} }
            }
    }
}
struct ExamTile:View {
    let c:TileContext
    @ObservedObject var book = Book.shared
    var body:some View {
        let page = c.isPreview ? (c.previewState == .empty ? Sheet() : samplePage(c.previewExample)) : book.page
        let w = c.size.width,h = c.size.height
        let side = c.edge != .bottom
        let tiny = h < 36
        let work = Work(page.input)
        let status = c.isPreview ? (c.previewState == .failed ? "Error" : c.previewState == .loading ? "Wait" : c.previewState == .empty ? "Start" : "") : book.failed ? "Error" : !book.ready ? "Wait" : page.input.isEmpty ? "Start" : ""
        
        ZStack {
            Paper()
            if status.isEmpty, let a = work.answer {
                let length = side ? w*0.84 : w*(h < 35 ? 0.39 : h < 44 ? 0.47 : 0.55)
                let fits = Double(a.rules.count)*13.35 <= length
                let start = fits ? 0 : (a.rules.firstIndex(where:{$0.counts}) ?? 0)
                let n = a.rules.count-start
                let room = length - (start > 0 ? 11 : 0)
                let show = (!side || h >= 54) && a.label.count < 5 && Double(n)*13.35 <= room
                let plain = !show && (!side || h >= 58) && a.label.count < 5
                let s = min(30,h*(side ? 0.33:0.47),room/(0.90*Double(max(1,n))))
                let layout = side ? AnyLayout(VStackLayout(spacing:0)) : AnyLayout(HStackLayout(spacing:3))
                layout {
                    if show {
                        HStack(spacing:0) {
                            if start > 0 { Text("…").font(.system(size:10,weight:.bold)) }
                            ForEach(Array(a.value.dropFirst(start).enumerated()),id:\.offset) { i,ch in
                                Mark(char:String(ch),rule:a.rules[start+i],size:s,delay:min(0.14,1.2/Double(max(1,n)))*Double(i),preview:c.isPreview)
                            }
                        }.id(page.input).frame(width:length)
                    } else if plain {
                        Text(a.value).font(.system(size:max(10,min(18,h*0.22)),weight:.medium,design:.monospaced))
                            .truncationMode(.middle).frame(width:length)
                    }
                    VStack(spacing:-1) {
                        Text(a.label).font(.system(size:min(38,h*((show || plain) && side ? 0.34 : tiny ? 0.46 : 0.50)),weight:.bold,design:.serif)).foregroundStyle(red)
                            .minimumScaleFactor(0.42)
                            .padding(.horizontal,show ? 0:3)
                            .overlay { if !show { CountRing(preview:c.isPreview).id(page.input) } }
                        Text(side && w < 46 ? "figs" : "Sig Figs").font(.system(size:max(10,min(15,h*0.21)),weight:.bold,design:.rounded)).minimumScaleFactor(0.82)
                    }.frame(maxWidth:.infinity)
                }.padding(.leading,w*0.065).padding(.trailing,w*0.045).padding(.bottom,1)
            } else {
                let word = status.isEmpty ? "Check" : status
                VStack(spacing:0) {
                    if h >= 38 || !side { Text("Sig Figs").font(.system(size:max(10,min(19,h*0.32)),weight:.bold,design:.serif)) }
                    Text(word).font(.system(size:max(10,min(15,h*0.27)),weight:.semibold)).foregroundStyle(red)
                        .overlay(alignment:.bottom){Rectangle().fill(red).frame(height:1.4).rotationEffect(.degrees(-5))}
                }.minimumScaleFactor(0.8).padding(.horizontal,3)
            }
        }.foregroundStyle(ink)
        .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(red.opacity(c.isPressed ? 1:c.isPopupOpen ? 0.9:c.isHovered ? 0.55:0),lineWidth:c.isPopupOpen ? 3:1.5))
        .brightness(c.isPressed ? -0.14 : 0)
        .padding(1)
    }
}
struct PaperView:View {
    let c:PopupContext
    @ObservedObject var book = Book.shared
    @State private var confirm = false
    var page:Sheet { c.isPreview ? (c.previewState == .empty ? Sheet() : samplePage(c.previewExample)) : book.page }
    func button(_ title:String,_ action:@escaping ()->Void)->some View {
        Button(action:action){
            Text(title).font(.system(size:14,weight:.bold,design:.serif)).foregroundStyle(red)
                .padding(.horizontal,12).frame(height:31)
                .background(RoundedRectangle(cornerRadius:5).fill(red.opacity(0.05)))
                .overlay(RoundedRectangle(cornerRadius:5).stroke(red,lineWidth:1.3))
        }.buttonStyle(.plain)
    }
    func field(_ hint:String,_ binding:Binding<String>)->some View {
        TextField("",text:binding,prompt:Text(hint).foregroundColor(grey))
            .textFieldStyle(.plain).font(.system(size:21,weight:.medium,design:.monospaced))
            .padding(8).background(Color.white.opacity(0.52))
            .overlay(alignment:.bottom){Rectangle().fill(ink).frame(height:1.5)}
            .tint(red)
    }
    func digits(_ a:Reading,_ start:Int, column:Bool = false)->some View {
        HStack(spacing:0) {
            ForEach(Array(a.value.enumerated()),id:\.offset) { i,ch in
                let r = a.rules[i]
                VStack(spacing:column ? 1:6){
                    Mark(char:String(ch),rule:r,size:column ? 36:44,delay:min(0.14,1.2/Double(max(1,a.rules.count+start)))*Double(start+i),preview:c.isPreview)
                    Text(r == .unsure ? "Ambiguous\nzero?" : r.rawValue).multilineTextAlignment(.center).font(.system(size:11,weight:.semibold))
                        .foregroundStyle(r == .unsure ? red : r.counts ? green : grey).frame(height:32)
                }.frame(width:r == .point ? 35:66)
            }
        }
    }
    func column(_ w:Work)->some View {
        let rows = w.terms + [w.answer].compactMap{$0}
        let before = rows.map{$0.digits.count-$0.places}.max() ?? 0
        let after = rows.map{$0.places}.max() ?? 0
        let width = CGFloat(before+after)*66 + (rows.contains{$0.value.contains(".")} ? 35:0) + 36
        return VStack(alignment:.leading,spacing:5) {
            if width > 450 {Text("Scroll across for all digits →").font(.caption).foregroundStyle(grey)}
            ScrollView(.horizontal) {
                VStack(alignment:.leading,spacing:7) {
                    ForEach(rows.indices,id:\.self) { i in
                        let row = rows[i]
                        let result = i == w.terms.count
                        if result { Rectangle().fill(red).frame(width:width,height:2) }
                        HStack(alignment:.top,spacing:0) {
                            Text(result ? "=" : i == 0 ? "" : w.product ? "×" : "+")
                                .font(.system(size:24,weight:.bold)).foregroundStyle(red).frame(width:34,height:36)
                            digits(row,rows.prefix(i).reduce(0){$0+$1.rules.count},column:true)
                                .padding(.leading,CGFloat(before-row.digits.count+row.places)*66)
                        }
                    }
                    if let notation = w.scientific {
                        Text(notation).font(.system(size:21,weight:.bold,design:.serif)).foregroundStyle(red).padding(.leading,34)
                    }
                }.frame(width:width,alignment:.leading).padding(.bottom,6)
            }
        }
    }
    func review(_ w:Work)->some View {
        VStack(alignment:.leading,spacing:10) {
            if let a = w.answer {
                HStack {
                    Text("\(a.label) significant figure" + (a.label == "1" ? "" : "s")).font(.system(size:21,weight:.bold,design:.serif)).foregroundStyle(red)
                    Spacer()
                    Text(w.note).font(.system(size:13,weight:.medium))
                }
                if w.terms.count > 1 { column(w) }
                else {
                    ScrollView(.horizontal) { digits(a,0).padding(.vertical,5) }
                    Text(a.uncertain > 0 ? "Whole-number trailing zeros are ambiguous. A final decimal point makes them count." : "Green digits count. Grey leading zeros do not. Zeros between nonzero digits count, as do trailing zeros when a decimal point is shown.")
                        .lineSpacing(4)
                }
            } else {
                Text(w.issue).foregroundStyle(red).bold()
                if w.issue.hasPrefix("Ambiguous") { column(w) }
            }
        }.id(page.input+page.question)
    }
    var body:some View {
        let failed = c.isPreview ? c.previewState == .failed : book.failed
        let loading = c.isPreview ? c.previewState == .loading : !book.ready
        VStack(alignment:.leading,spacing:16) {
            HStack {
                Text("Sig Figs").font(.system(size:32,weight:.bold,design:.serif))
                Spacer()
                if !failed && !loading {
                    button(page.quiz ? "Back to paper":"Practice · 10 questions"){book.page.quiz.toggle();confirm = false}
                }
            }
            if failed || loading {
                Text(failed ? (book.ready ? "This paper hasn’t saved yet." : "Couldn’t read your paper. Your saved work is untouched.") : "Opening your paper…").foregroundStyle(red)
                if failed {button("Retry"){Task{await book.read()}}}
                guide
            } else if page.quiz {
                HStack {Text("Question \(page.index+1) of 10");Spacer();Text("Score  \(page.score) / 10").bold().foregroundStyle(red)}
                Text(page.question).font(.system(size:26,weight:.bold,design:.monospaced))
                if page.checked {
                    HStack {
                        Text((page.correct ? "Correct" : "Answer  "+page.key) + "   ·   You wrote "+page.guess).lineLimit(1).foregroundStyle(red).bold()
                        Spacer()
                        button(page.index == 9 ? "New round":"Next"){book.page.advance()}
                    }
                    ScrollView {review(Work(page.question)).frame(maxWidth:.infinity,alignment:.leading)}
                } else {
                    Text(page.key.contains("–") ? "How many significant figures? Enter 2–4 or “ambiguous”." : Work(page.question).terms.count == 1 ? "How many significant figures?" : "Write the rounded result, including significant zeros.")
                    HStack {
                        field("Your answer",$book.page.guess).onSubmit {book.page.advance()}
                        button("Mark"){book.page.advance()}.disabled(page.guess.trimmingCharacters(in:.whitespaces).isEmpty)
                    }
                }
            } else {
                HStack {
                    field("Number, sum or product",c.isPreview ? .constant(page.input) : $book.page.input).onChange(of:page.input){_,_ in confirm = false}
                    if !page.input.isEmpty {
                        button(confirm ? "Confirm clear":"Clear"){
                            if confirm {book.page.input = ""}
                            confirm.toggle()
                        }
                    }
                }
                if page.input.isEmpty || (c.isPreview && c.previewState == .empty) {guide}
                else {ScrollView { review(Work(page.input)).frame(maxWidth:.infinity,alignment:.leading) }.id(page.input)}
            }
            Spacer(minLength:0)
            Text("Addition uses decimal places    •    Multiplication uses significant figures")
                .font(.system(size:12,weight:.semibold,design:.serif)).foregroundStyle(ink)
        }.font(.system(size:16,design:.serif)).foregroundStyle(ink)
        .padding(.leading,36).padding(.trailing,22).padding(.vertical,22)
        .frame(width:520,height:558,alignment:.topLeading).background(Paper(large:true)).environment(\.colorScheme,.light)
    }
    var guide:some View {
        VStack(alignment:.leading,spacing:12){
            Text("Marking guide").font(.system(size:22,weight:.bold,design:.serif)).foregroundStyle(red)
            ForEach(["Nonzero digits and zeros between them count.","Leading zeros never count.","Trailing zeros count with a decimal point.","Whole-number trailing zeros are ambiguous."],id:\.self){line in
                HStack {Image(systemName:"checkmark").foregroundStyle(red);Text(line)}
            }
            Text("Use + for a sum or ×, x or * for a product.").italic()
        }.padding(.top,8)
    }
}


struct CountRing:View {
    let preview:Bool
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var done = false
    var body:some View {
        Pen(rule:.digit).trim(from:0,to:done || reduce || preview ? 1:0)
            .stroke(red,lineWidth:1.25)
            .onAppear { if !preview && !reduce {withAnimation(.linear(duration:0.18)){done = true}} }
    }
}
