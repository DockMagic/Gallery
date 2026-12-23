import SwiftUI
import DockMagicKit

struct Panel:View {
    let c:PopupContext
    @ObservedObject var book=Book.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    @State var deleting:Int?
    @State var history=false
    @State var picking=false
    @State var date=Date()
    @State var chosen=false
    var t:Tank {c.isPreview ? Tank.example(c.previewState == .empty):book.tank}
    var status:String {c.isPreview ? (c.previewState == .failed ? "Read error":c.previewState == .loading ? "Loading":""):book.state}
    var showingLog:Bool {history || c.previewExample=="History"}
    var day:Date {chosen ? min(date,Date()):Date()}
    func field(_ key:String,_ unit:String)->some View {
        let invalid=t.fields[key]?.isEmpty==false && t.number(key)==nil
        return VStack(alignment:.leading,spacing:4){
            Text(key=="Gravel" ? "Gravel & rocks":key=="Current" ? "Tank nitrate":key=="Tap" ? "Tap nitrate":key).foregroundStyle(invalid ? gold:foam)
            HStack(spacing:2){
                TextField("—",text:Binding(get:{t.fields[key] ?? (key=="Gravel" ? "0":"")},set:{
                    book.tank.fields[key]=String($0.prefix(64))
                    book.save()
                })).textFieldStyle(.plain).font(.system(size:15,weight:.medium))
                Text(unit).foregroundStyle(.white.opacity(0.76))
            }.padding(8).background(pool,in:RoundedRectangle(cornerRadius:9))
        }.help(key=="Gravel" ? "0–99% displaced":unit=="cm" ? "0.1–1,000 cm":"0–10,000 mg/L")
    }
    func metric(_ label:String,_ value:Double?,_ unit:String)->some View {
        VStack(spacing:3){
            Text(label).foregroundStyle(foam)
            Text(amount(value)+" "+unit).font(.system(size:19,weight:.bold,design:.rounded)).lineLimit(1).minimumScaleFactor(0.58)
        }.frame(maxWidth:.infinity)
    }
    var calculator:some View {
        VStack(spacing:11){
            HStack {metric("Water volume",t.volume,"L");metric("Remove",t.remove,"L");metric("Nitrate after",t.after,"mg/L")}
            HStack {field("Length","cm");field("Width","cm");field("Water height","cm")}
            HStack {field("Gravel","%");field("Current","mg/L");field("Tap","mg/L")}
            HStack {
                Text("Change \(t.percent)%").font(.system(size:15,weight:.bold)).frame(width:108,alignment:.leading)
                Slider(value:Binding(get:{Double(t.percent)},set:{v in
                    guard v.isFinite else{return}
                    let percent=Int(min(100,max(1,v.rounded())))
                    guard percent != t.percent else{return}
                    book.tank.percent=percent
                    book.save()
                    book.drain(reduce:reduce)
                }),in:1...100).tint(foam)
            }
            HStack {
                Button {date=day;picking=true} label:{Label(stamp(day,year:true),systemImage:"calendar").padding(8).background(pool,in:Capsule())}
                Spacer()
                Text("Every \(t.days) "+(t.days==1 ? "day":"days"))
                ForEach([-1,1],id:\.self){i in
                    Button {book.tank.days=min(365,max(1,t.days+i));book.save()} label:{
                        Image(systemName:i==1 ? "plus":"minus").frame(width:26,height:26).background(pool,in:Circle())
                    }
                }
            }
            if book.unsaved {
                Button("Not saved · Retry"){book.save()}.foregroundStyle(gold)
            } else {
                Label(c.isPreview ? (t.last==nil ? "Reminder after first log":"9 AM on due date"):book.reminder,systemImage:"bell").foregroundStyle(foam)
            }
            Button {
                let e=Entry(date:day,percent:t.percent,litres:t.remove,nitrate:t.after)
                book.tank.log.append(e)
                book.save()
                book.drain(reduce:reduce,restart:true)
                chosen=false
                history=true
            } label:{
                Text(t.remove==nil ? "Enter tank dimensions to log":"Log water change").font(.system(size:15,weight:.bold)).frame(maxWidth:.infinity).padding(11).background(t.remove==nil ? pool:foam,in:Capsule()).foregroundStyle(t.remove==nil ? .white:sea)
            }.disabled(t.remove==nil)
        }
    }
    var records:some View {
        VStack(spacing:10){
            if book.unsaved {Button("Not saved · Retry"){book.save()}.foregroundStyle(gold)}
            if t.log.isEmpty {
                Spacer()
                Text("No water changes yet").font(.headline)
                Text("Enter your tank dimensions and log your first change.")
                Spacer()
            } else {
                ScrollView {
                    LazyVStack {
                        ForEach(t.log.indices.sorted{t.log[$0].date>t.log[$1].date},id:\.self){i in
                            let e=t.log[i]
                            HStack {
                                Text(stamp(e.date,year:true))
                                Spacer()
                                if deleting==i {
                                    Button("Cancel"){deleting=nil}.padding(5)
                                    Button("Confirm delete"){
                                        deleting=nil
                                        book.tank.delete(i)
                                        book.save()
                                    }.foregroundStyle(gold).padding(5)
                                } else {
                                Text("\(e.percent)% · "+amount(e.litres)+" L").foregroundStyle(foam)
                                if e.nitrate != nil {Text(amount(e.nitrate)+" mg/L")}
                                Button {deleting=i} label:{
                                    Image(systemName:"trash").frame(width:24,height:24).foregroundStyle(gold)
                                }.help("Delete change")
                                }
                            }.minimumScaleFactor(0.85).padding(11).background(pool,in:RoundedRectangle(cornerRadius:10))
                        }
                    }
                }
                Text("Date  ·  Water removed  ·  Estimated nitrate after").foregroundStyle(foam)
            }
        }.frame(maxHeight:.infinity)
    }
    var body:some View {
        VStack(spacing:10){
            HStack{
                Text("Water Change").font(.system(size:21,weight:.bold,design:.rounded))
                Spacer()
                if status=="" {
                    Button(showingLog ? "Calculator":"History (\(t.log.count))"){deleting=nil;history.toggle()}.foregroundStyle(foam).padding(7).background(pool,in:Capsule())
                }
            }
            TankScene(host:.popup(c),tank:t,cycle:reduce || c.isPreview ? nil:book.cycle,example:c.previewExample,label:status=="",target:status=="").frame(height:status=="" ? 134:220)
            if status != "" {
                Spacer()
                Text(status=="Loading" ? "Opening your tank…":"Couldn’t read the tank log. Saved data is untouched.")
                if status != "Loading"{Button("Try again"){book.load()}.foregroundStyle(foam)}
                Spacer()
            } else {
                HStack{
                    if let last=t.last {
                        Text("Last change · "+stamp(last))
                        Spacer()
                        Text(t.dueText(book.today)).foregroundStyle(gold)
                    } else {Text("Start with the water depth and tank size in centimetres.")}
                }.frame(height:19)
                if showingLog {records} else {calculator}
            }
        }.padding(16).frame(width:c.size.width,height:c.size.height)
        .overlay {
            if picking {
                ZStack {
                    sea.opacity(0.95)
                    VStack{
                        DatePicker("Change date",selection:$date,in:...Date(),displayedComponents:.date).datePickerStyle(.graphical).labelsHidden().tint(foam).fixedSize()
                        Button("Use "+stamp(date,year:true)){chosen=true;picking=false}.padding(10).background(sea,in:Capsule())
                    }.padding().background(pool,in:RoundedRectangle(cornerRadius:18))
                }
            }
        }
        .font(.system(size:12,weight:.medium)).buttonStyle(.plain).foregroundStyle(.white)
        .background(LinearGradient(colors:[pool,sea,sea],startPoint:.top,endPoint:.bottom))
        .environment(\.locale,Locale(identifier:"en_US")).environment(\.colorScheme,.dark)
    }
}
