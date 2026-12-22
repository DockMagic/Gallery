import SwiftUI

extension PlannerPopup {
    func weekPage(_ left:Bool) -> some View {
        let dates = Dates.week(day)
        return VStack(alignment:.leading,spacing:0) {
            HStack {
                if left {
                    Text("Week of " + Dates.label(dates[0],"MMM d")).font(serif(22,bold:true))
                    Spacer()
                    arrows
                } else {
                    Image(systemName:"hand.draw")
                    Text("Drag an entry to another day").font(.system(size:13,weight:.medium))
                }
            }.foregroundStyle(left ? Color.ink : Color.pine).frame(height:49)
            ForEach(left ? 0..<4 : 4..<7,id:\.self) { n in
                dayBlock(dates[n])
            }
            if !left { Ridge().frame(height:110).padding(.bottom,-21).padding(.horizontal,-21) }
        }
    }
    func dayBlock(_ d:Date) -> some View {
        let sheet = store.book[d]
        let here = Dates.key(d) == Dates.key(today)
        return VStack(alignment:.leading,spacing:0) {
            Rule()
            Button { go(.day,d) } label:{
                HStack {
                    Text(Dates.label(d,"EEEE, MMM d")).font(serif(16,bold:true))
                    Spacer()
                    if sheet.items.count > 3 { Text("\(sheet.items.count) ↓").font(.system(size:11)) }
                    if !sheet.notes.clean.isEmpty { Image(systemName:"note.text").font(.system(size:13)) }
                    Image(systemName:"chevron.right").font(.system(size:11))
                }.frame(height:30).contentShape(Rectangle())
            }.foregroundStyle(here ? Color.brick : Color.pine)
            if sheet.items.isEmpty {
                Button("Add a plan") { go(.day,d) }.font(.system(size:13)).foregroundStyle(Color.pencil)
                Spacer(minLength:0)
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:0) {
                        ForEach(sheet.items) { item in
                            HStack(spacing:5) {
                                Image(systemName:item.done ? "checkmark.circle.fill" : "line.3.horizontal").font(.system(size:11))
                                Text(item.hour < 0 ? "Priority" : Dates.time(item.hour)).font(.system(size:11,weight:.semibold)).frame(width:44,alignment:.leading)
                                Text(item.text).font(.system(size:13)).lineLimit(1)
                                Spacer(minLength:0)
                            }.foregroundStyle(item.done ? Color.pencil : Color.ink).frame(height:26)
                                .contentShape(Rectangle())
                                .draggable(item.id.uuidString) { Text(item.text).padding(8).background(Color.linen).foregroundStyle(Color.ink) }
                                .help(item.text)
                        }
                    }
                }.frame(height:78)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background(target == Dates.key(d) ? Color.pine.opacity(0.15) : .clear).contentShape(Rectangle())
        .dropDestination(for:String.self) { values,_ in
            guard let value = values.first, let id = UUID(uuidString:value),
                  let source = Dates.week(d).first(where:{ store.book[$0].items.contains(where:{ $0.id == id }) }) else { return false }
            changed()
            return store.book.move(id,from:source,to:d)
        } isTargeted: { active in
            if active { target = Dates.key(d) } else if target == Dates.key(d) { target = nil }
        }
    }
    var monthPage: some View {
        VStack(spacing:0) {
            HStack {
                Text(Dates.label(day,"MMMM yyyy")).font(serif(22,bold:true))
                Spacer()
                arrows
            }.frame(height:56)
            HStack(spacing:0) {
                ForEach(["Mon","Tue","Wed","Thu","Fri","Sat","Sun"],id:\.self) { name in
                    Text(name).font(.system(size:11,weight:.semibold)).foregroundStyle(Color.pine).frame(maxWidth:.infinity)
                }
            }.padding(.vertical,12)
            let days = Dates.month(day)
            ForEach(0..<6,id:\.self) { i in
                Rule()
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { j in
                        let date = days[i*7+j]
                        monthCell(date)
                    }
                }
            }
            Rule()
            HStack(spacing:6) {
                Circle().fill(Color.pine).frame(width:5,height:5)
                Text("Plans or notes").font(.system(size:12)).foregroundStyle(Color.pencil)
                Spacer()
            }.padding(.top,15)
        }
    }
    func monthCell(_ d:Date) -> some View {
        let active = Dates.key(day) == Dates.key(d)
        let here = Dates.key(today) == Dates.key(d)
        let inMonth = Dates.calendar.isDate(d,equalTo:day,toGranularity:.month)
        return Button { go(.month,d) } label:{
            VStack(spacing:4) {
                Text(Dates.label(d,"d")).font(serif(15,bold:inMonth))
                    .foregroundStyle(active ? .white : inMonth ? Color.ink : Color.pencil)
                    .frame(width:30,height:30).background(active ? Color.brick : .clear,in:Circle())
                    .overlay(Circle().strokeBorder(here ? Color.brick : .clear))
                Circle().fill(store.book[d].empty ? Color.clear : Color.pine).frame(width:5,height:5)
            }.frame(maxWidth:.infinity,maxHeight:.infinity).contentShape(Rectangle())
        }
    }
    var agenda: some View {
        VStack(alignment:.leading,spacing:12) {
            Text(Dates.label(day,"EEEE, MMM d")).font(serif(22,bold:true)).foregroundStyle(Color.brick).frame(height:56)
            Button { go(.day,day) } label:{ Label("Open day",systemImage:"arrow.right.circle").foregroundStyle(Color.pine) }
            Rule()
            ScrollView {
                VStack(alignment:.leading,spacing:12) {
                    if page.empty { Text("No plans yet. Open the day to start.").foregroundStyle(Color.pencil) }
                    ForEach(page.items) { item in
                        HStack(alignment:.firstTextBaseline) {
                            Text(item.hour < 0 ? "Priority" : Dates.time(item.hour)).font(.system(size:12,weight:.semibold)).foregroundStyle(Color.pine).frame(width:45,alignment:.leading)
                            Text(item.text)
                            if item.done { Image(systemName:"checkmark.circle.fill").foregroundStyle(Color.pine) }
                        }
                        Rule()
                    }
                    if !page.notes.clean.isEmpty { heading("Notes","pencil.line"); Text(page.notes).font(serif(15)) }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }
            Ridge().frame(height:95).padding(.horizontal,-21).padding(.bottom,-21)
        }
    }
    func searchPage(_ left:Bool) -> some View {
        let hits = store.book.search(query)
        return VStack(alignment:.leading,spacing:14) {
            if left {
                Text(hits.count == 1 ? "1 match" : "\(hits.count) matches").font(serif(23,bold:true))
                Rule()
                ScrollView {
                    LazyVStack(alignment:.leading,spacing:6) {
                        ForEach(hits.indices,id:\.self) { i in
                            let hit = hits[i]
                            Button { selectedHit = i } label:{
                                VStack(alignment:.leading,spacing:4) {
                                    Text(hit.label).font(.system(size:12,weight:.semibold)).foregroundStyle(Color.pine).lineLimit(1)
                                    Text(hit.text).lineLimit(2)
                                }.frame(maxWidth:.infinity,alignment:.leading).padding(7)
                                    .background(selectedHit == i ? Color.pine.opacity(0.1) : .clear,in:RoundedRectangle(cornerRadius:5))
                            }
                        }
                    }
                }
            } else {
                if hits.indices.contains(selectedHit) {
                    let hit = hits[selectedHit]
                    Text(hit.label).font(serif(18,bold:true)).lineLimit(2)
                    Button {
                        go(hit.date == nil ? .lists : .day,hit.date ?? day,list:hit.list)
                    } label:{ Label(hit.date == nil ? "Open list" : "Open day",systemImage:"arrow.right.circle").foregroundStyle(Color.brick) }
                    Rule()
                    ScrollView { Text(hit.text).font(serif(16)).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading) }
                } else {
                    Text("Try another word or date.").font(serif(18))
                    Spacer()
                }
                Ridge().frame(height:95).padding(.horizontal,-21).padding(.bottom,-21)
            }
        }
    }
}
