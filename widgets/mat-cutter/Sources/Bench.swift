import SwiftUI
import DockMagicKit

struct Tab:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.bold))
            .padding(.horizontal,9).frame(height:27)
            .foregroundStyle(active ? pine:cream)
            .background(RoundedRectangle(cornerRadius:5).fill((active ? gold:pine).gradient)
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(mint.opacity(0.4)))
                .shadow(color:.black.opacity(0.45),radius:1,y:1))
            .opacity(configuration.isPressed ? 0.65:1)
    }
}
struct Bench:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    var body:some View {
        let error = c.isPreview ? c.previewState == .failed:store.failed
        let ready = c.isPreview ? c.previewState != .loading && !error:store.ready
        ZStack {
            GridMat(step:18)
            if ready {
                Editor(book:c.isPreview ? .constant(c.previewState == .empty ? Book():Book.sample(c.previewExample == "Thin border")):$store.book)
                if store.writeError && !c.isPreview {
                    Button("Changes unsaved • Retry"){store.persist()}.buttonStyle(Tab(active:true)).frame(maxHeight:.infinity,alignment:.bottom)
                }
            } else {
                VStack {
                    Text("Mat Cutter").font(.title.bold())
                    Scene(job:Job(),large:true).frame(width:280,height:270)
                    Text(error ? "Couldn’t read jobs. Stored data is unchanged.":"Opening the cutting table…")
                    if error {Button("Retry"){Task {await store.load()}}.buttonStyle(Tab(active:true))}
                }
            }
        }.foregroundStyle(cream).task {if !c.isPreview {await store.load()}}
    }
}
struct Editor:View {
    @Binding var book:Book
    @State var pending:Job?
    @State var deleting:UUID?
    var j:Job {book.draft}
    var cut:Cut {j.cut}
    let sides = ["Left","Right","Top","Bottom"]
    func entry(_ hint:String,_ binding:Binding<String>)->some View {
        TextField("",text:binding)
            .background(alignment:.leading){if binding.wrappedValue.isEmpty {Text(hint).foregroundStyle(pine.opacity(0.75)).allowsHitTesting(false)}}
            .textFieldStyle(.plain).font(.system(size:14,weight:.medium,design:.monospaced))
            .foregroundStyle(pine).padding(.horizontal,7).frame(height:29)
            .background(RoundedRectangle(cornerRadius:4).fill(cream.gradient))
            .accessibilityLabel(hint)
    }
    func pair(_ label:String,_ i:Int)->some View {
        HStack {
            Text(label).frame(width:78,alignment:.leading)
            entry("Width",$book.draft.fields[i])
            Text("×")
            entry("Height",$book.draft.fields[i+1])
        }
    }
    func select(_ job:Job){
        if book.needsDiscardConfirmation {pending = job}
        else {book.draft = job}
    }
    var form:some View {
        VStack(alignment:.leading,spacing:9){
            HStack {
                entry("Print name",$book.draft.name)
                ForEach(["in","mm"],id:\.self){u in
                    Button(u){if u != j.unit {book.draft.switchUnits()}}.buttonStyle(Tab(active:j.unit == u))
                }
            }
            pair("Frame inside",0)
            pair("Artwork",2)
            HStack {
                Text("Overlap • front")
                Spacer()
                Button("Equal"){book.draft.linked = true}.buttonStyle(Tab(active:j.linked))
                Button("Per side"){book.draft.useSeparateOverlaps()}.buttonStyle(Tab(active:!j.linked))
            }
            HStack {
                ForEach(0..<(j.linked ? 1:4),id:\.self){i in
                    VStack(alignment:.leading,spacing:3){
                        Text(j.linked ? "Each edge":sides[i]).foregroundStyle(mint)
                        entry("Overlap",$book.draft.fields[i+4])
                    }
                }
            }
            HStack {
                Button("Centred"){book.draft.weighted = false}.buttonStyle(Tab(active:!j.weighted))
                Button("Bottom-weighted"){book.draft.weighted = true}.buttonStyle(Tab(active:j.weighted)).fixedSize()
                if j.weighted {Text("Lift"); entry("Up",$book.draft.fields[8])}
            }
            Text(j.weighted ? "Lift moves the whole print up by this amount.":j.mm ? "Enter millimetres. Use a dot or comma for decimals.":"Use decimals or fractions such as 8 1/2.")
                .foregroundStyle(mint)
            HStack {
                Button("New job"){select(Job.blank(mm:j.mm))}
                Spacer()
                Button(book.saved.contains(where:{$0.id == j.id}) ? "Update job":"Save job"){book.save()}
                    .buttonStyle(Tab(active:cut.valid)).disabled(!cut.valid)
            }
        }
    }
    var results:some View {
        VStack(spacing:6){
            Scene(job:j,large:true).frame(height:310)
            Text("BACK VIEW   •   FLIP LEFT TO RIGHT").font(.system(size:11,weight:.bold)).foregroundStyle(mint)
            if cut.valid {
                Text("Window").foregroundStyle(mint)
                Text(cut.size(j)).font(.system(size:23,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.55)
                Text("Mark inward from each back edge (\(j.unit))")
                ForEach(0..<4,id:\.self){i in
                    HStack {
                        Text(sides[i])
                        Spacer()
                        Text(j.show(cut.back[i])).font(.system(size:15,weight:.bold,design:.monospaced))
                    }.padding(.horizontal,12)
                }
                if cut.rounded {Text("Rounded • verify spacing before cutting").foregroundStyle(gold)}
            }
            if !cut.issue.isEmpty {
                Text(cut.issue).font(.system(size:13,weight:.bold)).foregroundStyle(gold)
                if !cut.valid {Text("Use the inside frame dimensions for the board. Overlap hides the edges of the print.").multilineTextAlignment(.center).padding()}
            }
            Spacer(minLength:0)
        }.frame(width:310).background(pine)
    }
    var list:some View {
        VStack(alignment:.leading,spacing:4){
            Text("Saved jobs (\(book.saved.count))").foregroundStyle(mint)
            if book.saved.isEmpty {Text("Save a cut to reuse its measurements.")}
            ScrollView {
                ForEach(book.saved){item in
                    HStack {
                        Button {select(item)} label:{
                            HStack {Text(item.title).lineLimit(1);Spacer();Text(item.cut.size(item)).lineLimit(1)}
                        }
                        Button("Delete"){deleting = item.id}
                    }
                }
            }
        }
    }
    var body:some View {
        HStack(alignment:.top,spacing:16){
            VStack(alignment:.leading,spacing:10){
                Text("Mat Cutter").font(.system(size:24,weight:.bold,design:.serif))
                form
                list
            }.padding(10).background(pine.opacity(0.88))
            results
        }.padding(14).font(.system(size:12,weight:.medium)).buttonStyle(Tab())
        .overlay {
            if pending != nil || deleting != nil {
                ZStack {
                    pine.opacity(0.85)
                    VStack {
                        Text(deleting != nil ? "Delete this job and its edits?":"Discard unsaved edits and switch jobs?")
                        HStack {
                            Button("Cancel"){pending = nil; deleting = nil}
                            Button(deleting != nil ? "Delete job":"Discard edits"){
                                if let id = deleting {book.delete(id)}
                                if let next = pending {book.draft = next}
                                deleting = nil;pending = nil
                            }.buttonStyle(Tab(active:true))
                        }
                    }.padding(20).background(pine).buttonStyle(Tab())
                }
            }
        }
    }
}
