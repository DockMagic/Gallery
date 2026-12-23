import SwiftUI
import DockMagicKit

struct Key:ButtonStyle {
    var active=false
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(type(12)).padding(.horizontal,8).frame(minHeight:26)
            .foregroundStyle(active ? paper:ink)
            .background {if active {Felt()}else{Tag()}}
            .brightness(configuration.isPressed ? -0.14:0)
    }
}
struct Desk:View {
    let c:PopupContext
    @ObservedObject var store=Cabinet.shared
    @State var archive=false; @State var confirm=false
    @Environment(\.accessibilityReduceMotion) var reduce
    var book:Book {c.isPreview ? sampleBook(c.previewState,c.previewExample):store.book}
    var status:String {c.isPreview ? (c.previewState == .failed ? "Read error":c.previewState == .loading ? "Loading":"Ready"):store.status}
    func change(_ edit:(inout Book)->Void){
        guard !c.isPreview else{return}
        var b=book;edit(&b);store.update(b)
    }
    var body:some View {
        VStack(spacing:10){
            HStack{
                Text("Scratch Kit").font(.system(size:24,weight:.bold,design:.serif)).padding(.horizontal,15).padding(.vertical,4).foregroundStyle(ink).background(Tag())
                Spacer()
                Pull().frame(width:68,height:24)
                Spacer()
                if book.draft==nil && status != "Read error" && status != "Loading" {
                    Button("Test a rock"){archive=false}.buttonStyle(Key(active:!archive))
                    Button("Finds (\(book.finds.count))"){archive=true}.buttonStyle(Key(active:archive))
                }
            }
            if status=="Read error" || status=="Loading" {
                Spacer()
                Text(status=="Loading" ? "Opening the drawer…":"Couldn’t read your finds. Your records are untouched.").padding().foregroundStyle(ink).background(Tag())
                if status=="Read error" {Button("Try again"){Task{await store.load()}}}
                Spacer()
                grid(Mineral.all,interactive:false)
            }else {
                if status != "Ready" {
                    HStack{
                        Text(status=="Unsaved" ? "Changes haven’t been saved.":"Storage full. Last change skipped.")
                        if status=="Unsaved" {Button("Retry"){store.update(book)}}
                    }.padding(5).background(Felt())
                }
                if let f=book.draft {editor(f)}
                else if archive {history}
                else {tests}
            }
        }.font(type(13)).foregroundStyle(paper).buttonStyle(Key()).padding(14)
        .frame(width:512,height:600).background(Wood()).environment(\.locale,english)
        .task {if !c.isPreview && store.status=="Loading" {await store.load()}}
    }
    func row(_ title:String,_ key:WritableKeyPath<Clues,String>)->some View {
        HStack{
            Text(title)
            Spacer()
            ForEach(["Any","Yes","No"],id:\.self){v in
                Button {change{$0.clues[keyPath:key]=v}} label:{Text(v).frame(width:40)}
                    .buttonStyle(Key(active:book.clues[keyPath:key]==v))
            }
        }
    }
    func choice(_ title:String,_ key:WritableKeyPath<Clues,String>,_ values:[String])->some View {
        Menu(title+"  ·  "+book.clues[keyPath:key]) {
            ForEach(values,id:\.self){v in Button(v){change{$0.clues[keyPath:key]=v}}}
        }.menuStyle(.borderlessButton).padding(7).background(Tag()).environment(\.colorScheme,.light)
    }
    var tests:some View {
        let list=book.clues.matches
        return VStack(spacing:9){
            VStack(spacing:6){
                HStack{Text("Does it scratch your rock?").font(.system(size:16,weight:.bold,design:.serif));Spacer()
                    Button("Reset"){change{$0.clues=Clues()}}
                }
                row("Fingernail  ·  ~2.5",\.finger)
                row("Copper coin  ·  ~3",\.coin)
                row("Steel nail or glass  ·  ~5.5",\.nail)
                HStack{
                    choice("Streak",\.streak,["Any","White","Gray","Black","Red","Brown","Yellow","Green","Blue","None"])
                    choice("Luster",\.shine,["Any","Metallic","Glassy","Pearly","Resinous","Silky","Dull"])
                }
            }.padding(10).background(Felt())
            HStack{
                Text("Possible matches (\(list.count))").font(type(14))
                Spacer()
                Text("Pick one to log a find").font(type(12))
            }.padding(7).foregroundStyle(ink).background(Tag())
            ZStack {
                grid(list,interactive:true)
                if list.isEmpty {
                VStack(spacing:16){
                    Text("No matches in this drawer").font(type(16))
                    Text("Try leaving an uncertain test on Any.")
                    Button("Clear tests"){change{$0.clues=Clues()}}
                }.frame(maxWidth:.infinity,maxHeight:.infinity).background(Felt())
                }
            }.animation(reduce ? nil:.easeInOut(duration:0.34),value:list.isEmpty)
        }
    }
    func grid(_ list:[Mineral],interactive:Bool)->some View {
        ScrollViewReader { proxy in
            ScrollView {
                ZStack(alignment:.topLeading){
                    Color.clear.frame(height:1).id("start")
                    ForEach(list){m in
                        let i=list.firstIndex(of:m) ?? 0
                        Button {
                            change{$0.draft=Find(name:m.id,clues:$0.clues)}
                        }label:{
                            VStack(spacing:2){
                                HStack(spacing:2){
                                    Rock(m:m).frame(width:46,height:46)
                                    VStack(alignment:.leading,spacing:3){
                                        Text(m.id).font(.system(size:14,weight:.bold,design:.serif))
                                        Text("Mohs "+m.hardness).font(type(11))
                                    }
                                }
                                VStack(spacing:1){
                                    Text(m.streak=="None" ? "No streak":m.streak+" streak")
                                    Text(m.shine)
                                }.font(type(11)).foregroundStyle(ink).frame(width:142,height:34).background(Tag())
                            }.frame(width:156,height:94).background(Felt()).contentShape(Rectangle())
                        }.buttonStyle(.plain).disabled(!interactive)
                        .offset(x:CGFloat(i%3)*162,y:CGFloat(i/3)*100)
                        .transition(reduce ? .identity:.offset(x:-500,y:0))
                    }
                }.frame(width:480,height:max(296,CGFloat((list.count+2)/3)*100),alignment:.topLeading)
                .animation(reduce ? nil:.easeInOut(duration:0.34),value:list)
            }.scrollIndicators(.hidden).onChange(of:list){_,_ in proxy.scrollTo("start",anchor:.top)}
        }
    }
    var history:some View {
        VStack {
            if book.finds.isEmpty {
                Spacer()
                Text("Your drawer is empty").font(.system(size:21,design:.serif))
                Text("Test a rock, then pick a possible match.")
                Button("Start testing"){archive=false}
                Spacer()
            }else{
                ScrollView {
                    ForEach(book.finds.reversed().sorted{$0.date>$1.date}){f in
                        HStack{
                            if let m=f.stone {Rock(m:m).frame(width:64,height:64)}
                            VStack(alignment:.leading){
                                Text(f.name+"?   "+f.label)
                                Text(f.day)
                                if !f.note.isEmpty {Text(f.note).fixedSize(horizontal:false,vertical:true)}
                            }.frame(maxWidth:.infinity,alignment:.leading).padding(9).foregroundStyle(ink).background(Tag())
                            Button("Edit"){change{$0.draft=f}}
                        }
                    }
                }
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity).padding(12).background(Felt())
    }
    func editor(_ f:Find)->some View {
        let existing=book.finds.contains{$0.id==f.id}
        return VStack(spacing:8){
            HStack{
                if let m=f.stone {Rock(m:m).frame(width:64,height:64)}
                VStack(alignment:.leading){
                    Text("Possible mineral")
                    Menu(f.name+"  ·  "+f.label){
                        ForEach(Mineral.all){m in Button(m.id){change{$0.draft?.name=m.id}}}
                    }.menuStyle(.borderlessButton).padding(6).background(Tag()).environment(\.colorScheme,.light)
                }
            }
            TextField("Field note",text:Binding(get:{book.draft?.note ?? ""},set:{v in change{$0.draft?.note=v}}),axis:.vertical)
                .lineLimit(2...3).textFieldStyle(.plain).padding(9).foregroundStyle(ink).background(Tag()).environment(\.colorScheme,.light)
            HStack{
                VStack(spacing:10){Text("Found on");Text(f.day)
                    if let q=f.clues {
                        Text("Finger · "+q.finger)
                        Text("Coin · "+q.coin)
                        Text("Steel · "+q.nail)
                        Text("Streak · "+q.streak)
                        Text("Luster · "+q.shine)
                    }
                    if existing {Button("Delete"){confirm=true}}}.font(type(11))
                Spacer()
                CalendarSheet(day:f.date){v in change{$0.draft?.date=v}}
            }
            Spacer(minLength:0)
            if confirm {
                HStack{
                    Text("Delete this find?")
                    Button("Keep"){confirm=false}
                    Button("Delete find"){change{$0.finds.removeAll{$0.id==f.id};$0.draft=nil};confirm=false;archive=true}
                }
            }else{
                HStack{
                    Button("Cancel"){change{$0.draft=nil};archive=existing}
                    Spacer()
                    Button("Save find"){change{$0.save()};archive=true}.disabled(f.stone==nil)
                }
            }
        }.padding(14).background(Felt())
    }
}

struct CalendarSheet:View {
    let day:Date
    let select:(Date)->Void
    @State private var browsing:Date?
    static func first(_ day:Date)->Date {
        gregorian.dateInterval(of:.month,for:day)?.start ?? day
    }
    func shift(_ n:Int){
        if let d=gregorian.date(byAdding:.month,value:n,to:Self.first(browsing ?? day)){browsing=d}
    }
    var body:some View {
        let first=Self.first(browsing ?? day)
        let offset=gregorian.component(.weekday,from:first)-1
        let count=gregorian.range(of:.day,in:.month,for:first)?.count ?? 0
        VStack(spacing:5){
            HStack{
                Button("‹"){shift(-1)}.accessibilityLabel("Previous month")
                Spacer()
                Text(first.formatted(.dateTime.locale(english).month(.wide).year()))
                Spacer()
                Button("›"){shift(1)}.accessibilityLabel("Next month")
            }
            Grid(horizontalSpacing:4,verticalSpacing:3){
                GridRow{
                    ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0)}
                }
                ForEach(0..<6,id:\.self){r in
                    GridRow{
                        ForEach(0..<7,id:\.self){col in
                            let n=r*7+col-offset
                            if n>=0,n<count,let d=gregorian.date(byAdding:.day,value:n,to:first){
                                let on=gregorian.isDate(d,inSameDayAs:day)
                                Button {select(d)} label:{
                                    Text(String(n+1)).frame(width:32,height:26).foregroundStyle(on ? paper:ink)
                                        .background{if on {Felt()}}.contentShape(Rectangle())
                                }.buttonStyle(.plain)
                            }else{Color.clear.frame(width:32,height:26)}
                        }
                    }
                }
            }
            Button("Today"){browsing=nil;select(Date())}.buttonStyle(Key(active:true))
        }.font(type(13)).foregroundStyle(ink).padding(10).frame(width:280).background(Tag())
    }
}
