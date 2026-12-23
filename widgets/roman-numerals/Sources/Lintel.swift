import SwiftUI
import AppKit
import DockMagicKit

struct Letter: View {
    let character: String
    let size: CGFloat
    let animate: Bool
    @State var finished = false
    var body: some View {
        let settled = finished || !animate
        Text(character).font(.custom("Baskerville-SemiBold",size:size)).carved()
            .mask(alignment:.top) { Rectangle().scaleEffect(y:settled ? 1 : 0,anchor:.top) }
            .overlay(alignment:.bottom) {
                if animate {
                    ForEach(0..<9,id:\.self) { i in
                        Circle().fill(i%2 == 0 ? Color.white : ink)
                            .frame(width:CGFloat(i%3)+1,height:2)
                            .offset(x:settled ? CGFloat(i-4)*4 : 0,y:settled ? -CGFloat(8+i*7%25) : -6)
                            .opacity(settled ? 0 : 0.72)
                    }
                }
            }
            .onAppear {
                if animate { withAnimation(.easeOut(duration:0.38)) { finished = true } }
            }
    }
}

struct Lintel: View {
    let c: PopupContext
    @ObservedObject var model = Notebook.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @FocusState var focused: Bool
    @State var active = false
    var book: Journal {
        if !c.isPreview { return model.book }
        if c.previewState == .empty || c.previewState == .failed || c.previewState == .loading { return Journal() }
        return example(c.previewExample)
    }
    var ready: Bool { c.isPreview ? c.previewState != .failed && c.previewState != .loading : model.ready }
    var issue: String { c.isPreview ? (c.previewState == .failed ? "Can’t read finds. Saved data is untouched." : "") : model.issue }
    var reading: Reading? { Reading(book.input) }

    func field(_ hint:String, value:Binding<String>) -> some View {
        TextField("",text:value,prompt:Text(hint).foregroundColor(ink.opacity(0.66)))
            .textFieldStyle(.plain).font(.system(size:15,weight:.medium))
            .padding(.trailing,hint.hasPrefix("Roman") ? 24 : 0).padding(.horizontal,12).frame(height:36)
            .background(.white.opacity(0.36),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(ink.opacity(0.27)))
            .accessibilityLabel(hint)
    }

    @ViewBuilder var panel: some View {
        let raw = Reading.clean(book.input)
        let letters = reading?.inscription ?? (raw.allSatisfy { "IVXLCDMivxlcdm".contains($0) } && raw.count <= 18 ? raw.uppercased() : "")
        let font = NSFont(name:"Baskerville-SemiBold",size:51) ?? NSFont.systemFont(ofSize:51)
        let width = (letters as NSString).size(withAttributes:[.font:font]).width
        let pointSize = min(51,51*(386-CGFloat(letters.count))/max(1,width))
        VStack(spacing:4) {
            if !letters.isEmpty {
                HStack(spacing:1) {
                    ForEach(Array(letters.enumerated()),id:\.offset) { i,ch in
                        Letter(character:String(ch),size:pointSize,animate:active && !reduce && !c.isPreview)
                            .id(ch)
                    }
                }.fixedSize().frame(height:55)
            }
            if let r = reading {
                Text(String(r.year)).font(.custom("Baskerville-Bold",size:32)).foregroundStyle(clay)
                HStack(spacing:12) {
                    ForEach(0..<4,id:\.self) { i in
                        if !r.parts[i].isEmpty {
                            let k = Reading.weights[i]
                            HStack(spacing:5) {
                                Text(r.parts[i]).font(.custom("Baskerville-Bold",size:16))
                                Text(String(r.year/k%10*k)).font(.system(size:14,weight:.medium))
                            }
                        }
                    }
                }
                if !r.note.isEmpty { Text(r.note).font(.system(size:13,weight:.semibold)).foregroundStyle(clay) }
            } else if !ready {
                Temple().frame(width:50)
                Text(issue.isEmpty ? "Loading your finds" : "Finds unavailable").font(cut)
            } else if raw.isEmpty {
                Temple().frame(width:52)
                Text("Read a Roman year").font(cut).carved()
                Text("Enter Roman numerals or a number from 1 to 3999.")
            } else {
                Text("Invalid entry").font(cut).foregroundStyle(clay)
                Text(raw.utf8.count > 128 ? "Entry too long. Use a shorter inscription." :
                    raw.allSatisfy({$0.isNumber}) ? "Enter a whole number from 1 to 3999." :
                    letters.isEmpty ? "Use I, V, X, L, C, D, M or a number from 1 to 3999." :
                    "This order or repetition isn’t valid here.")
            }
        }
        .frame(maxWidth:.infinity).frame(height:155)
        .background(ink.opacity(0.04))
        .overlay(Rectangle().strokeBorder(ink.opacity(0.34)))
        .overlay(Rectangle().inset(by:4).strokeBorder(.white.opacity(0.56)))
    }
    var body: some View {
        let j = book
        let valid = reading != nil && !Reading.clean(j.place).isEmpty && j.place.utf8.count <= 160
        VStack(spacing:12) {
            HStack {
                Temple().frame(width:28)
                Text("Cornerstone").font(cut).carved()
                Spacer()
                Text("ROMAN NUMERALS").tracking(1.5).font(.system(size:11,weight:.bold)).foregroundStyle(clay)
            }
            field("Roman numerals or year",value:Binding(get:{book.input},set:{ text in
                active = true
                model.update { $0.enter(text) }
            })).focused($focused)
                .overlay(alignment:.trailing) {
                    if !j.input.isEmpty {
                        Button { model.update { $0.enter("") }; focused = true } label: {
                            Image(systemName:"xmark.circle.fill").frame(width:32,height:32)
                        }.accessibilityLabel("Clear entry")
                    }
                }.disabled(!ready)
            panel
            HStack {
                field("Place name",value:Binding(get:{book.place},set:{ value in
                    model.update { $0.place = String(decoding:value.utf8.prefix(161),as:UTF8.self) }
                })).disabled(!ready)
                Button { model.update { _ = $0.save() } } label: {
                    Text("Save find").bold().foregroundStyle(.white).frame(width:102,height:36)
                        .background(valid ? clay : ink.opacity(0.53),in:RoundedRectangle(cornerRadius:6))
                }.disabled(!valid).keyboardShortcut(.return,modifiers:.command)
            }
            if !issue.isEmpty {
                HStack {
                    Text(issue)
                    Spacer()
                    Button("Retry") { Task { if ready { await model.flush() } else { await model.load() } } }
                        .fontWeight(.bold).frame(height:22)
                }.foregroundStyle(clay)
            } else if j.place.utf8.count > 160 {
                Text("Shorten the place name to save it.").foregroundStyle(clay)
            }
            HStack {
                Text("Saved finds").font(.custom("Baskerville-SemiBold",size:19))
                Rectangle().fill(ink.opacity(0.28)).frame(height:1)
                Text(String(j.finds.count)).bold()
            }
            if j.finds.isEmpty {
                Text(ready ? "Add a place to keep your first find here." : "Waiting for saved finds")
                    .frame(maxHeight:.infinity)
            } else {
                ScrollView {
                    LazyVStack(spacing:3) {
                        ForEach(j.finds.indices,id:\.self) { i in
                            let f = j.finds[i]
                            Button {
                                active = false
                                model.update { $0.enter(f.inscription) }
                            } label: {
                                HStack {
                                    VStack(alignment:.leading) {
                                        Text(f.place).bold().lineLimit(2)
                                        Text(f.stamp).font(.system(size:12))
                                    }
                                    Spacer()
                                    Text(f.inscription).lineLimit(1).minimumScaleFactor(0.68).font(.custom("Baskerville-SemiBold",size:16))
                                    Text(Reading(f.inscription).map { String($0.year) } ?? "Invalid").foregroundStyle(clay).bold()
                                    Image(systemName:"arrow.up.left")
                                }.padding(6).background(.white.opacity(0.19))
                            }.help(f.place)
                        }
                    }
                }
            }
        }.padding(20).font(.system(size:14)).foregroundStyle(ink).buttonStyle(.plain)
            .background(Stone()).environment(\.colorScheme,.light)
            .onAppear { focused = ready }
            .onChange(of:ready) { _,value in focused = value }
    }
}
