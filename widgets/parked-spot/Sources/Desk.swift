import DockMagicKit
import SwiftUI

struct Desk:View {
    var popup:PopupContext? = nil
    let m:Meter
    let now:Date
    let status:String?
    @ObservedObject var garage:Garage
    @State var draft: Place?
    @State var extra = 15
    func change(_ alert:Bool = false,_ work:(inout Meter)->Void){
        work(&garage.meter)
        garage.save(alert)
    }
    func key(_ title:String,_ selected:Bool = false,_ action:@escaping ()->Void)->some View {
        Button(action:action){
            Text(title).font(.system(size:13,weight:.bold)).lineLimit(1)
                .padding(.horizontal,9).frame(minWidth:30,minHeight:29)
                .foregroundStyle(selected ? asphalt : stock)
                .background(selected ? amber : asphalt,in:RoundedRectangle(cornerRadius:5))
        }.buttonStyle(.plain)
    }
    func input(_ path:WritableKeyPath<Place,String>) -> Binding<String> {
        Binding(get:{ (draft ?? m.place)[keyPath:path] },set:{ value in
            if draft != nil {
                draft?[keyPath:path] = value
            } else if !garage.meter.active || path == \.priceText {
                change { $0.place[keyPath:path] = value }
            }
        })
    }
    func field(_ title:String,_ path:WritableKeyPath<Place,String>,_ hint:String)->some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title)
            TextField("",text:input(path),prompt:Text(hint).foregroundColor(.gray))
                .textFieldStyle(.plain).font(.system(size:16,weight:.bold,design:.monospaced))
                .padding(7).background(.white.opacity(0.64)).environment(\.colorScheme,.light)
        }
    }
    var amount:Int { m.active ? extra : m.duration }
    func set(_ n:Int){
        if m.active { extra = n } else { change { $0.minutes = n } }
    }
    var barcode:some View {
        Canvas { ctx,s in
            for i in 0..<82 {
                let x = CGFloat(i)*s.width/82
                ctx.fill(Path(CGRect(x:x,y:0,width:CGFloat((i*i+3*i)%7+1)*0.47,height:s.height)),with:.color(asphalt))
            }
        }.frame(height:32)
    }
    @ViewBuilder var locationFields:some View {
        HStack {
            field("LEVEL",\.level,"Level").frame(width:86)
            field("ZONE OR BAY",\.bay,"e.g. West 12")
        }
        ScrollView(.horizontal,showsIndicators:false) {
            HStack(spacing:5){
                ForEach(["A","B","C","D","1","2","3","B1","B2"],id:\.self){ l in
                    key(l,(draft ?? m.place).level==l){ input(\.level).wrappedValue = l }
                }
            }
        }.frame(height:30)
    }
    var body:some View {
        VStack(spacing:12){
            HStack {
                Text("PARKED SPOT").tracking(2).font(.system(size:17,weight:.black))
                Spacer()
                if status == nil && draft == nil {
                    key(m.enabled ? "✓  10 min alert" : "Alert off",m.enabled) { change(true){ $0.alerts = !m.enabled } }
                }
            }.foregroundStyle(stock)
            Scene(m:m,now:now,status:status,side:false,full:true,popup:popup).equatable().frame(height:120)
                .clipShape(RoundedRectangle(cornerRadius:6))
            VStack(alignment:.leading,spacing:10) {
                if let status {
                    barcode
                    Spacer()
                    Text(status == "Retry" ? "Your ticket couldn’t be read." : "Checking for a saved ticket…").font(.headline)
                    if status == "Retry" {
                        Text("Your saved data is untouched.")
                        key("Try again",true){ garage.load() }
                    }
                    Spacer()
                    Text("PARKED SPOT   /   METER TICKET")
                } else if let draft {
                    Text("EDIT PARKED SPOT").font(.headline)
                    Divider()
                    locationFields
                    if !draft.valid {
                        Text(draft.level.utf8.count > 2048 || draft.bay.utf8.count > 2048
                             ? "Shorten location" : "Enter a level and a zone or bay.")
                            .foregroundStyle(alarm)
                    }
                    Spacer()
                    Text("PAID FOR  \(m.paid ?? 0) MINUTES")
                    Text("Editing keeps your original meter time.")
                    barcode
                } else {
                    if !m.active {
                        locationFields
                    } else {
                        HStack {
                            ScrollView(.horizontal){
                                Text("Level \(m.place.level)   /   Bay \(m.place.bay)").font(.headline).textSelection(.enabled)
                            }.frame(height:27)
                            key("Edit"){ draft = m.place }
                        }
                        Text("PAID FOR  \(m.paid ?? 0) MINUTES")
                    }
                    Divider().overlay(asphalt.opacity(0.35))
                    HStack {
                        Text(m.active ? "EXTEND BY" : "PAID TIME")
                        Spacer()
                        key("−"){ set(amount-1) }.disabled(amount<=1)
                        Text("\(amount) min").font(.system(size:16,weight:.bold)).frame(width:87)
                        key("+"){ set(amount+1) }.disabled(amount>=1440)
                    }
                    HStack {
                        ForEach([15,30,60,120],id:\.self){ n in
                            key("\(n) min",amount==n){ set(n) }
                        }
                    }
                    HStack {
                        field("PRICE / HOUR",\.priceText,"Optional").frame(width:140)
                        Spacer()
                        VStack(alignment:.trailing){
                            Text(m.active ? "TOTAL PAID" : "ESTIMATE")
                            Text(m.cost).font(.system(size:17,weight:.black)).minimumScaleFactor(0.7)
                        }
                    }
                    if m.active {
                        Spacer(minLength:0)
                        HStack {
                            Text("AFTER EXTENSION")
                            Spacer()
                            Text(m.rate == nil ? "Check price" : String(format:"%.2f",(m.rate ?? 0)*Double((m.paid ?? 0)+amount)/60))
                        }
                        barcode
                    } else if let list = m.recent,!list.isEmpty {
                        ScrollView(.horizontal){
                            HStack {
                                Text("REUSE")
                                ForEach(list.indices,id:\.self){ i in
                                    let p = list[i]
                                    key("\(p.level) / \(p.bay)"){ change { $0.place = p } }
                                    key("Forget"){ change { value in value.recent?.removeAll { $0 == p } } }
                                }
                            }
                        }.frame(height:32)
                    } else {
                        Text("Found it keeps your last 12 places.").frame(height:30)
                    }
                }
            }.font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(asphalt)
                .padding(13).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading).background(Paper())
            if let draft, status == nil {
                HStack {
                    Spacer()
                    key("Cancel"){ self.draft = nil }
                    key("Save",true){
                        change { $0.correctLocation(draft) }
                        self.draft = nil
                    }.disabled(!draft.valid).opacity(draft.valid ? 1 : 0.5)
                }
            } else if status == nil {
                HStack {
                    if garage.saveError {
                        key("Unsaved · Retry"){ garage.save() }
                    } else if garage.alertError {
                        Text("Alert unavailable").foregroundStyle(stock)
                    } else if m.active {
                        Text("Pay the meter separately.").foregroundStyle(stock)
                    } else if m.place.bay.utf8.count>2048 || m.place.level.utf8.count>2048 {
                        Text("Shorten location").foregroundStyle(stock)
                    }
                    Spacer(minLength:0)
                    if m.active { key("Found it"){ change(true){ $0.clear() } } }
                    key(m.active ? "Extend" : "Park here",true) {
                        change(true){ $0.add(amount,at:Date()) }
                    }.disabled(!m.place.valid || m.rate == nil || (m.paid ?? 0)+amount>100000)

                }.font(.system(size:11,weight:.semibold))
            }
        }.padding(16).background(Concrete(color:asphalt))
    }
}
extension Place {
    var priceText:String {
        get { price ?? "" }
        set { price = newValue }
    }
}
