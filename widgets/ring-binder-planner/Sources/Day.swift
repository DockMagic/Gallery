import SwiftUI

struct Rule: View {
    var body: some View { Rectangle().fill(Color.rule).frame(height:0.75) }
}
struct Tick: View {
    var done: Bool
    var action: () -> Void
    var body: some View {
        Button(action:action) {
            Image(systemName:done ? "checkmark.circle.fill" : "circle")
                .font(.system(size:16)).foregroundStyle(done ? Color.pine : Color(0xa68e71))
                .frame(width:21,height:23).contentShape(Rectangle())
        }.accessibilityLabel(done ? "Mark unfinished" : "Mark complete")
    }
}
extension PlannerPopup {
    func heading(_ text:String,_ image:String) -> some View {
        HStack(spacing:7) {
            Image(systemName:image).font(.system(size:13,weight:.medium))
            Text(text.uppercased()).font(.system(size:12,weight:.bold)).tracking(1.7)
        }.foregroundStyle(Color.pine)
    }
    func update(_ date:Date,_ edit:(inout Page)->Void) {
        changed()
        edit(&store.book[date])
    }
    var schedule: some View {
        let count = page.items.filter(\.pending).count
        return VStack(alignment:.leading,spacing:0) {
            HStack(spacing:10) {
                Text(Dates.label(day,"d")).font(serif(47,bold:true)).foregroundStyle(Color.brick)
                VStack(alignment:.leading,spacing:2) {
                    Text(Dates.label(day,"EEEE")).font(serif(21,bold:true)).minimumScaleFactor(0.82)
                    Text(Dates.label(day,"MMMM yyyy")).font(serif(15)).foregroundStyle(Color.pencil)
                }
                Spacer(minLength:0)
                arrows
            }.lineLimit(1).frame(height:54)
            HStack {
                heading("Schedule","clock")
                Spacer()
                Text("Scroll for all hours").font(.system(size:12)).foregroundStyle(Color.pencil)
            }.padding(.top,17).padding(.bottom,9)
            Rule()
            GeometryReader { area in
                ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing:0) {
                        if page.events.contains(where: { $0.hour == -1 }) {
                            hours(-1,area.size.height/11)
                        }
                        ForEach(0..<24,id:\.self) { hour in hours(hour,area.size.height/11) }
                    }.padding(.trailing,5)
                }
                .defaultScrollAnchor(UnitPoint(x:0,y:7.0/13))
                .onAppear { reader.scrollTo(startHour,anchor:.top) }
                .onChange(of:day) { _,_ in reader.scrollTo(startHour,anchor:.top) }
                }
            }
            Rule()
            Button {
                undoCarry = store.book
                let moved = store.book.carry(day)
                notice = "Moved \(moved) to " + Dates.label(Dates.add(day,1),"MMM d")
            } label:{
                HStack(spacing:6) {
                    Image(systemName:"arrow.turn.down.right")
                    Text(Dates.key(day) == Dates.key(today) ? "Carry to tomorrow" : "Carry to " + Dates.label(Dates.add(day,1),"MMM d"))
                    Spacer()
                    Text("\(count) open")
                }.frame(height:33).padding(.horizontal,11)
                    .background(Color.pine.opacity(0.1),in:RoundedRectangle(cornerRadius:6))
            }.font(.system(size:13,weight:.semibold)).foregroundStyle(Color.pine)
                .disabled(count == 0).padding(.top,12)
        }
    }
    var startHour: Int { min(7,page.events.filter { !$0.text.clean.isEmpty }.map(\.hour).min() ?? 7) }
    func hours(_ hour:Int,_ height:CGFloat) -> some View {
        let entries = page.events.filter { $0.hour == hour }
        return VStack(spacing:0) {
            ForEach(0..<max(1,entries.count),id:\.self) { index in
                let item = entries.indices.contains(index) ? entries[index] : Entry(hour:hour)
                HStack(spacing:4) {
                    Text(index == 0 ? Dates.time(hour) : "").font(.system(size:hour < 0 ? 11 : 12,weight:.medium)).monospacedDigit()
                        .foregroundStyle(Color.pencil).frame(width:hour < 0 ? 48 : 39,alignment:.trailing)
                    editable(item,placeholder:hour == 9 && index == 0 ? "Add a plan" : "",label:Dates.time(hour)) { change in
                        update(day) { sheet in
                            var indices = sheet.events.indices.filter { sheet.events[$0].hour == hour }
                            if !indices.indices.contains(index) {
                                sheet.events.append(Entry(hour:hour))
                                indices.append(sheet.events.count-1)
                            }
                            change(&sheet.events[indices[index]])
                        }
                    }
                    if !item.text.clean.isEmpty || index > 0 {
                        Button {
                            update(day) { sheet in
                                if item.text.clean.isEmpty { _ = sheet.take(item.id) }
                                else { sheet.events.append(Entry(hour:hour)) }
                            }
                        } label:{ Image(systemName:item.text.clean.isEmpty ? "minus" : "plus").font(.system(size:12)).frame(width:20,height:24) }
                            .accessibilityLabel(item.text.clean.isEmpty ? "Remove line" : "Add another at this hour")
                            .foregroundStyle(Color.pencil)
                    }
                }.frame(height:height-0.75)
                Rule()
            }
        }.id(hour)
    }
    func editable(_ item:Entry,placeholder:String,label:String,edit:@escaping (@escaping (inout Entry)->Void)->Void) -> some View {
        HStack(spacing:6) {
            Tick(done:item.done) {
                withAnimation(reduced ? nil : .easeInOut(duration:0.16)) { edit { $0.done.toggle() } }
            }.disabled(item.text.clean.isEmpty)
            TextField("",text:Binding(get:{ item.text },set:{ value in
                edit { $0.text = value; if value.clean.isEmpty { $0.done = false } }
            }),prompt:Text(placeholder).foregroundColor(.pencil))
            .accessibilityLabel(label)
            .foregroundStyle(item.done ? Color.pencil : Color.ink)
            .help(item.text.isEmpty ? label : item.text)
        }
    }
    var journal: some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:0) {
                ForEach(Dates.week(day),id:\.self) { d in
                    let here = Dates.key(day) == Dates.key(d)
                    Button { go(.day,d) } label:{
                        VStack(spacing:6) {
                            Text(Dates.label(d,"EEE")).font(.system(size:11,weight:.medium)).foregroundStyle(Color.pencil)
                            Text(Dates.label(d,"d")).font(serif(15,bold:true)).foregroundStyle(here ? Color.white : Color.ink)
                                .frame(width:28,height:28).background(here ? Color.brick : Color.clear,in:Circle())
                        }.frame(maxWidth:.infinity)
                    }
                }
            }.frame(height:54)
            heading("Top three","star").padding(.top,17).padding(.bottom,9)
            Rule()
            ForEach(0..<3,id:\.self) { i in
                HStack(spacing:10) {
                    Text("\(i+1)").font(.custom("Georgia-Italic",size:17)).foregroundStyle(Color.brick)
                        .frame(width:15)
                    editable(page.priorities[i],placeholder:"Priority \(i+1)",label:"Priority \(i+1)") { change in
                        update(day) { change(&$0.priorities[i]) }
                    }
                }.frame(height:37)
                Rule()
            }
            heading("Notes","pencil.line").padding(.top,23).padding(.bottom,8)
            Rule()
            ZStack(alignment:.topLeading) {
                if page.notes.isEmpty {
                    Text("Write a note here…").foregroundStyle(Color.pencil).padding(.top,6)
                }
                TextEditor(text:Binding(get:{ store.book[day].notes },set:{ value in update(day) { $0.notes = value } }))
                    .font(serif(15)).lineSpacing(5).scrollContentBackground(.hidden)
                    .padding(.leading,-5).padding(.top,6).accessibilityLabel("Notes")
            }
            Ridge().frame(height:102).padding(.leading,-24).padding(.trailing,-21).padding(.bottom,-21)
        }
    }
}
