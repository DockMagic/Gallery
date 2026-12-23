import DockMagicKit
import SwiftUI

private enum Decision {
    case replace(UUID?)
    case remove(UUID)
    var title: String {
        switch self {
        case .replace: "Discard unsaved changes?"
        case .remove: "Delete this saved shield?"
        }
    }
    var action: String {
        switch self {
        case .replace: "Discard changes"
        case .remove: "Delete shield"
        }
    }
}

struct BenchPopup: View {
    let c: PopupContext
    @ObservedObject private var studio = Studio.shared
    @State private var library = false
    @State private var confirm: Decision?
    @State private var message: String?
    @State private var exporting = false
    @State private var previous: Arms?
    private var reading: Reading {
        c.isPreview ? (c.previewState == .loading ? .loading : c.previewState == .failed ? .failed : .ready) : studio.reading
    }
    private var book: BenchBook {
        if !c.isPreview { return studio.book }
        if reading != .ready || c.previewState == .empty { return BenchBook() }
        return BenchBook.example(c.previewExample)
    }
    private var saved: Bool { library || c.previewExample == "Saved shields" }

    private func open(_ id: UUID?) {
        if book.changed { confirm = .replace(id) }
        else { replace(id) }
    }
    private func replace(_ id: UUID?) {
        studio.change { $0.open(id) }
        library = false
        previous = nil
        message = nil
    }
    private func export(_ arms: Arms) {
        guard !exporting else { return }
        message = nil
        exporting = true
        Task { @MainActor in
            defer { exporting = false }
            guard let png = FlatArms.png(arms) else {
                message = "Couldn’t draw the PNG. Try exporting again."
                return
            }
            do {
                try await DM.saveFile(name:"Shield.png",data:png)
                message = "PNG exported."
            } catch DMError.cancelled { }
            catch DMError.permissionDenied { message = "Allow file saving to export a PNG." }
            catch { message = "Couldn’t export. Try a different location." }
        }
    }

    private var header: some View {
        HStack(spacing:10) {
            Canvas { c,_ in
                drawBrush(c,tip:CGPoint(x:10,y:9),angle:2.5,paint:Tincture.gules.color,size:0.75)
                drawBrush(c,tip:CGPoint(x:32,y:9),angle:-2.5,paint:Tincture.azure.color,size:0.75)
            }.frame(width:42,height:44)
            Text("Blazon Bench").font(.custom("Georgia-Bold",size:25)).foregroundStyle(Color.cream)
            Spacer()
            if reading == .ready {
                if previous != nil && !saved {
                    Button {
                        if let previous { studio.change { $0.current = previous } }
                        previous = nil
                        message = nil
                    } label: { Label("Undo",systemImage:"arrow.uturn.backward") }
                }
                Button { open(nil) } label: { Label("New",systemImage:"plus") }
                    .disabled(book.current == nil && !saved)
                Button { library.toggle(); message = nil } label: {
                    Label(saved ? "Back to paint" : "Saved (\(book.shields.count))",systemImage:saved ? "paintbrush" : "books.vertical")
                }
            }
        }.frame(height:40).buttonStyle(BenchButton(dark:true))
    }

    private func plaque(_ arms: Arms?) -> some View {
        VStack(spacing:6) {
            HStack(spacing:9) {
                Stud()
                Rectangle().fill(Color.lake.opacity(0.42)).frame(height:1)
                Text("BLAZON").tracking(2).font(.system(size:11,weight:.heavy)).foregroundStyle(Color.lake)
                Rectangle().fill(Color.lake.opacity(0.42)).frame(height:1)
                Stud()
            }
            Text(arms?.blazon ?? (reading == .loading ? "Opening your bench…" : reading == .failed ? "Your bench is paused." : "Pick a field colour to start your shield."))
                .font(.custom("Georgia-Italic",size:17))
                .multilineTextAlignment(.center)
                .lineLimit(4).minimumScaleFactor(0.84)
        }
        .padding(.horizontal,16)
        .foregroundStyle(Color.ink)
        .frame(maxWidth:.infinity).frame(height:112)
        .background { Vellum(radius:7) }
    }

    @ViewBuilder private func advice(_ arms: Arms?) -> some View {
        let notes = arms?.cautions ?? []
        HStack(spacing:8) {
            if !c.isPreview && studio.writeFailed {
                Text("Changes haven’t been saved.")
                Button("Retry") { studio.flush() }.buttonStyle(BenchButton())
            } else if !c.isPreview && studio.full {
                Text("Storage is full. Remove a saved shield to make space.")
            } else if let message {
                Text(message)
                Button { self.message = nil } label: {
                    Image(systemName:"xmark.circle.fill").frame(width:24,height:24)
                }.buttonStyle(.plain).accessibilityLabel("Dismiss")
            } else if !notes.isEmpty {
                Image(systemName:"exclamationmark.triangle.fill").font(.system(size:18)).foregroundStyle(Color.brass)
                Text(notes.joined(separator:" ") + " Try another tincture.")
                    .lineLimit(4).minimumScaleFactor(0.94)
            } else if reading == .ready {
                Image(systemName:arms == nil ? "paintpalette.fill" : "checkmark.seal.fill")
                    .font(.system(size:18)).foregroundStyle(Color.brass)
                Text(arms == nil ? "Or and Argent are metals. The other five paints are colours." : arms?.charge == .star ? "Tinctures work. A five-pointed star is called a mullet." : "Tinctures work. Use a metal on a colour or a colour on a metal.")
            } else {
                Text(reading == .loading ? "Reading local designs…" : "No saved work has been changed.")
            }
        }
        .font(.system(size:12.5,weight:.medium)).foregroundStyle(Color.cream)
        .padding(.horizontal,11)
        .frame(maxWidth:.infinity).frame(height:66)
        .background(.black.opacity(0.32),in:RoundedRectangle(cornerRadius:8))
    }

    private var easel: some View {
        let arms = book.current
        return VStack(spacing:9) {
            ZStack {
                OnBoard(arms:arms,stroke:c.isPreview ? nil : studio.stroke,demonstration:c.previewExample == "Brush pass")
                    .frame(width:274,height:274)
                    .shadow(color:.black.opacity(0.55),radius:5,x:1,y:5)
                if arms == nil {
                    Canvas { c,_ in
                        drawBrush(c,tip:CGPoint(x:111,y:25),angle:-2.46,paint:.dye(0x96552e),size:2.35)
                    }.frame(width:148,height:148)
                }
            }.frame(maxHeight:.infinity)
            plaque(arms)
            advice(arms)
        }.frame(width:274)
    }

    private var editor: some View {
        VStack(spacing:13) {
            Palette(arms:book.current) { new in
                previous = book.current
                studio.change { $0.current = new }
                message = nil
            }
            HStack(spacing:9) {
                Button {
                    studio.change { $0.save() }
                    previous = nil
                    message = nil
                } label: {
                    let label = book.editing == nil ? "Save shield" : book.changed ? "Update" : "Saved"
                    Label(label,systemImage:book.editing != nil && !book.changed ? "checkmark" : "bookmark.fill")
                        .frame(maxWidth:.infinity,minHeight:39)
                }.buttonStyle(BenchButton(primary:true)).disabled(!book.changed)
                if book.editing != nil && book.changed {
                    Button("Save copy") {
                        studio.change { $0.save(copy:true) }
                        previous = nil
                    }.buttonStyle(BenchButton(dark:true))
                }
                Button {
                    if let arms = book.current { export(arms) }
                } label: {
                    Label(exporting ? "Exporting…" : "Export PNG",systemImage:"square.and.arrow.up")
                        .frame(maxWidth:.infinity,minHeight:39)
                }.buttonStyle(BenchButton()).disabled(book.current == nil || exporting)
            }
        }
    }

    private var shelf: some View {
        VStack(alignment:.leading,spacing:14) {
            Text(book.shelfTitle).font(.custom("Georgia-Bold",size:19))
            if book.shields.isEmpty {
                Spacer()
                VStack(spacing:15) {
                    OnBoard(arms:nil).frame(width:115,height:115)
                    Text("Paint your first shield, then choose Save shield to keep it here.").font(.custom("Georgia",size:16)).multilineTextAlignment(.center)
                    Button("Return to the bench") { library = false }.buttonStyle(BenchButton(primary:true))
                }.padding(.horizontal,28).frame(maxWidth:.infinity)
                Spacer()
            } else {
                Text("Choose a shield to edit it.").font(.system(size:13))
                ScrollView {
                    LazyVStack(spacing:7) {
                        ForEach(book.shields) { item in
                            HStack(spacing:5) {
                                Button { open(item.id) } label: {
                                    HStack(spacing:9) {
                                        FlatArms(arms:item.arms).frame(width:44,height:56)
                                        VStack(alignment:.leading,spacing:5) {
                                            Text(item.arms.blazon).font(.custom("Georgia",size:14)).fixedSize(horizontal:false,vertical:true)
                                            Text(item.stamp).font(.system(size:11,weight:.medium)).foregroundStyle(Color.lake)
                                        }
                                        Spacer(minLength:0)
                                    }.contentShape(Rectangle())
                                }
                                Button { confirm = .remove(item.id) } label: {
                                    Image(systemName:"trash").frame(width:30,height:36).foregroundStyle(Color.lake)
                                }.accessibilityLabel("Delete " + item.arms.blazon)
                            }
                            .buttonStyle(.plain).padding(8)
                            .background(Color.cream.opacity(0.65),in:RoundedRectangle(cornerRadius:7))
                        }
                    }
                }
            }
        }.padding(20).foregroundStyle(Color.ink)
            .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            .background { Vellum() }
    }

    private var paused: some View {
        VStack(spacing:20) {
            HStack {
                ForEach(Tincture.allCases,id:\.self) { tint in
                    Circle().fill(tint.color).frame(width:27,height:27)
                        .overlay(Circle().strokeBorder(Color.ink.opacity(0.5),lineWidth:2))
                }
            }
            Text(reading == .failed ? "Couldn’t read your shields" : "Opening your collection")
                .font(.custom("Georgia-Bold",size:19))
            Text(reading == .failed ? "Painting is paused so your saved shields stay safe. Try opening the collection again." : "Your paints will be ready as soon as your shields are loaded.")
                .multilineTextAlignment(.center).font(.custom("Georgia",size:16))
            if reading == .failed {
                Button("Try again") { Task { await studio.read() } }.buttonStyle(BenchButton(primary:true))
            }
        }.foregroundStyle(Color.ink).padding(36)
            .frame(maxWidth:.infinity,maxHeight:.infinity).background { Vellum() }
    }

    var body: some View {
        ZStack {
            Walnut()
            VStack(spacing:21) {
                header
                HStack(spacing:17) {
                    easel
                    if reading != .ready { paused }
                    else if saved { shelf }
                    else { editor }
                }
            }.padding(.horizontal,17).padding(.top,13).padding(.bottom,17)
            .disabled(confirm != nil)
            if let dialog = confirm {
                Color.black.opacity(0.5)
                VStack(spacing:18) {
                    Text(dialog.title).font(.custom("Georgia-Bold",size:19))
                    if case .remove(let id) = dialog, book.editing == id, book.changed {
                        Text("Your edits will stay on the bench as a new draft.").font(.system(size:14))
                    } else {
                        Text("This cannot be undone.").font(.system(size:14))
                    }
                    HStack {
                        Button("Cancel") { confirm = nil }.buttonStyle(BenchButton())
                        Button(dialog.action) {
                            switch dialog {
                            case .replace(let id): replace(id)
                            case .remove(let id):
                                studio.change { $0.delete(id) }
                                if book.current == nil { previous = nil }
                                message = nil
                            }
                            confirm = nil
                        }.buttonStyle(BenchButton(dark:true))
                    }
                }.foregroundStyle(Color.ink).padding(28).background { Vellum() }
            }
        }.frame(width:c.size.width,height:c.size.height)
    }
}
