import SwiftUI
import DockMagicKit

struct Ticket:ButtonStyle {
    var color:Color=ink
    func makeBody(configuration:Configuration)->some View {
        configuration.label.font(heavy(12)).foregroundStyle(paper).padding(.horizontal,10).frame(height:28)
            .background(color,in:RoundedRectangle(cornerRadius:5)).opacity(configuration.isPressed ? 0.65 : 1)
    }
}
struct Lodge:View {
    let c:PopupContext
    @ObservedObject var m=Watch.shared
    @State var removing:Int?
    func reload(){Task{await m.refresh()}}
    var body:some View {
        Group {
            let f=Face(m,c.isPreview,c.previewState,.now)
            VStack(spacing:0){
                hero(f)
                VStack(spacing:10){
                    if !c.isPreview && m.storageError {
                        Button(m.ready ? "Changes unsaved · Retry" : "Could not read spots · Retry"){
                            if m.ready {m.save()} else {Task{await m.restore()}}
                        }
                    }
                    if f.place != nil {spots(f)}
                    if m.book.places.count<4 {
                        HStack {
                            TextField("",text:Binding(get:{m.book.draft ?? ""},set:{m.book.draft=$0;m.results=[];m.message=""}))
                                .textFieldStyle(.plain).environment(\.colorScheme,.light)
                                .overlay(alignment:.leading){if (m.book.draft ?? "").isEmpty {Text("Mountain or town").foregroundStyle(ink.opacity(0.65)).allowsHitTesting(false)}}.onSubmit{m.search()}.padding(7).background(.white.opacity(0.65),in:RoundedRectangle(cornerRadius:5))
                                .overlay(RoundedRectangle(cornerRadius:5).stroke(ink.opacity(0.4)))
                            if !(m.book.draft ?? "").isEmpty {Button("Clear"){m.book.draft="";m.results=[];m.message=""}}
                            Button("Search"){m.search()}.buttonStyle(Ticket(color:paint)).disabled(m.searching)
                        }.disabled(!m.ready && !c.isPreview)
                    }
                    if m.searching || !m.results.isEmpty || !m.message.isEmpty {
                        searchList
                    } else if !f.days.isEmpty {
                        ScrollView {forecast(f)}
                    } else {
                        empty(f)
                    }
                    Spacer(minLength:0)
                }.padding(.horizontal,16).padding(.top,12)
                Text("Open-Meteo model estimate · Not a resort report").font(.system(size:12,weight:.bold)).frame(maxWidth:.infinity).padding(.vertical,8).foregroundStyle(ice).background(ink)
            }.frame(width:c.size.width,height:c.size.height).background(paper).foregroundStyle(ink)
            .buttonStyle(Ticket()).font(.system(size:14,weight:.semibold,design:.rounded))
        }.onAppear{if !c.isPreview && m.ready && m.book.selected != nil && m.book.report(m.book.selected)==nil && !m.busy {reload()}}
    }
    func hero(_ f:Face)->some View {
        ZStack(alignment:.leading){
            Alps(host:.popup(c),depth:f.depth,pulse:c.isPreview ? nil : m.pulse,poster:true)
            VStack(alignment:.leading,spacing:4){
                Text("POWDER WATCH").tracking(2).font(heavy(12)).foregroundStyle(gold)
                Text(f.place?.name ?? "Find a mountain").font(.system(size:26,weight:.black,design:.serif)).minimumScaleFactor(0.65)
                if let p=f.place {
                    Text(p.detail).font(heavy(12)).foregroundStyle(ice)
                    Text("Snow depth  "+(f.depth.map{cm($0)+" cm"} ?? "—")).font(heavy(18))
                    Text(f.loading ? "Updating forecast" : f.failed && f.age.isEmpty ? "Forecast unavailable" : f.age).font(heavy(12)).foregroundStyle(gold)
                } else {
                    Text("Compare fresh snow at up to four spots.").font(heavy(13)).lineLimit(2)
                }
            }.lineLimit(1).frame(width:235,alignment:.leading).padding(.leading,18).foregroundStyle(paper)
        }.frame(height:f.days.isEmpty && m.results.isEmpty && !m.searching ? 233 : 148).clipped()
    }
    func spots(_ f:Face)->some View {
        HStack(spacing:5){
            if let id=removing {
                Text("Remove "+(f.place?.name ?? "spot")+"?").lineLimit(1)
                Spacer()
                Button("Remove"){m.book.remove(id);m.failures.remove(id);removing=nil}.buttonStyle(Ticket(color:paint))
                Button("Cancel"){removing=nil}
            } else {
                ForEach(c.isPreview ? [f.place].compactMap{$0} : m.book.places){p in
                    Button(p.name){m.book.pin=p.id;m.results=[];m.message="";m.book.draft=""}.buttonStyle(Ticket(color:f.place?.id==p.id ? paint : ink)).lineLimit(1).help("Pin "+p.name+" · "+p.detail)
                }
                Spacer(minLength:0)
                Button("Remove"){removing=f.place?.id}
                Button(f.loading ? "Updating" : "Refresh"){reload()}.disabled(f.loading)
            }
        }
    }
    var searchList:some View {
        ScrollView {
            if m.searching || !m.message.isEmpty {Text(m.searching ? "Searching the mountains…" : m.message).padding()}
            ForEach(m.results){p in
                HStack{
                    VStack(alignment:.leading){Text(p.name).font(heavy(15));Text(p.detail).font(.caption)}
                    Spacer()
                    if m.book.places.contains(where:{$0.id==p.id}) {Text("Saved")}
                    else {Button("Save & pin"){m.book.add(p);m.results=[];removing=nil;reload()}}
                }.padding(6).background(ink.opacity(0.06))
            }
        }
    }
    func empty(_ f:Face)->some View {
        VStack(spacing:12){
            Text(f.loading ? "Checking the forecast" : f.failed ? "Forecast unavailable" : f.place==nil ? "Your first snow stake" : "Forecast expired").font(.system(size:21,weight:.black,design:.serif))
            Text(f.loading ? "Looking up depth, snowfall and wind." : f.failed ? "Check your connection, then try again." : f.place==nil ? "Search above, then choose Save & pin.\nThe painted stake will show snow depth in cm." : "Refresh to see the new week.").multilineTextAlignment(.center)
            
        }.frame(maxWidth:.infinity,maxHeight:.infinity).background(ink.opacity(0.055),in:RoundedRectangle(cornerRadius:8)).padding(.bottom,14)
    }
    func forecast(_ f:Face)->some View {
        VStack(spacing:3){
            HStack(spacing:5){
                Text("Wind under")
                Button("−"){m.book.limit=max(1,f.limit-1)}.disabled(f.limit<=1)
                Text("\(f.limit) km/h").font(heavy(13)).frame(width:68)
                Button("+"){m.book.limit=min(300,f.limit+1)}.disabled(f.limit>=300)
                Spacer()
                Text("Weekend · "+(f.weekend.map{$0.label+" "+cm($0.snow ?? 0)+" cm"} ?? "No pick")).font(heavy(13)).foregroundStyle(paint)
            }.padding(.bottom,4)
            row("Local day","New cm","High °C","Max km/h","").font(heavy(12))
            ForEach(f.days){d in
                let best=d.id==f.best?.id
                row(d.label+" "+d.id.suffix(2),d.snow.map(cm) ?? "—",d.temp.map(whole) ?? "—",d.wind.map(whole) ?? "—",best ? "★ BEST" : d.tooWindy(f.limit) ? "Too windy" : "")
                    .font(heavy(14)).frame(height:26).foregroundStyle(best ? paper : ink)
                    .background(best ? paint : d.weekend ? gold.opacity(0.45) : ink.opacity(0.055),in:RoundedRectangle(cornerRadius:4))
            }
            Text(f.best==nil ? "No fresh snow below the wind limit in these forecasts." : "Best = most new snow under the wind limit · Tap a spot to pin it").font(.system(size:12,weight:.medium)).padding(.top,3)
        }.monospacedDigit()
    }
    func row(_ day:String,_ snow:String,_ temp:String,_ wind:String,_ flag:String)->some View {
        HStack(spacing:0){
            Text(day).frame(width:90)
            Text(snow).frame(width:95)
            Text(temp).frame(width:96)
            Text(wind).frame(width:104)
            Text(flag).foregroundStyle(flag=="Too windy" ? paint : paper).frame(width:83)
        }.frame(maxWidth:.infinity)
    }
}
