import SwiftUI

struct Door:View {
    @ObservedObject var m:Fridge
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var page:Int?
    var keeps:Int {m.shelf.keeps ?? 3}
    var cooked:Int {m.shelf.cooked ?? m.today}
    var body:some View {
        let totals=m.shelf.totals(m.today)
        VStack(spacing:10){
            HStack {
                Text("Leftover Tags").font(pen(25)).foregroundStyle(cream)
                Spacer()
                if m.phase == .ready {
                    VStack(alignment:.trailing,spacing:2){
                        Text("THIS MONTH · DISHES").font(.system(size:10,weight:.bold)).tracking(1)
                        Text("\(totals.0) saved   /   \(totals.1) wasted").foregroundStyle(mint)
                    }
                }
            }
            if m.phase == .ready {
                editor
                if let page {calendar(page)} else {
                    Text(m.shelf.dishes.isEmpty ? "" : m.warning.isEmpty ? "Soonest first   ·   Tap a bell for a last-day reminder":m.warning)
                        .foregroundStyle(cream).font(.system(size:12,weight:.medium))
                    ZStack {
                        if m.shelf.dishes.isEmpty {empty.allowsHitTesting(false)}
                    ScrollView {
                        VStack(spacing:6){
                            ForEach(m.shelf.dishes){d in
                                row(d).transition(reduce ? .identity:.asymmetric(insertion:.scale(scale:0.78),removal:.move(edge:.trailing).combined(with:.opacity)))
                            }
                        }
                    }
                    }
                }
            } else {empty}
        }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
        .background(chill).foregroundStyle(.white).font(.system(size:13,weight:.semibold,design:.rounded))
        .buttonStyle(.plain).environment(\.locale,Locale(identifier:"en_US"))
    }
    var editor:some View {
        let name=m.shelf.draft ?? ""
        let full=m.shelf.dishes.count>=200
        return VStack(spacing:8){
            HStack {
                TextField("",text:Binding(get:{m.shelf.draft ?? ""},set:{v in
                    if v.utf8.count<=1024 {m.shelf.draft=v;m.warning="";m.save()}
                    else {m.warning="Dish name too long."}
                }))
                    .textFieldStyle(.plain)
                    .background(alignment:.leading){
                        if name.isEmpty {Text("Write a dish name").foregroundStyle(ink.opacity(0.72)).allowsHitTesting(false)}
                    }.environment(\.colorScheme,.light).font(pen(18)).foregroundStyle(ink).tint(ink)
                    .padding(.horizontal,12).frame(height:36).background(Tape().fill(cream))
                    .onSubmit{add()}
                Button {add()} label:{Text("Add dish").padding(.horizontal,15).frame(height:36).background(mint,in:RoundedRectangle(cornerRadius:9)).foregroundStyle(ink)}
                    .disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || full || m.busy)
            }
            HStack(spacing:5){
                Text("Cooked")
                Button {page = page == nil ? cooked/100*100+1:nil} label:{
                    Label(stamp(cooked,year:true),systemImage:"calendar").padding(.horizontal,7).frame(height:28).background(ink,in:Capsule())
                }
                Spacer()
                Text("Keeps")
                step(-1)
                Text(keeps==1 ? "1 day":"\(keeps) days").frame(width:50)
                step(1)
            }
            Text(full ? "Shelf full. Finish a dish before adding more." : m.warning=="Dish name too long." ? m.warning : "USDA guidance for refrigerated cooked food is 3–4 days.")
                .font(.system(size:12,weight:.medium)).foregroundStyle(cream)
        }.padding(10).background(.white.opacity(0.1),in:RoundedRectangle(cornerRadius:14))
    }
    func add(){
        guard !m.busy,m.shelf.add(day()) else{return}
        page=nil;m.warning="";m.save()
    }
    func step(_ n:Int)->some View {
        Button {m.shelf.keeps=keeps+n;m.save()} label:{
            Image(systemName:n<0 ? "minus":"plus").frame(width:25,height:25).background(ink,in:Circle())
        }.disabled(!(1...30).contains(keeps+n))
    }
    func row(_ d:Dish)->some View {
        Tub(kind:d.colorIndex){
            VStack(spacing:4){
                HStack{
                    ScrollView(.horizontal,showsIndicators:false){ Text(d.name).font(pen(18)).fixedSize().help(d.name) }.frame(height:22)
                    Spacer()
                    Text(d.label(m.today)).font(pen(17)).foregroundStyle(d.left(m.today)<=0 ? Color(red:0.66,green:0.16,blue:0.08):ink)
                    Button {m.act(d,"Bell",reduce:reduce)} label:{
                        Image(systemName:d.reminder==true ? "bell.fill":"bell").frame(width:25,height:22).background(d.reminder==true ? mint:Color.clear,in:Circle())
                    }.disabled(d.left(m.today)<0 && d.reminder != true).help(d.reminder==true ? "Cancel reminder":"Remind me on the last day")
                }
                HStack(spacing:6){
                    Text(stamp(d.cooked)+" → "+stamp(d.due)).font(.system(size:11,weight:.medium))
                    Spacer(minLength:0)
                    ForEach(["Eaten","Frozen","Thrown out"],id:\.self){a in
                        Button {m.act(d,a,reduce:reduce)} label:{
                            Text(a).font(.system(size:12,weight:.bold)).padding(.horizontal,8).frame(height:23).background(a=="Eaten" ? mint:ink.opacity(0.1),in:Capsule())
                        }
                    }
                }
            }.padding(.horizontal,10)
        }.frame(height:104).disabled(m.busy)
    }
    var empty:some View {
        VStack(spacing:16){
            Spacer()
            Tub(kind:-1){
                VStack(spacing:7){
                    Text(m.phase == .loading ? "Opening the fridge" : m.phase == .failed ? "Can’t read the shelf" : m.phase == .unsaved ? "Changes unsaved":"An empty shelf").font(pen(23))
                    Text(m.phase == .ready ? "Write your first label above." : m.phase == .loading ? "Reading your labels…" : m.phase == .unsaved ? "Retry before closing the app." : "Stored labels are untouched.")
                }
            }.frame(height:145)
            if m.phase == .loading || m.phase == .failed {
                HStack(spacing:10){
                    ForEach(0..<2,id:\.self){_ in Tub(kind:-1){Color.clear}}
                }.frame(height:82).opacity(0.56)
            }
            if m.phase == .failed || m.phase == .unsaved {
                Button("Try again"){if m.phase == .failed {m.load()} else {m.save()}}.padding(10).background(ink,in:Capsule())
            }
            Spacer()
        }
    }
    func calendar(_ first:Int)->some View {
        let start=cal.component(.weekday,from:dateOf(first) ?? Date())-1
        let next=shifted(first,32)/100*100+1
        return VStack {
            HStack {
                Button("Previous"){page=shifted(first,-1)/100*100+1}.disabled(first<=10000101)
                Spacer()
                Text(stamp(first,year:true).replacingOccurrences(of:" 1,",with:"")).font(pen(20))
                Spacer()
                Button("Next"){page=next}.disabled(next>m.today)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7)){
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self){Text($0)}
                ForEach(0..<42,id:\.self){i in
                    let n=first+i-start
                    if i>=start && dateOf(n) != nil {
                        Button {m.shelf.cooked=n;m.save();page=nil} label:{
                            Text(String(n%100)).frame(width:32,height:30).background(n==cooked ? mint:Color.clear,in:Circle())
                        }.disabled(n>m.today)
                    } else {Color.clear.frame(height:30)}
                }
            }
            Button("Today"){m.shelf.cooked=nil;m.save();page=nil}
        }.padding(14).foregroundStyle(ink).background(Tape().fill(cream))
    }
}
