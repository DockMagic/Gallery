import SwiftUI
import DockMagicKit

struct Lantern:ButtonStyle {
    var primary = false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,11).frame(minHeight:30)
            .foregroundStyle(primary ? Color.ink : Color.peach)
            .background(primary ? Color.peach : Color(hex:0x413653),in:Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}
extension View {
    func insetPanel()->some View {
        padding(12).background(Color(hex:0x2a2746),in:RoundedRectangle(cornerRadius:15))
    }
}
struct Village:View {
    let c:PopupContext
    @ObservedObject var shelf = Shelf.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var page = 0
    @State var selected:UUID?
    @State var picking = false
    @State var removing = false
    @State var month:Int?
    @State var notice = ""
    var n:Int { shelf.today }
    var book:Book {
        guard c.isPreview else {return shelf.book}
        if c.previewExample == "More people" {var sample = Book.example(n); sample.people += ["Riley","Kai","Nora"].map{Friend(name:$0,rhythm:.monthly)}; return sample}
        return ![.empty,.loading,.failed].contains(c.previewState) ? Book.example(n) : Book()
    }
    func draftBinding<T>(_ key:WritableKeyPath<Draft,T>,_ fallback:T)->Binding<T>{
        Binding(get:{c.isPreview ? fallback : shelf.book.draft?[keyPath:key] ?? fallback},set:{v in shelf.change{$0.draft?[keyPath:key] = v}})
    }
    func open(_ draft:Draft?){
        picking = false
        month = nil
        notice = ""
        shelf.change{$0.draft = draft}
    }
    var body:some View {
        let b = book
        let list = b.ordered(n)
        let failed = c.isPreview ? c.previewState == .failed : !shelf.ready && !shelf.error.isEmpty
        let busy = c.isPreview ? c.previewState == .loading : !shelf.ready && !failed
        let person = list.first{$0.id==selected} ?? (c.previewExample == "Conversation" ? list.first : nil)
        let cal = picking || c.previewExample == "Calendar"
        let empty = list.isEmpty && b.draft == nil
        VStack(spacing:0) {
            skyline(b,empty:empty,cal:cal)
            VStack(alignment:.leading,spacing:11){
                if !c.isPreview && shelf.ready && !shelf.error.isEmpty {
                    HStack { Text(shelf.error); Button("Retry"){shelf.save()} }.foregroundStyle(Color.peach)
                }
                if failed || busy || empty {
                    VStack(spacing:16){
                        Text(failed ? "Let’s try again" : busy ? "Opening your list" : "Who’s on your mind?")
                            .font(.system(size:23,weight:.medium,design:.serif))
                        Text(failed ? "Your saved list couldn’t be opened.\nIt’s still safely in place." : busy ? "Finding your notes and dates." : "Add someone you’d like to keep in touch with.\nTheir window will glow when you talk.")
                            .foregroundStyle(Color.mist).multilineTextAlignment(.center).lineSpacing(4)
                        if failed {Button("Try again"){Task {await shelf.load()}}.buttonStyle(Lantern(primary:true))}
                        else if !busy {Button("Add a person"){open(Draft())}.buttonStyle(Lantern(primary:true))}
                    }.frame(maxWidth:.infinity,maxHeight:.infinity)
                } else {
                    if cal { ScrollView {calendar(b.draft?.day ?? n)} }
                    else if c.previewExample == "New person" {editor(Draft(day:n),b)}
                    else if let d = b.draft {editor(d,b)}
                    else if let p = person {detail(p)}
                    else {
                        HStack {
                            Text("Your people").font(.title2.bold())
                            Spacer()
                            Button("+  Add person"){open(Draft())}.buttonStyle(Lantern(primary:true))
                        }
                        ScrollView {
                            LazyVStack(spacing:6) {
                                ForEach(list){ p in
                                    HStack(spacing:10) {
                                        Button { selected = p.id; page = b.page(for:p.id) } label:{
                                            VStack(alignment:.leading,spacing:2){
                                                HStack {
                                                    Text(p.name).font(.system(size:17,weight:.semibold,design:.rounded)).lineLimit(1)
                                                    Image(systemName:"chevron.right").font(.caption)
                                                }
                                                Text(p.sleeping(n) ? "Snoozed until "+Day.label(p.until ?? n) : p.rhythm.rawValue+"  ·  "+p.age(n)).foregroundStyle(Color.peach).font(.system(size:12,weight:.medium))
                                                if let note = p.last?.note,!note.isEmpty {Text(note).lineLimit(2).foregroundStyle(Color.mist).font(.system(size:13))}
                                            }.frame(maxWidth:.infinity,alignment:.leading).contentShape(Rectangle())
                                        }.buttonStyle(.plain)
                                        Button("Log talk"){page = book.page(for:p.id); open(Draft(target:p.id,day:n))}.buttonStyle(Lantern(primary:p.id==list.first?.id && !p.sleeping(n)))
                                    }.padding(.horizontal,12).padding(.vertical,8)
                                        .background(Color(hex:0x2a2746),in:RoundedRectangle(cornerRadius:15))
                                }
                            }
                        }.overlay(alignment:.bottom) {
                            if list.count > 4 {
                                LinearGradient(colors:[.clear,.ink.opacity(0.88)],startPoint:.top,endPoint:.bottom)
                                    .frame(height:12).allowsHitTesting(false)
                            }
                        }
                    }
                }
            }.padding(.horizontal,16).padding(.vertical,12).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }.background(Color.ink).foregroundStyle(.white).font(.system(size:14,design:.rounded)).buttonStyle(Lantern())
        .environment(\.locale,Locale(identifier:"en_US"))
    }
    func skyline(_ b:Book,empty:Bool,cal:Bool)->some View {
        let last = max(0,b.people.count-1)/5
        let current = min(last,page)
        let houses = b.houses(page:current)
        let interactive = b.draft == nil && !cal && c.previewExample != "New person"
        return VStack(spacing:0) {
            Landscape(people:houses,now:n,pulse:c.isPreview ? nil : shelf.warmth)
                .frame(height:empty ? 262 : 102)
                .overlay(alignment:.top){
                    HStack {
                        Text(cal ? "Choose a date" : "Keep Close")
                            .font(.system(size:empty ? 25 : 20,weight:.semibold,design:.serif)).shadow(radius:4)
                        Spacer()
                        if last>0 && interactive {
                            Button("‹"){page = current == 0 ? last : current-1}.accessibilityLabel("Previous houses")
                            Text("\(current+1) of \(last+1)").font(.caption.bold())
                            Button("›"){page = current == last ? 0 : current+1}.accessibilityLabel("Next houses")
                        }
                    }.padding(.horizontal,16).padding(.top,5)
                }
            if interactive && !houses.isEmpty {
                HStack(spacing:0) {
                    ForEach(houses){ p in
                        Button {
                            selected = p.id
                            removing = false
                        } label:{
                            Text(p.name).font(.system(size:12,weight:.semibold,design:.rounded))
                                .lineLimit(1).minimumScaleFactor(0.85)
                                .foregroundStyle(Color.peach).padding(.horizontal,3)
                                .frame(maxWidth:.infinity,minHeight:22).contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }
            }
        }
    }
    func detail(_ p:Friend)->some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Button("‹  Everyone"){selected = nil; removing = false}
                Spacer()
                Button("Edit"){open(Draft(target:p.id,editing:true,name:p.name,rhythm:p.rhythm))}
                Button("Log talk"){page = book.page(for:p.id); open(Draft(target:p.id,day:n))}.buttonStyle(Lantern(primary:true))
            }
            ScrollView {
                VStack(alignment:.leading,spacing:10) {
                    Text(p.name).font(.title.bold()).fixedSize(horizontal:false,vertical:true)
                    Text(p.rhythm.rawValue+"  ·  "+p.age(n)).foregroundStyle(Color.peach)
                    HStack {
                        Button(p.sleeping(n) ? "End snooze" : "Snooze 7 days"){
                            shelf.change{b in
                                if let i = b.people.firstIndex(where:{$0.id==p.id}) {b.people[i].until = p.sleeping(n) ? nil : n+7}
                            }
                        }
                        if p.sleeping(n){Text("Until "+Day.label(p.until ?? n)).foregroundStyle(Color.mist)}
                    }
                    if p.talks.isEmpty {Text("Your first conversation will appear here.").foregroundStyle(Color.mist).insetPanel()}
                    ForEach(p.talks.indices,id:\.self){i in
                        let t = p.talks[i]
                        VStack(alignment:.leading,spacing:5){
                            Text(Day.label(t.day)).foregroundStyle(Color.peach).font(.callout.bold())
                            Text(t.note.isEmpty ? "No note" : t.note).fixedSize(horizontal:false,vertical:true)
                        }.frame(maxWidth:.infinity,alignment:.leading).insetPanel()
                    }
                    if removing {
                        Text("Remove this person and all their notes?")
                        HStack {
                            Button("Keep"){removing = false}
                            Button("Remove permanently"){
                                shelf.change{$0.people.removeAll{$0.id==p.id}}
                                selected = nil
                                removing = false
                            }
                        }
                    } else {Button("Remove person"){removing = true}}
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
        }
    }
    func editor(_ d:Draft,_ b:Book)->some View {
        let log = d.target != nil && !d.editing
        let name = b.people.first{$0.id==d.target}?.name ?? ""
        return ScrollView {
            VStack(alignment:.leading,spacing:12) {
                Text(log ? "Talk with "+name : d.editing ? "Edit person" : "Add a person").font(.title2.bold())
                if !log {
                    TextField("Name or nickname",text:draftBinding(\.name,"")).textFieldStyle(.plain).insetPanel()
                    HStack(spacing:4) {
                        ForEach(Rhythm.allCases,id:\.self){ r in
                            Button(r.rawValue){shelf.change{$0.draft?.rhythm = r}}.buttonStyle(Lantern(primary:d.rhythm==r))
                        }
                    }
                    Text("Every \(d.rhythm.days) days").foregroundStyle(Color.mist)
                }
                if !d.editing {
                    HStack {
                        Button(d.day.map{Day.label($0)} ?? "Add last conversation"){picking = true; month = d.day ?? n}
                        if !log && d.day != nil { Button("Clear date"){shelf.change{$0.draft?.day = nil; $0.draft?.note = ""}} }
                    }
                    if d.day != nil || log {
                        TextField("What did you talk about? (optional)",text:draftBinding(\.note,""),axis:.vertical).lineLimit(2...6).textFieldStyle(.plain).insetPanel()
                    }
                }
                if !notice.isEmpty {Text(notice).foregroundStyle(Color.peach)}
                HStack {
                    Button("Cancel"){open(nil)}
                    Spacer()
                    Button(log ? "Log conversation" : "Save person"){
                        let previous = shelf.book
                        var copy = previous
                        guard copy.commit(Day.today) else {notice = "Enter a name and choose today or an earlier date."; return}
                        shelf.change{$0 = copy}
                        if shelf.book.draft == nil {
                            page = copy.page(for:d.target ?? copy.people.last?.id)
                            if let event = copy.warming(for:d,previous:previous,today:n) {
                                if reduce { shelf.warmth = nil }
                                else { shelf.warm(event) }
                            }
                            notice = ""
                        }
                    }.buttonStyle(Lantern(primary:true)).keyboardShortcut(.defaultAction)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
    }
    func calendar(_ chosen:Int)->some View {
        let date = Day.date(month ?? chosen)
        let cal = Day.calendar
        let first = cal.dateInterval(of:.month,for:date)?.start ?? date
        let offset = cal.component(.weekday,from:first)-1
        let start = Day.number(first,zone:cal.timeZone)
        let length = cal.range(of:.day,in:.month,for:first)?.count ?? 30
        return VStack(spacing:10){
            HStack {
                move("«",-12,first)
                move("‹",-1,first)
                Text(Day.label(start,month:true)).font(.headline).frame(maxWidth:.infinity)
                move("›",1,first)
                move("»",12,first)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:6){
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).foregroundStyle(Color.mist)}
                ForEach(0..<42,id:\.self){i in
                    let day = start+i-offset
                    if i>=offset && i<length+offset {
                        Button {choose(day)} label:{
                            Text(String(i-offset+1)).frame(width:34,height:34)
                            .background(chosen==day ? Color.peach : Color.ink,in:Circle())
                            .foregroundStyle(chosen==day ? Color.ink : .white)
                        }.buttonStyle(.plain).disabled(day>n).opacity(day>n ? 0.28 : 1)
                    } else {Color.clear.frame(height:34)}
                }
            }.insetPanel()
            HStack {Button("Back"){picking = false}; Spacer(); Button("Today"){choose(n)}.buttonStyle(Lantern(primary:true))}
        }
    }
    func move(_ label:String,_ delta:Int,_ date:Date)->some View {
        let target = Day.number(Day.calendar.date(byAdding:.month,value:delta,to:date) ?? date,zone:Day.calendar.timeZone)
        let valid = target >= -25567 && target <= n
        return Button(label){month = target}.disabled(!valid).opacity(valid ? 1 : 0.3)
            .accessibilityLabel((delta<0 ? "Previous " : "Next ")+(abs(delta)==1 ? "month" : "year"))
    }
    func choose(_ day:Int){shelf.change{$0.draft?.day = day}; picking = false}
}
