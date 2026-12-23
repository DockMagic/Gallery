import DockMagicKit
import SwiftUI

struct Press: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13, weight:.semibold,design:.serif))
            .foregroundStyle(configuration.isPressed ? Ink.light : Ink.blue)
            .padding(.horizontal,12).frame(height:29)
            .background {
                let shape = RoundedRectangle(cornerRadius:4)
                shape.fill(configuration.isPressed ? Ink.blue : Ink.light)
                    .shadow(color:Ink.blue.opacity(0.22),radius:0.5,y:1)
                    .overlay { shape.strokeBorder(Ink.blue,lineWidth:1) }
            }
    }
}

struct Staff: View {
    var body: some View {
        Canvas { ctx,size in
            let step = size.height/7
            for i in 0..<5 {
                ctx.fill(Path(CGRect(x:0,y:step*CGFloat(i+1),width:size.width,height:0.8)),with:.color(Ink.blue.opacity(0.55)))
            }
            for j in 0..<2 {
                let x = size.width*0.5+CGFloat(j)*step*2.8-step*1.5
                let y = step*(j == 0 ? 5 : 4)
                let origin = CGPoint(x:x+step*0.6,y:y-step*3.45)
                ctx.fill(Path(ellipseIn:CGRect(x:x-step*0.72,y:y-step*0.5,width:step*1.5,height:step)),with:.color(Ink.red))
                ctx.fill(Path(CGRect(origin:origin,size:CGSize(width:1.5,height:step*3.5))),with:.color(Ink.red))
                if j == 0 {
                    var path = Path()
                    path.move(to:origin)
                    path.addLine(to:CGPoint(x:origin.x+step*2.8+1.5,y:origin.y-step))
                    ctx.stroke(path,with:.color(Ink.red),lineWidth:step*0.6)
                }
            }
        }.frame(height:32)
    }
}

struct ScorePopup: View {
    let c: PopupContext
    @ObservedObject var model = Manuscript.shared
    private struct Caret: Equatable {
        var position: Int?
        // Forward delete and replacements can leave the caret at the same offset.
        var revision = 0
    }
    @State private var caret = Caret()
    @State private var hovered: UUID?
    @State private var confirm = false
    @Environment(\.accessibilityReduceMotion) var reduced

    var body: some View {
        let sheet = c.isPreview ? Sheet.preview(c.previewState,c.previewExample) : model.sheet
        let p = sheet.passage
        let ready = sheet.status != .reading && sheet.status != .failed
        VStack(spacing:12) {
            HStack(spacing:14) {
                Text("Sentence Rhythm").font(.custom("Georgia-Bold",size:28)).fixedSize()
                Staff()
                if confirm {
                    Button("Keep") { confirm = false }.keyboardShortcut(.cancelAction)
                    Button("Clear passage") { confirm = false; hovered = nil; caret = Caret(); model.edit("") }
                } else if !p.text.isEmpty {
                    Button("Clear") { confirm = true }
                }
            }.frame(height:36)
            if ready {
                ZStack(alignment:.topLeading) {
                    if p.text.isEmpty {
                        Text("Type or paste a passage here…")
                            .font(.custom("Georgia-Italic",size:16)).foregroundStyle(Ink.blue.opacity(0.75)).padding(15)
                    }
                    PaperEditor(value:p.text, mark:hovered == nil && !c.isPreview ? nil : p.rows.first(where: highlights)?.range,
                                moveCaret: { position in
                        if !c.isPreview && caret.position != position { caret.position = position }
                    }) { text, position in
                        guard !c.isPreview else { return }
                        confirm = false
                        hovered = nil
                        model.edit(text)
                        caret.position = position
                        caret.revision &+= 1
                    }
                }
                .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
                .background(Ink.light.opacity(0.86))
                .overlay(alignment:.leading) { Rectangle().fill(Ink.red).frame(width:3) }
                .overlay { Rectangle().strokeBorder(Ink.blue.opacity(0.38),lineWidth:0.8).allowsHitTesting(false) }
                if sheet.status == .unsaved || sheet.status == .oversized {
                    HStack {
                        Text(sheet.status == .oversized ? "Too large to save. Copy the text before quitting." : "Changes are unsaved. Keep this window open.")
                        Spacer()
                        Button("Retry save") { model.write() }
                    }.foregroundStyle(Ink.red)
                }
                statistics(p)
                HStack(spacing:16) {
                    Text(p.rows.isEmpty ? "Piano roll" : p.rows.count == 1 ? "1 sentence" : "\(p.rows.count) sentences")
                        .font(.custom("Georgia-Bold",size:17))
                    Spacer()
                    key(.short,"Short 1–7")
                    key(.medium,"Medium 8–17")
                    key(.long,"Long 18+")
                }.frame(height:24)
            }
            if p.rows.isEmpty {
                blank(sheet.status,hasContent:!p.text.isEmpty)
                    .frame(maxHeight:ready ? 219 : .infinity)
            } else {
                roll(p).frame(height:219)
            }
            HStack(spacing:6) {
                if p.flagged > 0 {
                    Image(systemName:"flag.fill").foregroundStyle(Ink.red)
                    Text("\(p.flagged) sentences in similar runs").bold().foregroundStyle(Ink.red)
                } else if !p.rows.isEmpty { Text("No similar runs").bold() }
                Spacer(minLength:0)
                Text("A run is 3+ sentences within 3 words of each other.")
            }.font(.system(size:12)).lineLimit(1).minimumScaleFactor(0.85).frame(height:18)
        }
        .padding(20).frame(width:c.size.width,height:c.size.height)
        .foregroundStyle(Ink.blue)
        .buttonStyle(Press())
        .background {
            Stock().overlay { RoundedRectangle(cornerRadius:10).strokeBorder(Ink.blue.opacity(0.52),lineWidth:0.8).padding(7) }
        }.environment(\.colorScheme,.light)
    }

    func key(_ length: Length,_ label: String) -> some View {
        HStack(spacing:5) {
            RoundedRectangle(cornerRadius:1.5).fill(Ink.color(length)).frame(width:16,height:9)
            Text(label).font(.system(size:12,weight:.medium))
        }
    }

    func metric(_ title: String,_ value: String,_ detail: String) -> some View {
        VStack(spacing:2) {
            Text(title).font(.system(size:11,weight:.bold)).tracking(1.3)
            Text(value).font(.custom("Georgia-Bold",size:24)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
            Text(detail).font(.system(size:12))
        }.frame(maxWidth:.infinity)
    }
    func statistics(_ p: Passage) -> some View {
        HStack(spacing:0) {
            metric("AVERAGE",p.rows.isEmpty ? "—" : Passage.decimal(p.average),"words per sentence")
            Rectangle().opacity(0.32).frame(width:1,height:47)
            metric("LONGEST",p.rows.isEmpty ? "—" : String(p.longest),p.longest == 1 ? "word" : "words")
            Rectangle().opacity(0.32).frame(width:1,height:47)
            metric("FLESCH READING EASE",p.ease.map(Passage.decimal) ?? "—","Syllables are estimated")
        }.frame(height:80)
            .overlay(alignment:.top) { Rectangle().frame(height:1.5) }
            .overlay(alignment:.bottom) { Rectangle().frame(height:0.8) }
    }
    func blank(_ state: Status,hasContent: Bool) -> some View {
        ZStack {
            Keybed(keys:state == .ready ? 10 : 21,width:56)
            VStack(spacing:9) {
                Staff().frame(width:137)
                Text(state == .failed ? "Couldn’t read the passage" : state == .reading ? "Opening your passage" : hasContent ? "Waiting for words" : "Your first sentence starts the roll")
                    .font(.custom("Georgia-Bold",size:18))
                if state == .failed {
                    Text("Your saved text is untouched.")
                    Button("Try again") { Task { await model.load() } }
                } else if state == .ready {
                    Text("Each word adds length. Point at a bar to find its sentence.")
                }
            }.padding(17).background(Ink.paper)
                .overlay { Rectangle().strokeBorder(Ink.blue.opacity(0.4),lineWidth:1) }.padding(.leading,56)
        }.overlay { Rectangle().strokeBorder(Ink.blue,lineWidth:1) }
    }

    func highlights(_ row: Measure) -> Bool {
        hovered == row.id || (c.isPreview && c.previewExample == "Pointing at a bar" && row.index == 2)
    }

    private func rollRow(_ r: Measure, passage p: Passage, width: CGFloat, height: CGFloat, editing: Bool) -> some View {
        let i = r.index
        let selected = highlights(r)
        return HStack(spacing:0) {
            Text("\(i+1)").font(.system(size:11,weight:.bold,design:.serif)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.88).frame(width:38,height:height)
                .foregroundStyle(editing ? Ink.light : Ink.blue)
                .background(editing ? Ink.red : Ink.paper).padding(.trailing,56)
            if r.flagged {
                Image(systemName:"flag.fill").font(.system(size:12)).foregroundStyle(Ink.red).frame(width:26)
            } else { Color.clear.frame(width:26) }
            Note(row:r,width:(width-216)*RollScale.fraction(r,longest:p.longest),
                 height:min(19,height*0.62),preview:c.isPreview,selected:selected)
            Spacer(minLength:2)
            Text(r.words == 1 ? "1 word" : "\(r.words) words").lineLimit(1).minimumScaleFactor(0.72).font(.system(size:13,weight:.semibold,design:.serif)).monospacedDigit()
                .frame(width:84,height:height).background(selected ? Ink.blue : Ink.paper)
                .foregroundStyle(selected ? Ink.light : Ink.blue)
        }
        .frame(height:height)
        .background {
            Keybed(keys:1,width:56,offset:i,hasNext:i+1 < max(5,p.rows.count)).padding(.leading,38).background(Ink.paper)
                .overlay { if selected { Ink.red.opacity(0.09) } }
        }
        .contentShape(Rectangle())
        .onHover { over in
            if over { hovered = r.id } else if hovered == r.id { hovered = nil }
        }
        .accessibilityLabel((editing ? "Editing " : "") + "Sentence \(i+1), \(r.words) words" + (r.flagged ? ", similar run" : ""))
    }

    func roll(_ p: Passage) -> some View {
        let visible = min(9,max(5,p.rows.count))
        let height = 219 / CGFloat(visible)
        let previewPosition = c.isPreview && c.previewExample == "Long passage" ? Sheet.example.utf16.count - 1 : nil
        let current = (previewPosition ?? caret.position).flatMap { p.sentence(at:$0) }
        return GeometryReader { proxy in
            ZStack(alignment:.top) {
                Keybed(keys:visible,width:56).padding(.leading,38)
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(spacing:0) {
                            ForEach(p.rows) { r in
                                rollRow(r, passage:p, width:proxy.size.width, height:height, editing:r.id == current?.id)
                                    .id(r.id)
                            }
                        }.animation(reduced || c.isPreview ? nil : .easeInOut(duration:0.3),value:p.rows.count)
                    }
                    .onChange(of:caret, initial:true) { _, _ in
                        guard !c.isPreview, p.rows.count > visible, let current else { return }
                        // A nil anchor keeps the roll still when this bar is already visible.
                        withAnimation(reduced ? nil : .easeInOut(duration:0.25)) {
                            reader.scrollTo(current.id)
                        }
                    }
                }
            }.overlay { Rectangle().strokeBorder(Ink.blue,lineWidth:1) }
        }
    }
}
