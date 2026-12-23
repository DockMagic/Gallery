import SwiftUI
import DockMagicKit
import Combine

struct Stamp:ButtonStyle {
 var active=false
 func makeBody(configuration:Configuration)->some View {
    configuration.label.padding(.horizontal,9).frame(minHeight:29)
    .foregroundStyle(active ? paper:ink)
    .background(RoundedRectangle(cornerRadius:5).fill(active ? rust:ink.opacity(0.09)).shadow(color:ink.opacity(0.22),radius:0.4,y:1))
    .overlay(RoundedRectangle(cornerRadius:5).stroke(ink.opacity(0.35)))
    .opacity(configuration.isPressed ? 0.55:1)
 }
}
struct Desk:View {
 let c:PopupContext
 @ObservedObject var store:Ledger
 @State var tab=0
 @State var selected=0
 @State var confirm=false
 @State var picking=false
 @State var invalid=false
 @State var undo:Book?
 var b:Book {store.book}
 var now:Int {store.today}
 var day:Int {selected==0 ? now:selected}
 var mode:Int {b.prices.isEmpty ? 3:c.previewExample=="Planner" ? 1:c.previewExample=="History" ? 2:tab}
 func commit(_ next:Book, reversible:Bool=false){
    undo=reversible ? b:nil
    store.book=next;store.save()
 }
 func ride(_ value:Int){
    guard (0...100000).contains(value),day<=now else{return}
    var next=b
    if value>(b.rides[day] ?? 0){store.punch+=1}
    next.rides[day]=value==0 ? nil:value
    commit(next,reversible:true)
 }
 func heading(_ s:String)->some View {
    Text(s).font(.system(size:20,weight:.bold,design:.serif))
 }
 var body:some View {
    VStack(spacing:9){
        HStack(spacing:12){
            Engine().frame(width:56,height:36)
            VStack(alignment:.leading,spacing:1){
                Text("PASS BREAKEVEN").tracking(1.4).font(.system(size:23,weight:.black,design:.serif)).lineLimit(1).fixedSize()
                Text("RAILWAY / COMMUTER TICKET").tracking(1.2).font(.system(size:12,weight:.bold,design:.monospaced)).lineLimit(1).fixedSize().foregroundStyle(rust)
            }.fixedSize()
            Spacer()
            Text(Day.label(now,"MMM\nd")).multilineTextAlignment(.center).font(.system(size:15,weight:.heavy,design:.serif)).padding(6)
                .overlay(Circle().stroke(rust,lineWidth:2).frame(width:54,height:54)).foregroundStyle(rust).rotationEffect(.degrees(9))
        }.padding(.horizontal,6).frame(height:56)
        Rectangle().fill(rust).frame(height:3)
        if !store.state.isEmpty {
            Spacer()
            Engine().frame(height:80)
            heading(store.state=="Loading" ? "Opening your ticket":"Couldn’t read your ticket")
            if store.state=="Retry" {
                Text("Saved rides are untouched.")
                Button("Try again"){store.load()}
            }
            Spacer()
        } else {
            if !b.prices.isEmpty {
                HStack{
                    ForEach(0..<4,id:\.self){i in
                        Button {tab=i;selected=0;picking=false;confirm=false;invalid=false} label:{
                            Text(["Rides","Plan","History","Fares"][i]).frame(maxWidth:.infinity)
                        }.buttonStyle(Stamp(active:i==mode))
                    }
                }
            }
            if store.error {
                Button("Changes unsaved · Retry"){store.save()}
            }
            if mode==3 {settings}
            else if mode==2 {history}
            else {calendar;summary}
            if mode>=2 {
                Spacer(minLength:0)
                if let undo {Button("Undo last change"){commit(undo)}}
            }
        }
    }.font(.system(size:13,weight:.semibold,design:.monospaced)).foregroundStyle(ink)
    .buttonStyle(Stamp()).padding(22).frame(width:460,height:660).background(Stock())
    .environment(\.colorScheme,.light)
    .onAppear {if !c.isPreview {store.today=Day.key(Date())}}
    .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)){_ in store.today=Day.key(Date())}
 }
 @ViewBuilder var settings:some View {
    if picking {
        heading("Choose a period start")
        calendar
        Button("Cancel"){picking=false;selected=0}
    }else{
        heading(b.prices.isEmpty ? "Set up your first pass":"Fare settings")
        ForEach(0..<5,id:\.self){i in
            HStack {
                Text(["Single fare","Pass price","Daily cap","Weekly cap","Length in days"][i])
                Spacer()
                TextField(i==2 || i==3 ? "Optional":"Required",text:Binding(get:{(b.draft ?? b.fields(now))[i]},set:{v in
                    var next=b, fields=b.draft ?? b.fields(now)
                    fields[i]=v;next.draft=fields;commit(next);invalid=false
                })).textFieldStyle(.plain).multilineTextAlignment(.trailing).padding(8).frame(width:170)
                .background(paper.opacity(0.8)).overlay(Rectangle().stroke(ink.opacity(0.5)))
            }
        }
        HStack{
            Text("Period starts");Spacer()
            Button(Day.label(b.proposed ?? b.anchor)){selected=b.proposed ?? b.anchor;picking=true}
        }
        Text(invalid ? "Use positive amounts below 100 million, up to two decimals, and 1–3,660 whole days." : "Use one currency. Weeks start Monday. Prices apply from this period. Changing dates or length regroups all rides.")
            .foregroundStyle(rust).fixedSize(horizontal:false,vertical:true)
        HStack{
            if b.draft != nil || b.proposed != nil {
                Button("Discard edits"){var n=b;n.draft=nil;n.proposed=nil;commit(n,reversible:true);invalid=false}
            }
            Button("Apply fares"){
                var n=b
                if n.apply(now){commit(n,reversible:true);tab=0;selected=0}else{invalid=true}
            }.buttonStyle(Stamp(active:true))
        }
        if !b.prices.isEmpty {
            Button(confirm ? "Confirm erase all rides, plans and fares":"Reset ticket"){
                if confirm {commit(Book(),reversible:true);confirm=false}else{confirm=true}
            }
        }
    }
 }
 var calendar:some View {
    let first=Day.month(day), origin=Day.monday(first),end=Day.month(day,1)
    return VStack(spacing:4){
        HStack{
            Button("‹"){selected=first-1}.disabled(first<=1)
            heading(Day.label(day,"MMMM yyyy")).frame(maxWidth:.infinity)
            Button("Today"){selected=0}
            Button("›"){selected=end}.disabled(end>3652059)
        }
        LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:4),count:7),spacing:3){
            ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self){Text($0).foregroundStyle(rust)}
            ForEach(origin..<(origin+42),id:\.self){d in
                if d<first || d>=end {Color.clear.frame(height:26)}
                else {
                    let marked=mode==1 ? b.plans.contains(d):b.rides[d] != nil
                    Button{
                        selected=d
                        if picking {var n=b;n.proposed=d;commit(n);picking=false;selected=0}
                        else if mode==1 {
                            var n=b
                            if marked {n.plans.remove(d)}else{n.plans.insert(d)}
                            commit(n,reversible:true)
                        }
                    }label:{
                        Text(String(d-first+1)).frame(maxWidth:.infinity).frame(height:26)
                        .foregroundStyle(marked && !picking ? paper:ink)
                        .background(RoundedRectangle(cornerRadius:4).fill(marked && !picking ? ink:ink.opacity(b.start(d)==b.start(day) ? 0.09:0.025)))
                        .overlay(RoundedRectangle(cornerRadius:4).stroke(d==day ? rust:.clear,lineWidth:2))
                    }.buttonStyle(.plain).disabled(mode==0 && d>now)
                }
            }
        }
    }
 }
 @ViewBuilder var summary:some View {
    let t=b.total(day,planning:mode==1),p=b.start(day)
    if let r=b.rate(day){
        let card=PunchCard(rides:t.rides,target:r.target)
        if mode==0 {
            let v=b.rides[day] ?? 0
            HStack{
                Text(Day.label(day,"MMM d")+" · \(v) rides")
                Spacer()
                if let undo {Button("Undo"){commit(undo)}}
                Button("−"){ride(v-1)}.disabled(v==0 || day>now)
                Button("+ Ride"){ride(v+1)}.buttonStyle(Stamp(active:true)).disabled(day>now || v>=100000)
                Button("Clear"){ride(0)}.disabled(v==0)
            }
        }else{
            HStack {
                Text("Tap office days · 2 rides each · \(t.rides/2) days")
                if let undo {Button("Undo"){commit(undo)}}
            }.frame(height:29)
        }
        VStack(spacing:4){
            Text(Day.label(p)+" – "+Day.label(p+b.length-1))
            Text("Singles "+money(t.cost)+"  /  Pass "+money(r.price))
            heading(mode==0 && p==b.start(now) ? t.runningComparison(r.price):t.verdict(r.price)).foregroundStyle(rust).lineLimit(1).minimumScaleFactor(0.65)
            Text(card.explanation)
        }.frame(maxWidth:.infinity).padding(7).overlay(Rectangle().stroke(ink.opacity(0.5)))
        Spacer(minLength:0)
        HStack {
            Text(mode==1 ? "PLANNED RIDES":"RIDES TAKEN").tracking(1)
            Spacer()
            Text("\(card.rides) rides  /  Target \(card.target)")
        }.foregroundStyle(rust)
        Strip(card:card,pulse:store.punch,large:true).frame(height:store.error ? 42:72)
    }
 }
 var history:some View {
    let past=Set(b.rides.keys.map{b.start($0)}).filter{$0<b.start(now)}.sorted(by:>)
    return VStack{
        heading("Completed periods")
        if past.isEmpty {
            Spacer()
            Engine().frame(height:58)
            Text("Log rides to see a verdict when the period ends.").multilineTextAlignment(.center)
        }else{
            ScrollView{
                LazyVStack{
                    ForEach(past,id:\.self){p in
                        let t=b.total(p)
                        Button{selected=p;tab=0}label:{
                            VStack(alignment:.leading,spacing:5){
                                Text(Day.label(p)+" – "+Day.label(p+b.length-1))
                                Text("\(t.rides) rides · "+money(t.cost)+" spent")
                                heading(t.verdict(b.rate(p)?.price ?? 0)).foregroundStyle(rust)
                            }.padding(8).frame(maxWidth:.infinity,alignment:.leading)
                        }
                    }
                }
            }
        }
    }
 }
}
