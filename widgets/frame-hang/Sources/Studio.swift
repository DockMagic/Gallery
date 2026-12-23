import SwiftUI
import DockMagicKit

struct Studio: View {
    let c:PopupContext
    @ObservedObject var model = Gallery.shared
    @State private var deleting:UUID?
    @State private var replay = 0
    var data:Binding<Plan> { c.isPreview ? .constant(demo(c.previewState,c.previewExample)):$model.plan }
    var phase:Phase { c.isPreview ? mode(c.previewState):model.phase }
    var body: some View {
        let p = data.wrappedValue
        let l = p.layout
        VStack(spacing:10) {
            HStack {
                Text("Frame Hang").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                if phase == .unsaved {
                    Text("Changes unsaved").foregroundStyle(coral)
                    Button("Retry") { model.save() }
                } else { Text("All measurements in cm").foregroundStyle(cream.opacity(0.8)) }
            }
            scene(l)
            if phase == .failed || phase == .loading {
                Spacer()
                Text(phase == .failed ? "Couldn’t open your wall":"Opening your wall").font(.title3)
                if phase == .failed { Button("Try again") { Task { await model.load() } } }
                Spacer()
            } else {
                HStack(spacing:10) {
                    setting("Wall width",data.wall)
                    setting("Gap",data.gap)
                    setting("Centre height",data.centre)
                }
                HStack {
                    Text("Drop is measured from the top to the taut wire or hook.")
                    Spacer()
                    Button("Add frame") { data.frames.wrappedValue.append(Picture()) }
                        .foregroundStyle(ink).background(RoundedRectangle(cornerRadius:7).fill(brass))
                }
                table(p,l)
            }
        }.font(.system(size:13,weight:.medium)).foregroundStyle(cream)
        .buttonStyle(StudioButton())
        .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(Wall())
    }
    func scene(_ l:Layout)->some View {
        let empty = l.marks.isEmpty
        let status = l.over ? "Too wide by "+cm(l.span-l.wall)+" cm" : !l.issue.isEmpty ? l.issue : empty ? "Frame your wall" : "Row "+cm(l.span)+" cm   •   Each side "+cm((l.wall-l.span)/2)+" cm"
        return VStack(spacing:0) {
            HStack {
                Spirit().frame(width:74,height:13)
                Spacer()
                Text(status).foregroundStyle(l.over || !l.issue.isEmpty ? coral:cream)
                Spacer()
                if !empty { Button("Swing") { replay += 1 } }
            }.padding(.horizontal,12).frame(height:34)
            Elevation(layout:l,centre:measure(data.wrappedValue.centre) ?? 145,pulse:replay+l.marks.count,preview:c.isPreview)
        }.frame(height:244).background(ink.opacity(0.45),in:RoundedRectangle(cornerRadius:12))
        .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(brass.opacity(0.3)))
    }
    func field(_ title:String,_ binding:Binding<String>)->some View {
        TextField("",text:binding,prompt:Text("cm").foregroundColor(cream.opacity(0.55)))
            .textFieldStyle(.plain).multilineTextAlignment(.center).foregroundStyle(cream)
            .padding(.horizontal,4).frame(width:68,height:28).background(ink,in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(brass.opacity(0.5)))
            .accessibilityLabel(title)
    }
    func setting(_ title:String,_ binding:Binding<String>)->some View {
        HStack(spacing:5) { Text(title); Spacer(minLength:0); field(title,binding) }.frame(maxWidth:.infinity)
    }
    func table(_ p:Plan,_ l:Layout)->some View {
        VStack(spacing:5) {
            HStack(spacing:6) {
                Text("Frame").frame(width:44)
                ForEach(["Width","Height","Drop"],id:\.self) { Text($0).frame(width:68) }
                Text("Nail from left").frame(width:99)
                Text("From floor").frame(width:88)
                Spacer()
            }.foregroundStyle(brass).font(.system(size:12,weight:.semibold))
            if p.frames.isEmpty {
                Spacer()
                Text("Add a frame to see where its nail goes.").font(.system(size:16,design:.serif))
                Text("The row is centred on the wall, with one nail per frame.")
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing:5) {
                            ForEach(Array(p.frames.enumerated()),id:\.element.id) { i,f in
                                HStack(spacing:6) {
                                    Text(String(i+1)).frame(width:44)
                                    if deleting == f.id {
                                        Text("Remove this frame?")
                                        Spacer()
                                        Button("Cancel") { deleting = nil }
                                        Button("Remove") {
                                            data.frames.wrappedValue.removeAll { $0.id == f.id }
                                            deleting = nil
                                        }.foregroundStyle(coral)
                                    } else {
                                        field("Width",edit(f,\.width))
                                        field("Height",edit(f,\.height))
                                        field("Drop",edit(f,\.drop))
                                        let mark = l.marks.indices.contains(i) ? l.marks[i]:nil
                                        Text(mark.map { cm($0.x) } ?? "—").frame(width:99)
                                        Text(mark.map { cm($0.y) } ?? "—").frame(width:88)
                                        Spacer(minLength:0)
                                        Button("Delete") { deleting = f.id }
                                    }
                                }.frame(height:30).id(f.id)
                            }
                        }
                    }.onChange(of:p.frames.count) { before,after in
                        if after > before, let id = p.frames.last?.id { proxy.scrollTo(id) }
                    }
                }
            }
        }.monospacedDigit().frame(maxWidth:.infinity,maxHeight:.infinity).padding(8)
        .background(ink.opacity(0.58),in:RoundedRectangle(cornerRadius:10))
    }
    func edit(_ f:Picture,_ key:WritableKeyPath<Picture,String>)->Binding<String> {
        Binding(get:{ data.wrappedValue.frames.first(where:{$0.id == f.id})?[keyPath:key] ?? "" },set:{ s in
            if let i = data.wrappedValue.frames.firstIndex(where:{$0.id == f.id}) {
                data.wrappedValue.frames[i][keyPath:key] = s
            }
        })
    }
}
struct StudioButton:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.semibold)).padding(.horizontal,8).frame(height:26)
            .background(cream.opacity(configuration.isPressed ? 0.32:0.12),in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(brass.opacity(0.4)))
    }
}
