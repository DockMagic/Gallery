import SwiftUI
import DockMagicKit

struct Stamp:ButtonStyle {
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:12,weight:.bold,design:.rounded))
            .padding(.horizontal,9).frame(minHeight:27)
            .foregroundStyle(paper)
            .background(RoundedRectangle(cornerRadius:5).strokeBorder(gold,lineWidth:1).background(pine,in:RoundedRectangle(cornerRadius:5)).overlay(RoundedRectangle(cornerRadius:5).fill(configuration.isPressed ? ink:.clear)).shadow(color:.black.opacity(0.23),radius:1,y:2))
    }
}
struct Photo:View {
    let key:String
    @State var pic:NSImage?
    @State var failed = false
    var body:some View {
        Group {
            if let pic {Image(nsImage:pic).resizable().scaledToFit()}
            else {Text(failed ? "Photo unavailable":"Loading photo")}
        }.task(id:key){
            pic = nil
            failed = false
            if let data = try? await DM.dataGet(key){pic = NSImage(data:data)}
            failed = pic == nil
        }
    }
}
struct Counter:View {
    let c:PopupContext
    @ObservedObject var m = Store.shared
    @State var query = ""
    @State var opened:UUID?
    @State var deleting:UUID?
    @State var calendarOpen = false
    @State var zoom:String?
    @State var confirmDiscard = false
    @State var hover = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var book:Book {
        if !c.isPreview {return m.book}
        if c.previewExample == "New slip" {return Book(draft:Slip())}
        return c.previewState == .empty ? Book():Book.demo(m.now)
    }
    var body:some View {
        let b = book
        let status = state(c.isPreview,c.previewState,m.status)
        let rows = b.sorted(m.now,query)
        let active = b.slips.filter{$0.next(m.now) != nil}
        HStack(spacing:12){
            VStack(spacing:10){
                Text("Return\nSpike").font(.system(size:34,weight:.black,design:.serif)).italic().multilineTextAlignment(.center)
                Spike(count:status.isEmpty ? active.count:0,lift:hover,urgent:b.sorted(m.now).first?.next(m.now)?.urgent(m.now) == true,event:m.motion)
                    .frame(width:144,height:180).onHover{hover = $0}
                if status.isEmpty {
                    Text(active.isEmpty ? "No active slips":"\(active.count) active slip\(active.count == 1 ? "":"s")").fontWeight(.bold)
                    Rectangle().fill(gold.opacity(0.6)).frame(height:1)
                    Text("RECOVERED").tracking(2).font(.system(size:11,weight:.bold))
                    Text(money(b.recovered)).font(.system(size:21,weight:.bold,design:.monospaced)).foregroundStyle(gold).minimumScaleFactor(0.55).lineLimit(1)
                    Spacer()
                    Button(b.muted == true ? "Alerts off":"Alerts on"){m.book.muted = b.muted != true;m.save(true)}
                    Text("Returns • 3 days early\nWarranty • 1 month early\n9 AM local time").font(.system(size:11)).multilineTextAlignment(.center)
                }
            }.foregroundStyle(paper).frame(width:154)
            VStack(spacing:8){
                if !c.isPreview {
                    if !m.warning.isEmpty || !m.alertError.isEmpty {
                        HStack{Text(m.warning.isEmpty ? m.alertError:m.warning).foregroundStyle(paper);Button("Retry"){m.save(true)}}
                    }
                }
                if !status.isEmpty {
                    message(status,status == "Loading" ? "Reading your saved slips.":"Your saved slips couldn’t be read. Editing is paused to protect them.")
                } else if let key = zoom {
                    Button("Back to slip"){zoom = nil}
                    ScrollView([.horizontal,.vertical]){Photo(key:key).frame(width:740).background(paper)}
                } else {
                    VStack(spacing:8) {
                    HStack{
                        TextField("",text:$query,prompt:Text("Search all slips").foregroundColor(ink.opacity(0.7))).padding(8).background(paper,in:RoundedRectangle(cornerRadius:5))
                        if !query.isEmpty {Button("Clear"){query = ""}}
                        Button("New slip"){m.photoError = "";calendarOpen = false;m.draft(Slip())}
                    }
                    if rows.isEmpty {
                        message(query.isEmpty ? "First purchase":"No matches",query.isEmpty ? "Choose New slip to record a purchase. Your next deadline will sit on top.":"Try the item, shop, purchase date or receipt location.")
                    } else {
                        ScrollView {
                            VStack(spacing:0){
                                Path { p in
                                    p.move(to:CGPoint(x:20,y:1))
                                    p.addLine(to:CGPoint(x:24,y:20))
                                    p.addLine(to:CGPoint(x:24,y:33))
                                    p.addLine(to:CGPoint(x:16,y:33))
                                    p.addLine(to:CGPoint(x:16,y:20))
                                    p.closeSubpath()
                                }.fill(brass).frame(height:33)
                                ForEach(rows){s in
                                    row(s)
                                        .transition(reduce ? .identity:.offset(y:-84).combined(with:.opacity))
                                }
                                Ellipse().fill(brass).frame(width:47,height:14)
                                    .frame(maxWidth:.infinity,alignment:.leading)
                            }.padding(.horizontal,5).padding(.bottom,5)
                             .animation(reduce ? nil:.spring(duration:0.45,bounce:0.16),value:rows.map(\.id))
                        }
                    }
                    }.opacity(b.draft == nil ? 1:0)
                     .allowsHitTesting(b.draft == nil)
                     .accessibilityHidden(b.draft != nil)
                     .overlay {if let draft = b.draft {editor(draft)}}
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(LinearGradient(colors:[pine,ink],startPoint:.topLeading,endPoint:.bottomTrailing))
        .foregroundStyle(ink).font(.system(size:13,design:.monospaced))
        .buttonStyle(Stamp()).textFieldStyle(.plain).tint(pine)
        .environment(\.colorScheme,.light).environment(\.locale,Locale(identifier:"en_US"))
        .onAppear{if !c.isPreview {m.tick()}}
    }
    func message(_ title:String,_ body:String)->some View {
        VStack(spacing:18){
            Text(title).font(.system(size:24,weight:.bold,design:.serif))
            rule
            Text(body).multilineTextAlignment(.center)
            if title == "Read error"{Button("Retry"){Task{await m.load()}}}
            Spacer()
            Text("RETURN SPIKE").tracking(3)
            rule
        }.padding(26).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper,in:Ticket())
    }
    var rule:some View {Rectangle().fill(ink.opacity(0.35)).frame(height:1)}
    func row(_ s:Slip)->some View {
        let due = s.next(m.now)
        let expanded = opened == s.id
        return VStack(alignment:.leading,spacing:7){
            Button {
                withAnimation(reduce ? nil:.easeOut(duration:0.22)){opened = expanded ? nil:s.id;deleting = nil}
            } label:{
                VStack(alignment:.leading,spacing:5){
                    HStack{
                        Text(s.item).font(.system(size:18,weight:.bold,design:.serif))
                        Spacer()
                        Text(money(s.total)).bold().lineLimit(1).minimumScaleFactor(0.8)
                    }
                    Text(s.shop+" • "+stamp(s.date)).font(.system(size:12))
                    rule
                    HStack{
                        if let due {
                            Text(due.kind+" • "+stamp(due.date))
                            Spacer()
                            Text(due.left(m.now)).bold()
                        } else {Text(s.returned == true ? "Returned":"Archived");Spacer()}
                        Image(systemName:expanded ? "chevron.up":"chevron.down")
                    }.foregroundStyle(due?.urgent(m.now) == true ? red:pine)
                }.contentShape(Rectangle())
            }.buttonStyle(.plain)
            if expanded {
                Text("Receipt • "+(s.location.isEmpty ? "Unspecified":s.location)).textSelection(.enabled)
                ForEach(s.deadlines,id:\.kind){d in Text(d.kind+" ends "+stamp(d.date))}
                if let key = s.photo {
                    Button{zoom = key} label:{Photo(key:key).frame(height:84)}.buttonStyle(.plain)
                }
                if deleting == s.id {
                    Text("Delete this slip and its photo?")
                    HStack{
                        Button("Delete slip"){m.change(nil,id:s.id);opened = nil;deleting = nil}
                        Button("Keep"){deleting = nil}
                    }
                } else {
                    HStack{
                        Button("Edit"){
                            var copy = s
                            copy.price = money(s.total)
                            calendarOpen = false
                            m.photoError = ""
                            m.draft(copy)
                        }
                        Button(s.returned == true ? "Undo return":"Mark returned"){
                            var copy = s
                            copy.returned = s.returned != true
                            m.change(copy,id:s.id)
                            opened = nil
                        }
                        Button("Delete"){deleting = s.id}
                    }
                }
            }
        }.padding(.leading,39).padding(.trailing,10).padding(.vertical,14)
        .frame(maxWidth:.infinity,alignment:.leading)
        .background {
            Ticket().fill(paper.gradient)
                .rotationEffect(.degrees(s.id.uuid.0.isMultiple(of:2) ? -0.7:0.8))
                .shadow(color:.black.opacity(0.46),radius:2,y:3)
        }
        .padding(.vertical,3)
        .overlay(alignment:.leading){
            ZStack {
                Rectangle().fill(brass).frame(width:8).padding(.vertical,-1)
                    .shadow(color:.black.opacity(0.35),radius:1,x:2)
                Piercing()
            }.frame(width:40)
        }
    }
    func bind<T>(_ key:WritableKeyPath<Slip,T>,_ s:Slip)->Binding<T>{
        Binding(get:{(m.book.draft ?? s)[keyPath:key]},set:{v in
            guard var copy = m.book.draft else{return}
            copy[keyPath:key] = v
            m.draft(copy)
        })
    }
    func field(_ title:String,_ key:WritableKeyPath<Slip,String>,_ s:Slip)->some View {
        HStack{
            Text(title).frame(width:124,alignment:.leading)
            TextField(title,text:bind(key,s)).labelsHidden().padding(5).background(.white.opacity(0.65))
        }
    }
    func editor(_ s:Slip)->some View {
        VStack(spacing:9){
            Text(book.slips.contains(where:{$0.id == s.id}) ? "Edit slip":"New slip").font(.system(size:22,weight:.bold,design:.serif))
            rule
            ScrollView {
                VStack(spacing:9){
                    field("Item",\.item,s)
                    field("Shop",\.shop,s)
                    field("Price",\.price,s)
                    HStack{
                        Text("Bought")
                        Spacer()
                        Button(stamp(s.date)){calendarOpen.toggle()}
                    }
                    if calendarOpen {
                        DatePicker("Bought",selection:bind(\.date,s),in:...Date(),displayedComponents:.date).datePickerStyle(.graphical).labelsHidden().background(paper)
                        Button("Done"){calendarOpen = false}
                    }
                    field("Return days",\.days,s)
                    field("Warranty mos.",\.months,s)
                    Text("Enter 0 if a window doesn’t apply.").font(.system(size:12))
                    field("Receipt at",\.location,s)
                    HStack {
                        Button(s.photo == nil ? "Choose photo":"Replace photo"){Task{await m.pick(s.id)}}
                        if s.photo != nil {Button("Remove photo"){var copy = s;copy.photo = nil;m.draft(copy)}}
                    }
                    if !m.photoError.isEmpty {Text(m.photoError).foregroundStyle(ink)}
                    if let key = s.photo {Photo(key:key).frame(height:100)}
                    if let issue = s.issue {Text(issue).foregroundStyle(ink)}
                }.padding(.bottom,5)
            }
            if confirmDiscard {Text("Discard all changes to this slip?").bold()}
            HStack{
                if confirmDiscard {
                    Button("Keep editing"){confirmDiscard = false}
                    Button("Yes, discard"){confirmDiscard = false;m.draft(nil)}
                } else {
                Button("Discard draft"){confirmDiscard = true}
                Button("Save slip"){
                    var copy = s
                    copy.cents = priceCents(s.price)
                    copy.item = s.item.trimmingCharacters(in:.whitespacesAndNewlines)
                    query = ""
                    opened = nil
                    m.change(copy,id:s.id)
                    m.draft(nil)
                }.disabled(s.issue != nil).opacity(s.issue == nil ? 1:0.5)
                }
            }
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper,in:Ticket())
    }
}
