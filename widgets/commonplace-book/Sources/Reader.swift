import DockMagicKit
import SwiftUI

struct Reader: View {
    let c: PopupContext
    @ObservedObject var model = Shelf.shared
    @State var index = false
    @State var query = ""
    @State var selected: UUID?
    @State var message = ""
    var status: String { c.isPreview ? face(c.previewState) : model.state }
    var example: Passage {
        if c.previewExample == "Long passage" { return .long }
        if Passage.phase(c.previewExample) != nil { return .next }
        return .sample
    }
    var entries: [Passage] { c.isPreview ? (status.isEmpty ? [example,.next] : []) : model.book.entries }
    var passage: Passage? { entries.first { $0.id == selected } ?? (c.isPreview ? entries.first : model.book.current) }
    var writing: Bool { c.isPreview ? c.previewExample == "Writing" : model.book.draft != nil }
    var searching: Bool { index || c.previewExample == "Index" }
    func action(_ label:String,_ primary:Bool = false,_ perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            Text(label).font(.custom("Georgia-Bold",size:12)).padding(.horizontal,9).frame(height:29)
                .foregroundStyle(primary ? cream : wine)
                .background(primary ? wine : wine.opacity(0.05),in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(wine.opacity(0.4)))
        }.buttonStyle(.plain)
    }
    func heading(_ name:String) -> some View {
        Text(name.uppercased()).tracking(1.7).font(.system(size:11,weight:.bold)).foregroundStyle(wine)
    }
    func edit(_ p:Passage) {
        message = ""; model.book.draft = p; model.save()
    }
    func field(_ title:String,_ key:WritableKeyPath<Passage,String>,_ lines:Int = 1) -> some View {
        let binding = Binding<String>(get:{ (c.isPreview ? Passage.sample : model.book.draft ?? Passage())[keyPath:key] },set:{ value in
            model.book.draft?[keyPath:key] = value; model.save()
        })
        return VStack(alignment:.leading,spacing:4) {
            heading(title)
            Group {
                if lines > 1 {
                    TextEditor(text:binding).scrollContentBackground(.hidden).frame(height:100)
                } else { TextField("",text:binding).textFieldStyle(.plain) }
            }
                .font(.custom(key == \.thought ? "Noteworthy" : "Georgia",size:16))
                .foregroundStyle(key == \.thought ? blue : ink).padding(6)
                .background(gold.opacity(0.09)).overlay(alignment:.bottom){ gold.frame(height:1) }.accessibilityLabel(title)
        }
    }
    var editor: some View {
        HStack(spacing:84) {
            VStack(alignment:.leading,spacing:9) {
                field("Quote",\.quote,5)
                field("Book",\.book)
                field("Author",\.author)
                Spacer()
                action("Cancel") { model.book.draft = nil; model.save() }
            }.frame(width:260)
            VStack(alignment:.leading,spacing:9) {
                field("Page",\.page)
                field("Tags · comma separated",\.tags)
                field("My thought",\.thought,4)
                Spacer()
                HStack {
                    if model.book.draft?.valid == true || c.isPreview {
                        action("Save quote",true) {
                            selected = model.book.draft?.id
                            model.book.commit(Date()); model.save(); index = false
                        }
                    } else { Text("Enter a quote to save.") }
                    warning
                }
            }.frame(width:260)
        }
    }
    @ViewBuilder var warning: some View {
        if !model.issue.isEmpty && !c.isPreview {
            Button(model.issue + " · Retry"){ model.save() }.buttonStyle(.plain).foregroundStyle(wine).font(.system(size:11,weight:.bold))
        }
    }
    func export() {
        Task {
            do {
                _ = try await DM.saveFile(name:"Commonplace.md",data:Data(model.book.markdown.utf8))
                message = "Markdown saved"
            } catch DMError.cancelled { message = "" }
            catch { message = "Export failed · Check file permission" }
        }
    }
    var listing: some View {
        VStack(alignment:.leading,spacing:13) {
            heading("Index")
            TextField("Word, tag or author",text:$query).textFieldStyle(.plain).padding(8).background(gold.opacity(0.14))
            ScrollView {
                let results = entries.filter { $0.matches(query) }
                if results.isEmpty { Text("No matching quotes.").foregroundStyle(wine) }
                ForEach(results) { p in
                    Button {
                        selected = p.id; index = false; message = ""
                    } label: {
                        VStack(alignment:.leading,spacing:4) {
                            Text(p.quote).lineLimit(2)
                            Text(p.source).font(.custom("Georgia-Italic",size:13)).foregroundStyle(wine).lineLimit(1)
                            gold.opacity(0.5).frame(height:1)
                        }.frame(maxWidth:.infinity,alignment:.leading)
                    }.buttonStyle(.plain)
                }
            }
            action("Back"){ index = false }
        }
    }
    @ViewBuilder func column<Content:View>(_ printed:Bool,@ViewBuilder _ content:()->Content) -> some View {
        if printed {
            content().fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading).clipped()
        } else { ScrollView { content() } }
    }
    func reading(_ p:Passage,_ printed:Bool) -> some View {
        let dense = p.quote.prefix(360).count == 360
        return VStack(alignment:.leading,spacing:dense ? 6 : 12) {
            HStack {
                heading("Commonplace")
                Spacer()
                action("Search"){ index = true; message = "" }
            }
            column(printed) {
                VStack(alignment:.leading,spacing:dense ? 5 : 10) {
                    Initial(text:p.quote,source:p.source)
                    if !p.source.isEmpty {
                        Text("— " + p.source).font(.custom("Georgia-Italic",size:16)).foregroundStyle(wine)
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.id(p.id)
            HStack {
                if entries.count > 1 {
                    action(selected != nil && selected != model.book.today ? "Today" : "Another",true) {
                        if selected != nil && selected != model.book.today { selected = nil }
                        else { selected = nil; model.advance(true) }
                        message = ""
                    }
                }
                action("Edit"){ edit(p) }
                action("Copy"){
                    Task {
                        do { try await DM.copy(p.attributed); message = "Quote copied" }
                        catch { message = "Copy failed" }
                    }
                }
            }
        }
    }
    func notes(_ p:Passage,_ printed:Bool) -> some View {
        VStack(alignment:.leading,spacing:10) {
            heading("Marginalia").frame(height:29)
            column(printed) {
                VStack(alignment:.leading,spacing:14) {
                    Text(p.thought.clean.isEmpty ? "Edit to add a thought…" : p.thought)
                        .font(.custom("Noteworthy",size:20)).foregroundStyle(blue).lineSpacing(4)
                    if !p.tags.clean.isEmpty { Text(p.tags).font(.custom("Georgia-Italic",size:15)).foregroundStyle(wine) }
                    Leaves().frame(width:68,height:57).frame(maxWidth:.infinity,alignment:.trailing)
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.id(p.id)
            if model.issue.isEmpty && !message.isEmpty { Text(message).font(.system(size:12)).foregroundStyle(blue) } else { warning }
            HStack {
                action("New quote",true){ edit(Passage()) }
                action("Export Markdown"){ export() }
            }
        }
    }
    var intro: some View {
        HStack(spacing:84) {
            VStack(spacing:18) {
                Text("Commonplace").font(.custom("Georgia",size:34)).foregroundStyle(wine)
                Leaves().frame(width:148,height:148)
            }.frame(width:260)
            VStack(alignment:.leading,spacing:21) {
                heading(status == "Retry" ? "Book unavailable" : status == "Opening" ? "Opening your book" : "The first page")
                Text(status == "Retry" ? "Your book couldn’t be read. The saved pages are untouched." : status == "Opening" ? "Finding your place…" : "Keep a line you underlined. Each day, one of your quotes will find its way back here.")
                    .font(.custom("Noteworthy",size:21)).foregroundStyle(blue)
                if status == "Retry" { action("Try again",true){ model.load() } }
                else if status != "Opening" { action("Add first quote",true){ edit(Passage()) } }
            }.frame(width:260)
        }
    }
    var body: some View {
        TurningBook(passage:passage,phase:Passage.phase(c.previewExample)) { item,printed in
            spread(item,printed)
        }.onAppear { if !c.isPreview { model.load() } }
    }
    func spread(_ item:Passage?,_ printed:Bool) -> some View {
        ZStack {
            Spread(bookmark:!printed)
            Group {
                if writing && !printed { editor }
                else if let p = item {
                    HStack(spacing:84) {
                        Group { if searching && !printed { listing } else { reading(p,printed) } }.frame(width:260)
                        notes(p,printed).frame(width:260)
                    }
                } else { intro }
            }.frame(height:304)
        }.font(.custom("Georgia",size:16)).foregroundStyle(ink).tint(wine)
        .environment(\.colorScheme,.light)
    }
}
