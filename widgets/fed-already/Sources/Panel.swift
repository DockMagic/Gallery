import DockMagicKit
import SwiftUI

struct Panel:View {
    let context:PopupContext
    let k:Kitchen
    let now:Date
    let error:String?
    let example:String?
    @State private var tab:String?
    @State private var selectedPet:String?
    @State private var selectedDay:Date?
    @ObservedObject private var store = Pantry.shared
    var page:String { tab ?? example ?? (k.pets.isEmpty || k.people.isEmpty || k.times.isEmpty ? "Setup" : "Bowls") }
    var body:some View {
        VStack(spacing:14) {
            HStack {
                Image(systemName:"pawprint.fill").foregroundStyle(mint)
                Text("Fed Already").font(roundFont(23,.heavy))
                Spacer()
                if let slot = k.start(now), error == nil {
                    Text("Meal · " + clock(slot)).font(roundFont(14))
                }
            }
            if let error {
                HStack {
                    Text(error == "Loading" ? "Loading bowls" : error == "Unsaved" ? "Changes not saved" : "Couldn’t read your meal log")
                    if error != "Loading" {
                        Button("Retry") {
                            if store.ready { store.save() } else { Task { await store.load() } }
                        }
                    }
                }.padding()
            }
            if error == nil || error == "Unsaved" {
                HStack {
                    ForEach(["Bowls","Week","Setup"],id:\.self) { label in
                        Button { tab = label } label: {
                            Text(label).frame(maxWidth:.infinity).padding(.vertical,7)
                                .foregroundStyle(page == label ? ink : oat)
                                .background(page == label ? mint : Color.white.opacity(0.09),in:Capsule())
                        }.buttonStyle(.plain)
                    }
                }
                if page == "Setup" { setup }
                else if page == "Week" { week }
                else if let slot = k.start(now), !k.people.isEmpty && !k.pets.isEmpty {
                    HStack {
                        Text("Feeding as")
                        Picker("Feeding as",selection:Binding(get:{k.feeder ?? ""},set:{ name in store.edit{$0.selected = name} })) {
                            ForEach(k.people,id:\.self) { Text($0).tag($0) }
                        }.labelsHidden().frame(width:155)
                        Spacer()
                        if k.late(now) { Label("Late",systemImage:"bell.fill").foregroundStyle(.orange) }
                    }
                    ScrollView {
                        VStack(spacing:12) {
                            ForEach(k.pets,id:\.self) { pet in
                                row(k.serving(pet,slot))
                            }
                            HStack {
                                Text("Today").font(roundFont(15))
                                Spacer()
                                ForEach(k.slots(now),id:\.self) { time in
                                    VStack(spacing:2) {
                                        Text(clock(time)).font(roundFont(12))
                                        let count = k.pets.filter { k.serving($0,time).at != nil }.count
                                        Text(time > now ? "Later" : "\(count)/\(k.pets.count) fed").font(roundFont(10))
                                    }.foregroundStyle(time == slot ? mint : oat)
                                }
                            }.padding(10).background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:12))
                        }
                    }
                } else {
                    Bowl(item:Serving(pet:"",start:now),size:90)
                    Button("Set up pets, people and meals") { tab = "Setup" }
                }
            } else { Bowl(item:Serving(pet:"",start:now),size:100) }
            Spacer(minLength:0)
        }.font(roundFont(14,.semibold)).foregroundStyle(oat).padding(18)
        .frame(maxWidth:.infinity,maxHeight:.infinity).background(Mat()).environment(\.colorScheme,.dark)
    }

    func row(_ item:Serving) -> some View {
        HStack(spacing:14) {
            Bowl(surface:.popup(context),item:item,size:98)
            VStack(alignment:.leading,spacing:9) {
                Text(item.pet).font(roundFont(18,.heavy)).lineLimit(1)
                if let date = item.at {
                    Text("Fed · \(clock(date)) by \(item.who ?? "")").font(roundFont(13)).fixedSize(horizontal:false,vertical:true)
                } else { Text("Not fed yet").foregroundStyle(rust) }
                HStack {
                    Button {
                        store.edit { $0.change(item.pet,item.start,undo:item.at != nil,now:Date()) }
                    } label: {
                        Text(item.at == nil ? "Mark fed" : "Undo").padding(.horizontal,14).frame(height:31)
                            .background(item.at == nil ? ink : rust,in:Capsule()).foregroundStyle(oat)
                    }
                    Spacer()
                    treats(item)
                }.buttonStyle(.plain)
            }
        }.padding(13).foregroundStyle(ink).background(oat,in:RoundedRectangle(cornerRadius:18))
    }
    func treats(_ item:Serving) -> some View {
        HStack(spacing:4) {
            ForEach([-1,1],id:\.self) { delta in
                if delta == 1 { Text("\(item.treats) \(item.treats == 1 ? "treat" : "treats")").font(roundFont(12)) }
                Button {
                    store.edit { $0.change(item.pet,item.start,delta:delta,now:Date()) }
                } label: {
                    Image(systemName:delta == 1 ? "plus" : "minus").frame(width:24,height:24).background(ink.opacity(0.12),in:Circle())
                }.accessibilityLabel(delta == 1 ? "Add treat" : "Remove treat")
                .disabled(delta == 1 ? item.treats >= 999 : item.treats == 0)
            }
        }
    }
    func names(_ pet:Bool) -> some View {
        let list = pet ? k.pets : k.people
        let draft = (pet ? k.petDraft : k.personDraft) ?? ""
        let valid = !clean(draft).isEmpty && !list.contains{$0.lowercased() == clean(draft).lowercased()} && list.count < 12
        return VStack(alignment:.leading,spacing:6) {
            Text(pet ? "Pets" : "People").font(roundFont(16))
            HStack {
                TextField(pet ? "Pet name" : "Your name",text:Binding(get:{draft},set:{ v in
                    store.edit { d in
                        let value = String(v.unicodeScalars.prefix(60).map(String.init).joined().prefix(14))
                        if pet { d.petDraft = value } else { d.personDraft = value }
                    }
                })).textFieldStyle(.roundedBorder)
                Button(pet ? "Add pet" : "Add person") { store.edit { _ = $0.add(draft,pet:pet,now:Date()) } }.disabled(!valid)
            }
            if list.count >= 12 { Text("Limit reached (12)") }
            else if !valid && !draft.isEmpty { Text("Use a unique, nonblank name.") }
            if !list.isEmpty {
                ScrollView(.horizontal,showsIndicators:false) {
                    HStack {
                        ForEach(list,id:\.self) { name in
                            Button(name+"  ×") {
                                store.edit { d in
                                    if pet { d.pets.removeAll{$0 == name} }
                                    else { d.people.removeAll{$0 == name} }
                                }
                            }.help("Remove "+name)
                        }
                    }
                }
            }
        }
    }
    var setup:some View {
        let minute = (0..<1440).contains(k.timeDraft ?? -1) ? (k.timeDraft ?? 480) : 480
        return ScrollView {
            VStack(alignment:.leading,spacing:14) {
                if k.pets.isEmpty { Text("Add a pet, a person and a daily meal to begin.").foregroundStyle(mint) }
                names(true)
                names(false)
                VStack(alignment:.leading) {
                    Text("Daily meals · all pets").font(roundFont(16))
                    HStack {
                        Picker("Hour",selection:Binding(get:{minute/60},set:{ h in store.edit{$0.timeDraft = h*60+minute%60} })) {
                            ForEach(0..<24,id:\.self) { Text(String(format:"%02d",$0)) }
                        }.labelsHidden().frame(width:66)
                        Text(":")
                        Picker("Minute",selection:Binding(get:{minute%60},set:{ m in store.edit{$0.timeDraft = minute/60*60+m} })) {
                            ForEach(0..<60,id:\.self) { Text(String(format:"%02d",$0)) }
                        }.labelsHidden().frame(width:66)
                        Spacer()
                        Button(k.times.count >= 6 ? "6 meal limit" : "Add meal") { store.edit { _ = $0.schedule(minute) } }
                            .disabled(k.times.contains(minute) || k.times.count >= 6)
                    }
                    ScrollView(.horizontal,showsIndicators:false) {
                        HStack {
                            ForEach(k.times,id:\.self) { t in
                                Button(String(format:"%02d:%02d  ×",t/60,t%60)) { store.edit{$0.times.removeAll{$0 == t}} }.help("Remove meal")
                            }
                        }
                    }
                }
                Toggle("Remind me after 30 minutes",isOn:Binding(get:{k.reminders == true},set:{ v in
                    store.denied = false
                    store.edit { $0.reminders = v; $0.alerted = nil }
                })).toggleStyle(.switch)
                if store.denied { Text("Notifications unavailable. Only the Dock shows late meals.") }
                if !k.pets.isEmpty && !k.people.isEmpty && !k.times.isEmpty {
                    Button("View bowls") { tab = "Bowls" }.buttonStyle(.borderedProminent).tint(ink)
                }
            }.padding(3)
        }
    }
    func mark(_ state:MealState) -> some View {
        Image(systemName:state.symbol).font(.system(size:11,weight:.bold))
            .foregroundStyle(state == .fed ? mint : state == .missed ? Color.orange : oat)
    }
    func cell(_ entries:[Serving], active:Bool) -> some View {
        VStack(spacing:2) {
            if entries.isEmpty { Text("–") }
            ForEach(Array(stride(from:0,to:entries.count,by:3)),id:\.self) { index in
                HStack(spacing:1) {
                    ForEach(entries.dropFirst(index).prefix(3),id:\.start) { e in
                        VStack(spacing:1) {
                            mark(k.state(e,at:now))
                            Circle().fill(e.treats > 0 ? Color.yellow : .clear).frame(width:4,height:4)
                        }
                    }
                }
            }
        }.frame(width:41).frame(minHeight:40)
        .background(.white.opacity(active ? 0.18 : 0.065),in:RoundedRectangle(cornerRadius:8))
        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(active ? mint : .clear,lineWidth:1.5))
    }
    var week:some View {
        let days = k.weekDays(now)
        let entries = k.history(now).sorted { $0.start < $1.start }
        let pets = k.pets + Set(entries.map(\.pet)).subtracting(k.pets).sorted()
        let pet = selectedPet.flatMap { pets.contains($0) ? $0 : nil } ?? pets.first ?? ""
        let day = selectedDay.flatMap { days.contains($0) ? $0 : nil } ?? days.last ?? now
        return ScrollView {
            VStack(alignment:.leading,spacing:10) {
                HStack(spacing:4) {
                    Text("Pet").frame(width:78,alignment:.leading)
                    ForEach(days,id:\.self) { d in
                        VStack(spacing:1) {
                            Text(d.formatted(.dateTime.locale(Locale(identifier:"en_US")).weekday(.abbreviated)))
                            Text(String(Calendar.current.component(.day,from:d)))
                        }.frame(width:41).foregroundStyle(d == days.last ? mint : oat)
                    }
                }.font(roundFont(12))
                ForEach(pets,id:\.self) { name in
                    HStack(spacing:4) {
                        Text(name).font(roundFont(13)).frame(width:78,alignment:.leading)
                        ForEach(days,id:\.self) { d in
                            let meals = entries.filter { $0.pet == name && Calendar.current.isDate($0.start,inSameDayAs:d) }
                            Button {
                                selectedPet = name
                                selectedDay = d
                            } label: { cell(meals,active:pet == name && day == d) }
                            .buttonStyle(.plain).accessibilityLabel(name + " " + d.formatted(date:.numeric,time:.omitted))
                        }
                    }
                }
                HStack(spacing:5) {
                    ForEach([MealState.fed,.missed,.due,.later],id:\.rawValue) { status in
                        mark(status)
                        Text(status.rawValue)
                        Spacer(minLength:1)
                    }
                    Circle().fill(.yellow).frame(width:6,height:6)
                    Text("Treats")
                }.font(roundFont(11))
                if pets.isEmpty {
                    Text("Add pets and daily meals in Setup to start your week.")
                } else {
                    details(pet,day,entries.filter { $0.pet == pet && Calendar.current.isDate($0.start,inSameDayAs:day) })
                }
            }
        }
    }
    func details(_ pet:String,_ day:Date,_ meals:[Serving]) -> some View {
        VStack(alignment:.leading,spacing:10) {
            Text(pet+" · "+day.formatted(.dateTime.locale(Locale(identifier:"en_US")).weekday(.wide).month().day())).font(roundFont(16))
            if meals.isEmpty { Text("No meals tracked this day.") }
            ForEach(meals,id:\.start) { entry in
                HStack {
                    let state = k.state(entry,at:now)
                    mark(state)
                    VStack(alignment:.leading,spacing:2) {
                        Text(clock(entry.start)+" · "+state.rawValue)
                        if let at = entry.at {
                            Text((entry.who ?? "")+" at "+clock(at)+(Calendar.current.isDate(at,inSameDayAs:day) ? "" : " next day")).font(roundFont(12))
                        }
                    }
                    Spacer()
                    if entry.start <= now { treats(entry).buttonStyle(.plain) }
                    if entry.at != nil {
                        Button("Undo") { store.edit { $0.change(pet,entry.start,undo:true,now:Date()) } }
                    }
                }
            }
        }.frame(maxWidth:.infinity,alignment:.leading).padding(12).background(ink.opacity(0.75),in:RoundedRectangle(cornerRadius:14))
    }
}
