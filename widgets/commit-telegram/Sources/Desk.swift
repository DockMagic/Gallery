import DockMagicKit
import SwiftUI

struct KeyCap: ButtonStyle {
    var fill:Color = cream
    var type:Color = ink
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration:Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.monospaced))
            .foregroundStyle(type).padding(.horizontal,7).frame(height:31)
            .background(RoundedRectangle(cornerRadius:5).fill(fill.gradient)
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink.opacity(0.4)))
                .shadow(color:.black.opacity(0.36),radius:0,y:configuration.isPressed ? 0:2))
            .offset(y:configuration.isPressed ? 2:0).opacity(enabled ? 1:0.58)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var model = Office.shared
    @State private var archive = false
    @State private var removing:UUID?
    @State private var clearing = false
    @State private var copying = false
    @State private var copyFailed = false
    @State private var copied = false
    var state:Office.Status { face(c.previewState,c.isPreview,model) }
    var draft:Letter { c.isPreview ? (state == .ready && c.previewState != .empty ? example:Letter()) : model.book.draft }
    var editing:Bool { model.book.editing != nil }
    var weekly:Int { c.isPreview ? (c.previewState == .empty ? 0:7) : model.book.week(model.now) }
    func field(_ key:WritableKeyPath<Letter,String>) -> Binding<String> {
        Binding(get:{ draft[keyPath:key] },set:{ value in
            model.book.draft[keyPath:key] = value
            copied = false
            clearing = false
        })
    }
    var body:some View {
        VStack(spacing:12) {
            HStack {
                Wings().frame(width:64,height:21)
                Text("Commit Telegram").font(.system(size:27,weight:.black,design:.serif))
                Spacer()
                if state == .ready || state == .unsaved {
                    Button(editing ? "Cancel edit" : archive ? "Compose" : "History") {
                        if editing { clearing = true }
                        else { archive.toggle(); removing = nil; clearing = false }
                    }
                }
            }
            .padding(.bottom,9).overlay(alignment:.bottom) {
                VStack(spacing:2) { Rectangle().frame(height:2); Rectangle().frame(height:1) }.foregroundStyle(redInk)
            }
            if state == .unsaved {
                HStack { Text("Not saved. Keep open and free space in History.").foregroundStyle(redInk); Spacer(); Button("Retry"){ model.save() } }
            }
            if state == .loading || state == .failed {
                Spacer()
                Wings().frame(width:150,height:44)
                Text(state == .loading ? "Opening local drafts" : "Couldn’t read the local file").font(.title2.bold())
                Text(state == .loading ? "Preparing the telegram form." : "Your saved file has been left untouched.")
                if state == .failed { Button("Try again"){ model.load() } }
                Spacer()
            } else if archive { history }
            else { form }
        }.padding(.horizontal,24).padding(.vertical,18)
        .frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(paper).overlay(Rectangle().strokeBorder(redInk.opacity(0.4)).padding(6).allowsHitTesting(false))
        .padding(9).background(enamel.gradient)
        .foregroundStyle(ink).font(.system(size:13,design:.monospaced)).buttonStyle(KeyCap())
        .disabled(copying).environment(\.colorScheme,.light).tint(enamel)
    }

    @ViewBuilder var history:some View {
        HStack { Text("COPIED TELEGRAMS").bold(); Spacer(); Text("\(weekly) this week") }
        if model.book.records.isEmpty {
            Spacer()
            Wings().frame(width:120,height:40)
            Text("No copies yet").font(.title2.bold())
            Text("Copy your first message to file it here.")
            Spacer()
        } else {
            ScrollView {
                LazyVStack(alignment:.leading,spacing:12) {
                    ForEach(model.book.records) { record in
                        Text(verbatim:record.letter.header).bold().fixedSize(horizontal:false,vertical:true)
                        HStack {
                            Text(record.date.formatted(date:.abbreviated,time:.shortened))
                            Spacer()
                            if removing == record.id {
                                Button("Keep"){ removing = nil }
                                Button("Confirm delete"){
                                    model.book.records.removeAll{ $0.id == record.id }
                                    removing = nil
                                }.buttonStyle(KeyCap(fill:redInk,type:.white))
                            } else {
                                Button("Edit"){ model.book.edit(record); archive = false; copied = false; removing = nil }
                                Button("Delete"){ removing = record.id }
                            }
                        }
                        Divider()
                    }
                }.padding(4)
            }
        }
    }

    func line(_ key:WritableKeyPath<Letter,String>,_ prompt:String) -> some View {
        TextField("",text:field(key),prompt:Text(prompt).foregroundColor(ink.opacity(0.62)))
            .textFieldStyle(.plain).font(.system(size:14,design:.monospaced))
            .padding(8).background(.white.opacity(0.45)).overlay(alignment:.bottom){ Rectangle().fill(ink.opacity(0.45)).frame(height:1) }
            .accessibilityLabel(prompt)
    }
    @ViewBuilder var form:some View {
        HStack(spacing:6) {
            ForEach(Letter.types,id:\.self) { kind in
                Button { field(\.kind).wrappedValue = kind } label: { Text(kind).frame(maxWidth:.infinity).fixedSize(horizontal:false,vertical:true) }
                    .buttonStyle(KeyCap(fill:draft.kind == kind ? enamel:cream,type:draft.kind == kind ? .white:ink))
            }
        }
        HStack {
            Text("SCOPE").bold()
            line(\.scope,"Optional")
        }
        VStack(alignment:.leading,spacing:4) {
            HStack(spacing:8) {
                Text("SUMMARY").bold()
                Text(draft.hint).foregroundStyle(redInk).font(.system(size:12))
                Spacer()
                let length = draft.header.count
                let tone = length > 72 ? redInk : length > 50 ? Color(red:0.74,green:0.40,blue:0.01) : enamel
                Text("First line \(length) / 72").bold().foregroundStyle(tone)
                Capsule().fill(ink.opacity(0.15)).frame(width:76,height:6)
                    .overlay(alignment:.leading) {
                        Capsule().fill(tone).frame(width:76*min(1,CGFloat(length)/72),height:6)
                    }
            }
            line(\.summary,"What does this change do?")
        }
        VStack(alignment:.leading,spacing:5) {
            HStack { Text("BODY").bold(); Spacer(); Text("Wraps at 72 characters") }
            TextEditor(text:field(\.body)).scrollContentBackground(.hidden).padding(5)
                .background(.white.opacity(0.45)).overlay(alignment:.bottom){ Rectangle().fill(ink.opacity(0.45)).frame(height:1) }
                .frame(height:68).accessibilityLabel("Body")
        }
        HStack { Text("BREAKING CHANGE").bold(); line(\.breaking,"Optional migration note") }
        VStack(spacing:0) {
            HStack {
                Text(editing ? "EDITING COPY" : copied ? "COPIED" : "OUTGOING").bold()
                Spacer()
                Text(weekly == 0 ? "No copies this week" : "\(weekly) this week")
            }.foregroundStyle(cream).padding(.horizontal,15).padding(.vertical,7)
            Outgoing(draft:draft,tears:model.tears)
                .padding(.bottom,6)
        }.background(enamel.gradient,in:RoundedRectangle(cornerRadius:8))
        HStack {
            if clearing {
                Text(editing ? "Discard edits?" : "Clear draft?")
                Spacer()
                Button("Keep"){ clearing = false }
                Button("Discard"){ model.book.clear(); clearing = false; copied = false }
            } else {
                if !editing { Button("Clear"){ clearing = true }.disabled(draft == Letter()) }
                Spacer()
                Text(copyFailed ? "Copy failed" : draft.problem ?? (draft.level == 2 ? "Over 72" : draft.level == 1 ? "Over 50" : ""))
                Button(editing ? "Update & copy" : "Copy message") {
                    guard draft.problem == nil else { return }
                    copying = true
                    let original = draft
                    Task { @MainActor in
                    defer { copying = false }
                    do { try await DM.copy(original.message) }
                    catch { copyFailed = true; return }
                    copyFailed = false
                    guard original == model.book.draft else { return }
                    model.now = Date()
                    model.book.finish(model.now)
                    model.tears &+= 1
                    copied = true
                    }
                }.buttonStyle(KeyCap(fill:redInk,type:.white)).disabled(draft.problem != nil)
            }
        }
    }
}

struct Outgoing:View {
    let draft:Letter
    let tears:Int
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var extent:CGFloat = 0
    var body:some View {
        let empty = draft.title.isEmpty && draft.body.isEmpty && draft.note.isEmpty
        let output = empty ? "Your formatted message will appear here." : draft.message
        GeometryReader { box in
            let height = box.size.height
            let lines = output.split(omittingEmptySubsequences:false,whereSeparator:\.isNewline).count
            let required = max(extent,CGFloat(lines)*15+31)
            ZStack(alignment:.top) {
                ScrollViewReader { reader in
                    ScrollView {
                        Text(verbatim:output)
                            .font(.system(size:11.3,design:.monospaced))
                            .frame(maxWidth:.infinity,alignment:.leading)
                            .fixedSize(horizontal:false,vertical:true)
                            .padding(.horizontal,10).padding(.top,21).padding(.bottom,10)
                            .background(GeometryReader { textBox in
                                Color.clear.onChange(of:textBox.size.height,initial:true) { _,size in
                                    if size > extent { extent = size }
                                }
                            })
                        Color.clear.frame(height:0).id("end")
                    }
                    .onChange(of:required) { old,new in
                        if new > height && new > old { reader.scrollTo("end",anchor:.bottom) }
                    }
                }
                .padding(.horizontal,15)
                .frame(height:min(required,height))
                .modifier(Feed(draft:draft,tears:tears,travel:height,inset:15,seam:14,popup:true,overflow:max(0,required-height)))
                .animation(reduced ? nil : .easeOut(duration:0.22),value:required)
                Roller().frame(height:10).padding(.horizontal,5)
            }.frame(width:box.size.width,height:height,alignment:.top).clipped()
            .onChange(of:draft) { _,next in
                if next == Letter() { extent = 0 }
            }
            .onChange(of:tears) { _,_ in extent = 0 }
            .onChange(of:lines,initial:true) { _,n in
                extent = max(extent,CGFloat(n)*15+31)
            }
        }
    }
}
