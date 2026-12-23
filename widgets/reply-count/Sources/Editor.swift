import SwiftUI
import DockMagicKit

struct TagStyle:ButtonStyle {
    var active = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold)).padding(.horizontal,10).padding(.vertical,7)
            .foregroundStyle(active ? paper : ink)
            .background(RoundedRectangle(cornerRadius:5).fill(active ? pine : Color(red:1,green:0.98,blue:0.9)).shadow(color:ink.opacity(0.4),radius:1,y:2))
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}
struct Editor:View {
    @Binding var party:Party
    @State var deleting = false
    var h:House { party.draft ?? House() }
    func field(_ title:String,_ key:WritableKeyPath<House,String>)->some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).bold()
            TextField("",text:Binding(get:{h[keyPath:key]},set:{ party.draft?[keyPath:key] = $0 }))
                .textFieldStyle(.plain).padding(5).background(.white.opacity(0.8)).overlay(alignment:.bottom){ Rectangle().fill(ink.opacity(0.45)).frame(height:1) }
        }
    }
    var body:some View {
        let exists = party.houses.contains{$0.id == h.id}
        VStack(alignment:.leading,spacing:6) {
            Text(exists ? "Edit household" : "New household").font(.title.bold())
            field("Household",\.name)
            HStack { field("Adults invited",\.invited); field("Children invited",\.kids) }
            HStack {
                ForEach(Reply.allCases,id:\.self) { r in
                    Button(r.rawValue) {
                        if !r.attending { party.draft?.needs.removeAll { $0.key.isEmpty } }
                        party.draft?.reply = r
                        if r.attending {
                            if h.adults.isEmpty { party.draft?.adults = h.invited }
                            if h.children.isEmpty { party.draft?.children = h.kids }
                        }
                    }.buttonStyle(TagStyle(active:r == h.reply))
                }
            }
            if h.reply.attending {
                HStack { field("Adults coming",\.adults); field("Children coming",\.children) }
                NeedEditor(party:$party)
            }
            Spacer(minLength:0)
            if let issue = h.issue { Text(issue).foregroundStyle(redInk) }
            HStack {
                if deleting {
                    Button("Delete this household") {
                        party.houses.removeAll{$0.id == h.id}
                        party.draft = nil
                    }.foregroundStyle(redInk)
                    Button("Keep"){ deleting = false }
                } else {
                    if exists { Button("Delete…"){ deleting = true } }
                    Spacer()
                    Button("Cancel"){ party.draft = nil }
                    Button("Pin card"){
                        var updated = party
                        updated.houses.removeAll{$0.id == h.id}
                        updated.houses.insert(h,at:0)
                        updated.draft = nil
                        party = updated
                    }.buttonStyle(TagStyle(active:true)).disabled(h.issue != nil).opacity(h.issue == nil ? 1 : 0.45)
                }
            }
        }.padding(14).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
    }
}
struct PickerPage:View {
    @Binding var party:Party
    @Binding var open:Bool
    @State var month:Date
    var body:some View {
        let first = cal.dateInterval(of:.month,for:month)?.start ?? month
        let start = cal.component(.weekday,from:first)-1
        VStack(spacing:12) {
            Text("Reply deadline").font(.title.bold())
            HStack {
                Button("Previous") { month = cal.date(byAdding:.month,value:-1,to:first) ?? month }
                Text(dateText(month,"MMMM yyyy")).font(.headline).frame(width:165)
                Button("Next") { month = cal.date(byAdding:.month,value:1,to:first) ?? month }
            }
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(55)),count:7),spacing:8) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).bold()}
                ForEach(0..<42,id:\.self) { i in
                    if let d = cal.date(byAdding:.day,value:i-start,to:first), cal.isDate(d,equalTo:first,toGranularity:.month) {
                        Button {
                            party.due = cal.dateComponents([.year,.month,.day],from:d)
                            open = false
                        } label: { Text(String(i-start+1)).monospacedDigit().frame(width:29,height:16) }.buttonStyle(TagStyle(active:party.date.map{cal.isDate($0,inSameDayAs:d)} ?? false))
                    } else { Color.clear.frame(height:30) }
                }
            }
            HStack {
                if party.due != nil { Button("Clear deadline"){ party.due = nil; open = false } }
                Button("Cancel"){ open = false }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
    }
}

struct NeedEditor:View {
    @Binding var party:Party
    @State private var removing:Int?
    @FocusState private var focus:Int?
    var rows:[Need] { party.draft?.needs ?? [] }

    func change(_ index:Int, _ edit:(inout Need)->Void) {
        var values = rows
        guard values.indices.contains(index) else { return }
        edit(&values[index])
        party.draft?.needs = values
    }

    var body:some View {
        HStack(alignment:.top,spacing:12) {
            VStack(alignment:.leading,spacing:6) {
                Text("Dietary needs").bold()
                Button("+ Add need") {
                    removing = nil
                    party.draft?.needs.append(Need(name:""))
                    focus = rows.indices.last
                }
            }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing:5) {
                        if rows.isEmpty { Text("Add a name and set the number of guests.").padding(10) }
                        ForEach(rows.indices,id:\.self) { i in
                            let row = rows[i]
                            HStack(spacing:5) {
                                TextField("Need name",text:Binding(get:{ rows.indices.contains(i) ? rows[i].name : "" }, set:{ value in change(i){$0.name = value} }))
                                    .focused($focus,equals:i).textFieldStyle(.plain).padding(.leading,7)
                                if removing == i {
                                    Button("Remove need") {
                                        focus = nil
                                        if rows.indices.contains(i) { party.draft?.needs.remove(at:i) }
                                        removing = nil
                                    }
                                    Button("Keep"){ removing = nil }
                                } else {
                                    Button("−"){ change(i){$0.step(-1)} }.disabled(row.count <= 1).accessibilityLabel("Decrease count")
                                    Text(String(row.count)).monospacedDigit().bold().frame(minWidth:25)
                                    Button("+"){ change(i){$0.step(1)} }.disabled(row.count >= 999999).accessibilityLabel("Increase count")
                                    Button("Remove"){ removing = i }
                                }
                            }.padding(4).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:7)).id(i)
                        }
                    }
                }.onChange(of:rows.count) { old,new in
                    if new > old { proxy.scrollTo(new-1,anchor:.bottom); focus = new-1 }
                }
            }
        }.frame(minHeight:80,maxHeight:98)
    }
}
