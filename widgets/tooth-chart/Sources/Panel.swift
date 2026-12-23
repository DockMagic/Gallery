import SwiftUI
import DockMagicKit

struct Glaze:ButtonStyle {
    var selected=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(.system(size:13,weight:.bold,design:.rounded))
            .padding(.horizontal,10).frame(height:30)
            .foregroundStyle(selected ? cream:ink)
            .background(RoundedRectangle(cornerRadius:10).fill((selected ? ink:cream).gradient)
                .shadow(color:ink.opacity(0.35),radius:0,y:configuration.isPressed ? 0:2))
            .opacity(configuration.isPressed ? 0.65:1)
    }
}
struct CalendarBoard:View {
    @State var page:Day
    let low:Day, high:Day
    let choose:(Day)->Void
    let cancel:()->Void
    func shift(_ n:Int){
        let total=page.y*12+page.m-1+n
        page=Day(y:total/12,m:total%12+1,d:1)
    }
    var body:some View{
        let first=Day(y:page.y,m:page.m,d:1)
        let offset=Day.cal.component(.weekday,from:first.date ?? Date())-1
        VStack(spacing:12){
            HStack{
                Button("− Year"){shift(-12)}.disabled(page.y<=low.y)
                Button("‹"){shift(-1)}.disabled(first<=low)
                Text("\(Day.months[page.m-1]) \(String(page.y))").font(.title3.bold()).frame(width:106)
                Button("›"){shift(1)}.disabled(page.y>=high.y && page.m>=high.m)
                Button("+ Year"){shift(12)}.disabled(page.y>=high.y)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:9){
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self){Text($0).bold()}
                ForEach(0..<42,id:\.self){i in
                    let date=Day(y:page.y,m:page.m,d:i-offset+1)
                    let ok=date.valid && date>=low && date<=high
                    Button {choose(date)} label:{Text(String(date.d)).frame(width:20)}
                        .buttonStyle(Glaze(selected:date==page)).disabled(!ok).opacity(date.valid ? (ok ? 1:0.3):0)
                }
            }
            HStack{
                Button("Cancel",action:cancel)
                Spacer()
                Button("Today"){choose(.today)}.disabled(Day.today>high || Day.today<low)
            }
        }.padding(24).frame(width:430).background(Enamel(r:22))
    }
}
struct Panel:View {
    let c:PopupContext
    @ObservedObject var model=Shelf.shared
    @State var deletion:Child?
    @State var giftEdit=UUID()
    @FocusState var giftFocused:Bool
    @Environment(\.accessibilityReduceMotion) var reduced
    @State var index=14
    @State var out=true
    @State var mode=""
    @State var dateMode=""
    @State var editing:UUID?
    @State var today=Day.today
    var book:Book {c.isPreview ? (c.previewState == .empty ? Book():Book.sample):model.book}
    var status:String {c.isPreview ? (c.previewState == .loading ? "Opening":c.previewState == .failed ? "Cannot open chart":""):model.status}
    var kid:Child? { book.kids.first }
    var tooth:Memory {kid?.teeth[index] ?? Memory()}
    var day:Day? {out ? tooth.fell:tooth.came}
    func update(_ memory:Memory, fly:Bool=false,gift:Bool=false) {
        var b=book
        guard !b.kids.isEmpty else{return}
        b.kids[0].teeth[index]=memory==Memory() ? nil:memory
        model.change(b,edit:gift ? giftEdit:nil,flying:fly && !reduced ? index:nil)
    }
    func field(_ title:String,_ value:String,_ set:@escaping(String)->Void)->some View {
        TextField("",text:Binding(get:{value},set:set))
            .overlay(alignment:.leading){if value.isEmpty {Text(title).foregroundStyle(ink.opacity(0.7)).allowsHitTesting(false)}}
            .accessibilityLabel(title)
            .textFieldStyle(.plain).environment(\.colorScheme,.light).font(.system(size:15)).padding(10).background(cream,in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(ink.opacity(0.35)))
    }
    func start(_ child:Child?){
        editing=child?.id
        var b=book
        b.editingID=editing
        b.draft=child?.name ?? ""
        b.birthday=child?.birth
        model.change(b,remember:false)
        mode="form"
    }
    var form:some View {
        VStack(spacing:14){
            Text(editing==nil ? "Start a child’s chart":"Edit chart").font(.title2.bold())
            field("Name or nickname",book.draft ?? ""){value in
                var b=book;b.draft=value;model.change(b,remember:false)
            }
            HStack{
                Text("Birthday").bold()
                Spacer()
                Button(book.birthday?.label ?? "Choose date"){dateMode="Birth"}
            }
            HStack{
                if kid != nil {Button("Cancel"){
                    var b=book;b.draft=nil;b.birthday=nil;b.editingID=nil
                    model.change(b,remember:false);mode="";editing=nil
                }}
                Spacer()
                Button(editing==nil ? "Create chart":"Save changes"){
                    guard let birth=book.birthday else{return}
                    var b=book
                    let name=(b.draft ?? "").trimmingCharacters(in:.whitespacesAndNewlines)
                    if let id=editing,let i=b.kids.firstIndex(where:{$0.id==id}){
                        b.kids[i].name=name;b.kids[i].birth=birth
                    } else {b.kids.insert(Child(name:name,birth:birth),at:0)}
                    b.draft=nil;b.birthday=nil;b.editingID=nil
                    model.change(b)
                    if model.book==b {mode="";editing=nil;index=14;out=false}
                }.buttonStyle(Glaze(selected:true))
                .disabled(book.birthday==nil || (book.draft ?? "").trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
                .opacity(book.birthday==nil || (book.draft ?? "").trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? 0.45:1)
            }
        }.padding(20).frame(width:410).background(.white.opacity(0.42),in:RoundedRectangle(cornerRadius:18))
    }
    var children:some View {
        VStack{
            HStack{
                Text("Children").font(.title2.bold())
                Spacer()
                Button("Add child"){start(nil)}
                Button("Done"){mode=""}
            }
            ScrollView{
                ForEach(book.kids){child in
                    HStack{
                        Button(child.name){
                            var b=book;b.kids.removeAll{$0.id==child.id};b.kids.insert(child,at:0)
                            model.change(b,remember:false);mode="";index=14;out=false
                        }.lineLimit(1).buttonStyle(Glaze(selected:kid?.id==child.id))
                        Spacer()
                        Text(child.birth.label)
                        Button("Edit"){start(child)}
                        Button("Delete"){deletion=child}
                    }.padding(4)
                }
            }
        }
    }
    func editor(_ child:Child)->some View {
        VStack(spacing:11){
            Text(Child.position(index)).font(.system(size:21,weight:.bold,design:.rounded))
            HStack{
                ForEach([false,true],id:\.self){loss in
                    let record=loss ? tooth.fell:tooth.came
                    Button((loss ? "Fell out":"Came through")+(record==nil ? "":"  ✓")){
                        out=loss
                    }.buttonStyle(Glaze(selected:loss==out))
                }
            }
            HStack{
                Button(day?.label ?? "Choose date"){dateMode="Event"}
                if let day {
                    Text("Age · "+child.birth.age(at:day)).font(.system(size:13,weight:.medium))
                    Spacer()
                    Button("Delete"){
                        var t=tooth
                        if out {t.fell=nil;t.gift=nil}else{t.came=nil}
                        update(t)
                    }
                } else {Text("Pick a date to record this moment.")}
            }.frame(height:36)
            if out && day != nil {
                field("What did the tooth fairy leave?",tooth.gift ?? ""){s in
                    var t=tooth;t.gift=s.isEmpty ? nil:s;update(t,gift:true)
                }.focused($giftFocused)
                .onSubmit {giftFocused=false;giftEdit=UUID()}
                .onChange(of:giftFocused){_,focused in if !focused {giftEdit=UUID()} }
                .onDisappear {giftEdit=UUID()}
            } else {
                Text(tooth.fell.map{"This tooth fell out on \($0.label)."} ??
                     tooth.came.map{"This tooth came through on \($0.label)."} ??
                     "No dates recorded for this tooth yet.").frame(height:38)
            }
        }.padding(16).frame(maxWidth:.infinity).background(.white.opacity(0.48),in:RoundedRectangle(cornerRadius:18))
    }
    var calendar:some View {
        let birth=dateMode=="Birth"
        let earliest=book.kids.first(where:{$0.id==editing})?.teeth.values.compactMap{$0.came ?? $0.fell}.min()
        let low=birth ? Day(y:1,m:1,d:1):(out ? tooth.came:nil) ?? kid?.birth ?? today
        let high=birth ? earliest ?? today:(!out ? tooth.fell:nil) ?? today
        let initial=(birth ? book.birthday:day) ?? high
        return CalendarBoard(page:initial,low:low,high:min(high,today)){date in
            if birth {var b=book;b.birthday=date;model.change(b,remember:false)}
            else {
                var t=tooth
                if out {t.fell=date}else{t.came=date}
                update(t,fly:out && day==nil)
            }
            dateMode=""
        } cancel:{dateMode=""}
    }
    var body:some View {
        let active=status.isEmpty && mode.isEmpty && kid != nil
        ZStack{
            Enamel(r:26)
            VStack(spacing:12){
                HStack{
                    Text("Tooth Chart").font(.system(size:27,weight:.heavy,design:.rounded))
                    Spacer()
                    if active {Text(kid?.name ?? "").bold().lineLimit(1)
                        Button("Children"){mode="kids"}}
                    if !model.history.isEmpty && mode != "form" {
                        Button("Undo"){
                            if let previous=model.history.popLast(){model.change(previous,remember:false);mode="";editing=nil}
                        }
                    }
                }.frame(height:36)
                if !model.warning.isEmpty {
                    HStack{Text(model.warning);Button("Retry"){model.save()}}
                }
                if mode=="kids" {children}
                else {
                    Spacer(minLength:0)
                    HStack(spacing:12){
                        Smile(child:active ? kid:nil,pick:active ? index:nil){i in
                            guard active else{return}
                            giftFocused=false;giftEdit=UUID();index=i;out=tooth.came != nil || tooth.fell != nil
                        }.frame(width:395,height:172)
                        Color.clear.frame(width:80,height:107)
                    }.frame(width:487,height:172)
                    .overlay {
                        let jar=CGRect(x:407,y:32.5,width:80,height:107)
                        let count=active ? kid?.lost ?? 0:0
                        if let trip=model.flight,active,!reduced,!c.isPreview {
                            DMAnimation(c,fps:30){_ in
                                Flight(progress:trip.progress,start:Arch(w:395,h:172,focus:trip.tooth).center(trip.tooth),jar:jar,count:count,size:31,caption:true)
                            }
                        } else {
                            Flight(progress:1,start:.zero,jar:jar,count:count,size:31,caption:active)
                        }
                    }
                    if !status.isEmpty {
                        Text(status=="Opening" ? "Opening your charts":status).font(.title2.bold())
                        if status != "Opening" {Text("Saved records have been left untouched.");Button("Try again"){Task{await model.load()}}}
                    } else if active,let kid {
                        HStack(spacing:16){
                            Circle().fill(cream).frame(width:12,height:12);Text("Arrived")
                            Circle().stroke(plum,style:StrokeStyle(lineWidth:2,dash:[3])).frame(width:12,height:12);Text("Missing")
                            Circle().fill(rose).frame(width:12,height:12);Text("Not yet")
                            Spacer()

                        }.padding(.horizontal,10)
                        editor(kid)
                    } else {form}
                    Spacer(minLength:0)
                }
            }.padding(22)
            .disabled(deletion != nil || !dateMode.isEmpty)
            if let child=deletion {
                ink.opacity(0.4).onTapGesture{deletion=nil}
                VStack(spacing:16) {
                    Text("Delete this child’s chart?").font(.title2.bold())
                    ScrollView {
                        Text(child.name).font(.title3.bold()).multilineTextAlignment(.center)
                            .frame(maxWidth:.infinity)
                    }.frame(height:58)
                    Text("Born \(child.birth.label)")
                    Text("This removes every tooth date and fairy gift.")
                    HStack(spacing:22){
                        Button("Cancel"){deletion=nil}.keyboardShortcut(.cancelAction)
                        Button("Delete chart"){
                            var b=book
                            b.kids.removeAll{$0.id==child.id}
                            model.change(b)
                            deletion=nil
                            if b.kids.isEmpty {mode=""}
                        }.buttonStyle(Glaze(selected:true))
                    }
                }.padding(26).frame(width:410).background(Enamel(r:20))
            }
            if !dateMode.isEmpty {
                ink.opacity(0.35).onTapGesture{dateMode=""}
                calendar
            }
        }.frame(width:550,height:550).foregroundStyle(ink).tint(ink).buttonStyle(Glaze())
        .font(.system(size:14,design:.rounded)).environment(\.locale,Locale(identifier:"en_US"))
        .task{if !c.isPreview {await model.load()
            if book.draft != nil { editing=book.editingID;mode="form" }
            if tooth.came==nil && tooth.fell==nil {out=false}}}
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in today = .today}
    }
}
