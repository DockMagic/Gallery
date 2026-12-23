import SwiftUI
import DockMagicKit

struct Page:View {
    let c:PopupContext
    @ObservedObject var model = Ledger.shared
    @State var tab = "Marks"; @State var name = ""; @State var date = ""; @State var other = ""; @State var message = ""; @State var birthday = ""
    @State var age = 0.5
    var mode:String {c.previewExample ?? tab}
    var book:Book { c.isPreview ? (c.previewState == .empty ? Book():Book.example):model.book }
    var child:Child? {book.children.first {$0.name == name} ?? book.children.first}
    var failed:Bool {c.isPreview ? c.previewState == .failed:model.failed}
    var loading:Bool {c.isPreview ? c.previewState == .loading:!model.ready}
    func action(_ label:String,_ active:Bool = false,_ run:@escaping ()->Void)->some View {
        Button(action:run) {
            Text(label).font(.system(size:13,weight:.semibold,design:.rounded))
                .foregroundStyle(active ? Color.white:teal).padding(.horizontal,10).frame(height:30)
                .background(active ? teal:teal.opacity(0.09),in:RoundedRectangle(cornerRadius:6))
        }.buttonStyle(.plain)
    }
    var body:some View {
        HStack(spacing:0) {
            ZStack {
                Color(red:0.52,green:0.68,blue:0.63)
                HStack(spacing:0) {
                    ForEach(0..<11,id:\.self) {_ in Rectangle().fill(.white.opacity(0.12)).frame(width:2).frame(maxWidth:.infinity)}
                }
                ZStack {
                    Jamb(trim:22)
                    if !loading, !failed,let child {frameMarks(child)}
                    else {
                        VStack {
                            Text(failed ? "Marks unavailable":loading ? "Reading marks":"First mark").font(hand(16))
                            Pencil().stroke(ink.opacity(0.55)).frame(width:104,height:3)
                            if !loading && !failed {Text("Name & date").font(hand(13)).opacity(0.65)}
                        }.padding(.leading,24)
                    }
                }.frame(width:180).shadow(color:.black.opacity(0.35),radius:5,x:3)
            }.frame(width:216)
            VStack(alignment:.leading,spacing:13) {
                Text("Height Marks").font(hand(25))
                if failed || loading || (child == nil && mode != "Add") {Spacer(minLength:0)}
                if failed || loading {
                    Text(failed ? (model.ready && !c.isPreview ? "Changes are in memory only. Check storage and retry before quitting.":"Couldn’t read the marks. Saved data is untouched."):"Reading your doorframe…")
                    if failed {action("Retry",true){if model.ready {model.flush()} else {model.reload()}}}
                } else {
                    HStack {
                        ForEach(["Marks","Add","Compare"],id:\.self) { item in
                            action(item,mode == item){
                                tab = item; message = ""
                                if item == "Add", book.draft.date.isEmpty {update(\.date,Day.today)}
                            }
                        }
                    }
                    if mode == "Add" {form}
                    else if let child {
                        chooser(child,false)
                        if mode == "Compare" {comparison(child)} else {detail(child)}
                    } else {
                        Text("A fresh coat of paint").font(hand(18))
                        Text("Add a name, date and height to make the first pencil mark.")
                        action("Add a measurement",true){tab = "Add"; if book.draft.date.isEmpty {update(\.date,Day.today)}}
                    }
                    if !message.isEmpty {Text(message).font(.system(size:12)).foregroundStyle(rust)}
                }
                Spacer(minLength:0)
            }.font(.system(size:14,design:.rounded)).padding(20).frame(maxWidth:.infinity,alignment:.leading)
            .background(paper)
        }.onAppear {if !c.isPreview {model.today = Day.today}}.foregroundStyle(ink).environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
    }
    func chooser(_ selected:Child,_ second:Bool)->some View {
        Menu {
            ForEach(book.children.filter{ !second || $0.name != child?.name},id:\.name){ person in
                Button(person.name){
                    if second {other = person.name} else {name = person.name; date = "";birthday = ""}
                    message = ""
                }
            }
        } label:{
            HStack {Text(selected.name).font(hand(17)).lineLimit(1); Spacer(); Image(systemName:"chevron.down")}
                .padding(.horizontal,8).frame(height:32).background(teal.opacity(0.09),in:RoundedRectangle(cornerRadius:4))
        }.menuStyle(.borderlessButton).menuIndicator(.hidden)
    }
    func frameMarks(_ person:Child)->some View {
        let rows = person.marks.sorted {$0.cm == $1.cm ? $0.date > $1.date:$0.cm > $1.cm}
        let i = rows.firstIndex {$0.date == (date.isEmpty ? person.marks.last?.date:date)} ?? 0
        let start = max(0,min(i-3,rows.count-7))
        return GeometryReader { geo in
            let step = geo.size.height/CGFloat(min(7,rows.count))
            ForEach(start..<min(rows.count,start+7),id:\.self) { j in
                let m = rows[j]
                VStack(alignment:.leading,spacing:1) {
                    Text(number(m.cm)+" cm").font(hand(15))
                    LineMark(fresh:!c.isPreview && model.stroke == person.name+m.date,color:j == i ? teal:ink).id(m.date+model.stroke)
                    Text(Day.label(m.date)).font(hand(12))
                }.foregroundStyle(j == i ? teal:ink).padding(.horizontal,6).frame(width:120,height:55,alignment:.leading)
                .background(j == i ? Color.yellow.opacity(0.23):.clear)
                .rotationEffect(.degrees(j%2 == 0 ? -1:1)).position(x:105,y:(CGFloat(j-start)+0.5)*step)
            }
        }.contentShape(Rectangle()).gesture(DragGesture(minimumDistance:0).onChanged { g in
            let y = min(429,max(0,g.location.y))
            let idx = g.translation == .zero ? start+Int(y/430*CGFloat(min(7,rows.count))):Int(y/430*CGFloat(rows.count))
            if rows.indices.contains(idx) {date = rows[idx].date;tab = "Marks";message = ""}
        })
    }
    @ViewBuilder func detail(_ p:Child)->some View {
        let i = p.marks.firstIndex{$0.date == date} ?? p.marks.count-1
        if p.marks.indices.contains(i) {
            let m = p.marks[i]
            HStack {
                Text(number(m.cm)+" cm").font(.system(size:30,weight:.bold,design:.rounded))
                Spacer()
                Text(Day.label(m.date)).font(hand(14))
            }
            if i>0,let annual = m.annual(p.marks[i-1]) {
                let prev = p.marks[i-1]
                Text(change(p,i)+" in \(Day.days(prev.date,m.date)) days").foregroundStyle(teal).bold()
                Text(number(annual,sign:true)+" cm per year")
                if Day.late(prev.date,m.date) {Text("Over six months between marks").foregroundStyle(rust)}
            } else {Text("First mark")}
            if i == p.marks.count-1 && Day.late(m.date,model.today) {Label("Last mark over six months ago",systemImage:"clock.fill").foregroundStyle(rust)}
            HStack {
                if i>0 {action("Earlier"){date = p.marks[max(0,i-1)].date}}
                Text("\(i+1) of \(p.marks.count)")
                if i+1<p.marks.count {action("Later"){date = p.marks[i+1].date}}
            }
            Text(book.children.count > 2 ? "Drag to read marks. Scroll the Dock tile for more children." : "Drag along the frame to read past marks.").font(.system(size:12))
        }
    }
    func update<T>(_ key:WritableKeyPath<Draft,T>,_ value:T) {
        var b = book; b.draft[keyPath:key] = value; guard b.encode() != nil else {message = "Storage full. Shorten the entry.";return}; model.update(b);message = ""
    }
    func field(_ label:String,_ key:WritableKeyPath<Draft,String>)->some View {
        TextField(label,text:Binding(get:{book.draft[keyPath:key]},set:{update(key,$0)})).textFieldStyle(.plain).padding(6).background(.white.opacity(0.6)).overlay(alignment:.bottom){Rectangle().fill(teal.opacity(0.4)).frame(height:1)}
    }
    func calendarField(_ label:String,_ value:String,hidden:Bool = false,save:@escaping (String)->Void)->some View {
        let today = Day.parse(Day.today) ?? Date()
        let date = Binding<Date>(get:{min(today,Day.parse(value) ?? today)},set:{save(Day.format($0))})
        return HStack {
            if !hidden {Text(label);Spacer()}
            DatePicker(label,selection:date,in:...today,displayedComponents:.date)
                .labelsHidden().datePickerStyle(.compact).tint(teal)
                .environment(\.timeZone,Day.calendar.timeZone)
        }.padding(4).background(.white.opacity(0.6)).overlay(alignment:.bottom){Rectangle().fill(teal.opacity(0.4)).frame(height:1)}
    }
    var form:some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                field("Name",\.name)
                if !book.children.isEmpty {
                    Menu("Existing") {
                        ForEach(book.children,id:\.name){p in Button(p.name){update(\.name,p.name);update(\.birth,p.birth ?? "")}}
                    }.menuStyle(.borderlessButton).fixedSize()
                }
            }
            calendarField("Measured",book.draft.date) {update(\.date,$0)}
            HStack {
                Toggle("Born",isOn:Binding(get:{!book.draft.birth.isEmpty},set:{ enabled in
                    update(\.birth,enabled ? (Day.parse(book.draft.date) == nil ? Day.today:book.draft.date) : "")
                })).toggleStyle(.checkbox).tint(teal)
                Spacer()
                if book.draft.birth.isEmpty {Text("Optional").font(.caption)}
                calendarField("Birth date",book.draft.birth,hidden:true) {update(\.birth,$0)}
                    .disabled(book.draft.birth.isEmpty)
            }
            HStack {
                action("cm",!book.draft.feet){units(false)}
                action("Feet & inches",book.draft.feet){units(true)}
            }
            HStack {
                field(book.draft.feet ? "Feet":"Height in cm",\.value)
                if book.draft.feet {field("Inches",\.inches)}
            }
            action("Draw mark",true){
                var b = book
                let d = b.draft
                if let error = b.add(today:Day.today){message = error;return}
                guard b.encode() != nil else {message = "Storage full. Mark not added.";return}
                name = b.children.first?.name ?? "";date = d.date
                model.stroke = name+date
                model.update(b);message = "";tab = "Marks"; model.endStroke()
            }
        }
    }
    func units(_ feet:Bool) {
        guard feet != book.draft.feet else {return}
        update(\.feet,feet);update(\.value,"");update(\.inches,"")
    }
    @ViewBuilder func comparison(_ a:Child)->some View {
        let rest = book.children.filter{$0.name != a.name}
        if a.birth == nil {
            Text("Add a birth date to compare ages.")
            calendarField("Born",birthday) {birthday = $0}.onAppear {if birthday.isEmpty {birthday = a.marks.first?.date ?? Day.today}}
            action("Save birth date",true){
                guard Day.parse(birthday) != nil,birthday <= (a.marks.first?.date ?? "") else {message = "Check birth date and earliest mark.";return}
                var b = book
                if let i = b.children.firstIndex(of:a){b.children[i].birth = birthday;model.update(b);birthday = "";message = ""}
            }
        } else if let b = rest.first(where:{$0.name == other}) ?? rest.first {
            chooser(b,true)
            if b.birth == nil {Text("Select the second child in the top menu to add their birth date.")}
            else {
                let x = a.ages, y = b.ages
                let lo = max(x.first ?? 0,y.first ?? 0), hi = min(x.last ?? 0,y.last ?? 0)
                let days = lo+Int((Double(hi-lo)*age).rounded())
                if lo <= hi,let l = a.height(at:days),let r = b.height(at:days) {
                    Text("At \(days) days old").bold()
                    if hi > lo {Slider(value:$age).tint(teal)}
                    result(a,l,!x.contains(days))
                    result(b,r,!y.contains(days))
                    Text("≈ Estimated between recorded heights.").font(.system(size:12))
                } else {Text("No shared age yet. Add marks covering the same ages.")}
            }
        } else {Text("Add a second child to compare heights at the same age.")}
    }
    func result(_ p:Child,_ h:Double,_ estimate:Bool)->some View {
        HStack {Text(p.name).lineLimit(1);Spacer();Text((estimate ? "≈ ":"")+number(h)+" cm").bold().fixedSize()}
    }
}
