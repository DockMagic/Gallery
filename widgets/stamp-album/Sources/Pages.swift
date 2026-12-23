import DockMagicKit
import SwiftUI

struct InkButton:ButtonStyle {
    var fill:Color?
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,10).frame(minHeight:28)
            .foregroundStyle(fill == nil ? navy:ivory)
            .background {
                RoundedRectangle(cornerRadius:6).fill(fill ?? ivory.opacity(0.7))
                    .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(navy.opacity(0.34)))
                    .shadow(color:navy.opacity(0.22),radius:0.5,y:configuration.isPressed ? 0:1.5)
            }.opacity(configuration.isPressed ? 0.68:1)
    }
}
struct Pages:View {
    let c:PopupContext
    @ObservedObject var model = Album.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State private var selected:UUID?
    @State private var stats = false
    @State private var removing = false
    @State private var message = ""
    @State private var page = 0
    @State private var turn = 0.0
    @State private var drag = CGSize.zero
    @State private var moving:UUID?
    var book:Ledger {
        if !c.isPreview { return model.book }
        return Ledger(rows:c.previewState == .empty ? []:Visit.samples,draft:c.previewExample == "New visit" ? Visit():c.previewExample=="Dates" ? Visit.samples.first:nil)
    }
    var rows:[Visit]{book.ordered}
    var index:Int {min(page,max(0,(rows.count-1)/4))}
    var visible:[Visit]{Array(rows.dropFirst(index*4).prefix(4))}
    var current:Visit? { visible.first{$0.id==selected} ?? visible.first }
    var body:some View {
        VStack(spacing:10){
            HStack {
                Text("Stamp Album").font(.system(size:24,weight:.bold,design:.serif))
                Spacer()
                if c.isPreview ? c.previewExample=="Not saved" : !model.warning.isEmpty {
                    Text(c.isPreview ? "Changes unsaved":model.warning).font(.caption).foregroundStyle(Color.orange)
                    Button("Retry"){model.save()}
                } else if book.draft == nil && !rows.isEmpty && !(c.isPreview ? c.previewState == .failed || c.previewState == .loading:model.loading || model.failed) {
                    Button(stats || c.previewExample=="Totals" ? "Pages":"Totals"){stats.toggle();removing=false}
                    Button("Save list"){ export() }
                }
            }.foregroundStyle(ivory).frame(height:32)
            Group {
                if c.isPreview ? c.previewState == .loading:model.loading {
                    front("Opening your album", "Reading saved visits on this Mac.")
                } else if c.isPreview ? c.previewState == .failed:model.failed {
                    front("Couldn’t open album","Your saved copy hasn’t been changed.")
                } else if let draft = book.draft {
                    Entry(draft:Binding(get:{book.draft ?? draft},set:{model.book.draft=$0}),cancel:{model.book.draft=nil},commit:commit)
                } else if stats || c.previewExample == "Totals" {
                    totals
                } else if rows.isEmpty {
                    front("Your first page","Choose a country, a city and a memory.")
                } else {
                    album
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(Paper(spread:book.draft == nil && !rows.isEmpty && !(c.isPreview && (c.previewState == .failed || c.previewState == .loading))))
            if !message.isEmpty {
                HStack {Text(message).foregroundStyle(ivory);Button("Dismiss"){message=""}}.frame(height:28)
            }
        }.padding(14).foregroundStyle(navy).font(.system(size:14,design:.serif))
            .background(navy).buttonStyle(InkButton()).environment(\.locale,Atlas.english)
            .environment(\.colorScheme,.light)
    }
    func front(_ title:String,_ detail:String)->some View {
        VStack(spacing:16){
            Mark(visit:nil).frame(width:160,height:102).rotationEffect(.degrees(-9)).padding(10)
            Text(title).font(.system(size:25,weight:.bold,design:.serif))
            Text(detail)
            if title=="Your first page" { add }
            if title=="Couldn’t open album" {Button("Try again"){model.load()}.buttonStyle(InkButton(fill:rust))}
        }
    }
    var add:some View {
        Button("Add visit"){model.book.draft=Visit();removing=false;message=""}.buttonStyle(InkButton(fill:teal))
    }
    var album:some View {
        VStack(spacing:0){
            HStack {
                if index>0 {Button("Previous"){flip(-1)}}
                Spacer()
                Text("Pages \(index*2+1)–\(index*2+2) of \(max(1,(rows.count+3)/4)*2)").font(.system(size:12,weight:.bold,design:.monospaced))
                Spacer()
                if (index+1)*4<rows.count {Button("Next"){flip(1)}}
                add
            }.padding(.horizontal,14).frame(height:44)
            GeometryReader { geo in
                ForEach(Array(visible.enumerated()),id:\.element.id){ i,v in
                    stamp(v,i,geo.size)
                }
            }.frame(width:568,height:258).coordinateSpace(name:"spread")
                .rotation3DEffect(.degrees(turn),axis:(x:0,y:1,z:0),perspective:0.32)
            if let v = current {
                HStack(spacing:8){
                    ScrollView {
                        VStack(alignment:.leading,spacing:3) {
                            Text(v.city+", "+v.country).font(.system(size:17,weight:.bold,design:.serif))
                            Text(Atlas.label(v.start)+" – "+Atlas.label(v.end)).font(.system(size:12,weight:.medium,design:.monospaced))
                            Text(v.note.isEmpty ? "No memory added":v.note).italic()
                        }.frame(maxWidth:.infinity,alignment:.leading).textSelection(.enabled)
                    }
                    VStack(spacing:6){
                        if removing {
                            Text("Delete this visit?")
                            HStack {
                                Button("Cancel"){removing=false}
                                Button("Delete visit"){model.book.rows.removeAll{$0.id==v.id};removing=false;page=index;selected=nil}.buttonStyle(InkButton(fill:rust))
                            }
                        } else {
                            HStack {
                                Text("Drag to place").font(.system(size:12,weight:.medium))
                                if visible.count>1 {
                                    Button("Next stamp"){
                                        let list = visible
                                        if let i = list.firstIndex(where:{$0.id==v.id}) {
                                            selected = list[(i+1)%list.count].id
                                        }
                                    }
                                }
                            }
                            HStack(spacing:5){
                                Button("Rotate"){update(v){$0.angle = v.tilt >= 10 ? -12:v.tilt+6}}
                                Button("Edit"){message="";model.book.draft=v}
                                Button("Delete"){removing=true}
                            }
                        }
                    }.frame(width:226)
                }.padding(12).frame(maxHeight:.infinity).background(ivory.opacity(0.89))
            }
        }.clipShape(RoundedRectangle(cornerRadius:6))
    }
    func stamp(_ v:Visit,_ i:Int,_ size:CGSize)->some View {
        let point = v.position(slot:i,in:size,drag:moving==v.id ? drag:.zero)
        let active = current?.id==v.id
        return Mark(visit:v).frame(width:176,height:88)
            .overlay(alignment:.topLeading){
                if active { Circle().fill(rust).frame(width:7,height:7).offset(x:1,y:1) }
            }
            .contentShape(Rectangle())
            .rotationEffect(.degrees(v.tilt))
            .modifier(Strike(event:model.impact==v.id ? v.id:nil))
            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.named("spread")).onChanged{ value in
                selected=v.id;moving=v.id;drag=value.translation;removing=false
            }.onEnded{ value in
                update(v){$0.place(slot:i,in:size,drag:value.translation)}
                moving=nil;drag = .zero
            })
            .position(point)
            .zIndex(moving==v.id ? 2:active ? 1:0)
    }
    func update(_ v:Visit,_ change:(inout Visit)->Void){
        if let i = model.book.rows.firstIndex(where:{$0.id==v.id}) {change(&model.book.rows[i])}
    }
    func flip(_ direction:Int){
        removing=false
        if reduce { page=index+direction;return }
        guard turn==0 else{return}
        withAnimation(.easeIn(duration:0.16),completionCriteria:.logicallyComplete){
            turn=Double(direction)*82
        } completion:{
            page=max(0,index+direction)
            turn = -turn
            withAnimation(.easeOut(duration:0.18)){turn=0}
        }
    }
    func commit(_ v:Visit){
        guard v.valid else{return}
        var next = book
        let fresh = !next.rows.contains{$0.id==v.id}
        if let i=next.rows.firstIndex(where:{$0.id==v.id}) {next.rows[i]=v}
        else {next.rows.append(v)}
        next.draft=nil
        guard (try? next.encode()) != nil else {message="Storage full. Shorten the visit.";return}
        selected=v.id;page=(next.ordered.firstIndex{$0.id==v.id} ?? 0)/4
        model.book=next
        if fresh && !reduce {
            model.impact=v.id
            Task {try? await Task.sleep(for:.milliseconds(680));if model.impact==v.id {model.impact=nil}}
        }
    }
    var totals:some View {
        let years = Atlas.nights(rows)
        let codes = Set(rows.map{$0.code})
        return HStack(alignment:.top,spacing:48){
            VStack(alignment:.leading,spacing:14){
                Text("\(codes.count) "+(codes.count==1 ? "country":"countries")).font(.title2.bold())
                ForEach(Atlas.groups.keys.sorted(),id:\.self){ area in
                    let n = Atlas.regions.filter{$0.1==area && codes.contains($0.0)}.count
                    HStack {Text(area);Spacer();Text(String(n)).bold()}.padding(.bottom,5).overlay(alignment:.bottom){Rectangle().fill(teal.opacity(0.3)).frame(height:1)}
                }
            }.frame(maxWidth:.infinity)
            VStack(alignment:.leading,spacing:14){
                Text("Nights away").font(.title2.bold())
                ScrollView {
                    if years.isEmpty {Text("Only day visits so far.")}
                    ForEach(years.keys.sorted(by:>),id:\.self){ year in
                        let n = years[year] ?? 0
                        HStack {Text(String(year));Spacer();Text("\(n) "+(n==1 ? "night":"nights")).bold()}.padding(.vertical,6)
                    }
                }
                Text("Each night counts once. Departure day is excluded.").italic()
            }.frame(maxWidth:.infinity)
        }.padding(28)
    }
    func export(){
        let data = Data(Atlas.csv(rows).utf8)
        Task {
            do { _ = try await DM.saveFile(name:"Stamp Album.csv",data:data) }
            catch {message="List wasn’t saved. Try again."}
        }
    }
}
