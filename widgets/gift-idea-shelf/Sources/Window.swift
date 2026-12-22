import SwiftUI
import DockMagicKit

struct WindowShelf:View {
    let c:PopupContext
    @ObservedObject var model = Store.shared
    @State var deleting = false
    @Environment(\.accessibilityReduceMotion) var reduce
    var data:Binding<Shelf> {
        c.isPreview ? .constant(c.previewExample == "Birthday form" ? Shelf(edit:Person()) : c.previewState == .empty ? Shelf() : Shelf.sample(.now,open:c.previewExample == "Untied")) : $model.shelf
    }
    var body:some View {
        let shelf = data.wrappedValue
        VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(0..<18,id:\.self) { i in
                    RoundedRectangle(cornerRadius:6).fill(i%2 == 0 ? cherry : cream)
                        .frame(height:22).overlay(alignment:.bottom) {
                            Circle().fill(.white).frame(width:5,height:5).shadow(color:gold,radius:4).shadow(color:.orange,radius:7).offset(y:6)
                        }
                }
            }.padding(.horizontal,15).padding(.top,10)
            HStack {
                Text("Gift Shelf").font(.system(size:25,weight:.bold,design:.serif))
                Spacer()
                if shelf.edit == nil && (c.isPreview ? c.previewState != .loading : model.ready) {
                    Button("+ Add birthday") { model.shelf.edit = Person(color:shelf.people.count%4) }
                        .font(.system(size:13,weight:.bold)).foregroundStyle(wine).padding(.horizontal,12).padding(.vertical,7).background(gold,in:Capsule())
                }
            }.padding(.horizontal,20).frame(height:60)
            if model.failed && !c.isPreview {
                Spacer()
                Button("Couldn’t load gifts · Try again") { Task { await model.load() } }
                Spacer()
            } else if c.isPreview ? c.previewState == .loading : !model.ready {
                welcome(true)
            } else if let edit = Binding(data.edit) {
                editor(edit)
            } else if shelf.people.isEmpty {
                welcome(false)
            } else {
                TimelineView(.periodic(from:.now,by:60)) { tick in
                    display(shelf,tick.date)
                }
                if let index = shelf.people.firstIndex(where:{$0.id == shelf.selected}) {
                    details(data.people[index])
                } else {
                    Spacer()
                    Image(systemName:"hand.tap.fill").font(.title2).foregroundStyle(gold)
                    Text(shelf.people.count > 4 ? "Scroll for more gifts · Open one for ideas" : "Open a gift to see ideas").font(.headline).padding(.top,8)
                    Spacer()
                }
            }
            if model.unsaved {
                Button("Changes not saved · Retry") { model.save() }.frame(height:32)
            } else {
                Button(model.off ? "Reminders off · Retry" : "With notifications  ·  14 days and 1 day before at 9 AM") { model.sync() }
                    .font(.system(size:12,weight:.medium)).foregroundStyle(gold).frame(height:36)
            }
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
        .foregroundStyle(cream).buttonStyle(.plain).font(.system(size:14,design:.rounded))
        .background(LinearGradient(colors:[Color(red:0.49,green:0.14,blue:0.14),wine,Color(red:0.13,green:0.045,blue:0.085)],startPoint:.top,endPoint:.bottom))
        .environment(\.locale,Locale(identifier:"en_US"))
        .onAppear { if !c.isPreview { model.sync() } }
    }
    func ledge()->some View {
        Capsule().fill(LinearGradient(colors:[cream,gold,Color.brown,wine],startPoint:.top,endPoint:.bottom)).frame(height:9).padding(.horizontal,14)
    }
    func welcome(_ loading:Bool)->some View {
        VStack(spacing:0) {
            Spacer()
            Parcel().frame(width:104,height:104).shadow(color:gold.opacity(0.3),radius:18)
            ledge()
            Text(loading ? "Loading your shelf" : "Who’s celebrating next?").font(.system(size:20,weight:.bold,design:.serif)).padding(.top,21)
            Text(loading ? "Getting birthdays and ideas ready" : "Add a birthday to wrap your first gift.").padding(.top,6)
            Spacer()
        }
    }
    func display(_ s:Shelf,_ now:Date)->some View {
        VStack(spacing:0) {
            ScrollView(.horizontal) {
                HStack(spacing:0) {
                    ForEach(s.sorted(now)) { p in
                        let d = p.days(now)
                        let active = s.selected == p.id
                        Button {
                            withAnimation(reduce ? nil : .easeInOut(duration:0.43)) { model.shelf.selected = active ? nil:p.id }
                        } label:{
                            VStack(spacing:2) {
                                Text(p.name).bold().lineLimit(1)
                                Text(d == 0 ? "Today" : d == 1 ? "Tomorrow":"\(d) days").font(.system(size:12)).foregroundStyle(gold)
                                Parcel(color:papers[p.color],open:active).frame(width:72,height:72)
                                    .shadow(color:gold.opacity(active ? 0.55:0.16),radius:8)
                            }.frame(width:98).contentShape(Rectangle())
                        }
                    }
                }.padding(.horizontal,6).frame(minWidth:404)
            }.frame(height:114).padding(.horizontal,16)
            ledge()
        }
    }
    func editor(_ p:Binding<Person>)->some View {
        let existing = model.shelf.people.contains { $0.id == p.wrappedValue.id }
        let name = p.wrappedValue.name.trimmingCharacters(in:.whitespacesAndNewlines)
        return VStack(spacing:16) {
            Parcel(color:papers[p.wrappedValue.color]).frame(width:64,height:64)
            TextField("Name",text:p.name).field()
            HStack {
                Picker("Birthday",selection:p.month) {
                    ForEach(1...12,id:\.self) { Text(months[$0-1]).tag($0) }
                }.onChange(of:p.wrappedValue.month) { _, m in p.day.wrappedValue = min(p.day.wrappedValue,daysIn(m)) }
                Picker("Day",selection:p.day) {
                    ForEach(1...daysIn(p.wrappedValue.month),id:\.self) { Text(String($0)).tag($0) }
                }.frame(width:102)
            }
            HStack {
                Button("Cancel") { deleting = false; model.shelf.edit = nil }
                Spacer()
                if existing {
                    Button(deleting ? "Confirm removal" : "Remove") {
                        if deleting {
                            let id = p.wrappedValue.id
                            model.shelf.people.removeAll { $0.id == id }
                            model.shelf.selected = nil
                            model.shelf.edit = nil
                            deleting = false
                            model.sync()
                        } else { deleting = true }
                    }
                }
                Spacer()
                Button("Save birthday") {
                    var person = p.wrappedValue
                    person.name = name
                    if let i = model.shelf.people.firstIndex(where:{$0.id == person.id}) { model.shelf.people[i] = person }
                    else { model.shelf.people.append(person) }
                    model.shelf.selected = person.id
                    model.shelf.edit = nil
                    deleting = false
                    model.sync()
                }.foregroundStyle(gold).bold().disabled(name.isEmpty)
            }
        }.padding(.horizontal,36).frame(maxHeight:.infinity)
    }
    func details(_ p:Binding<Person>)->some View {
        let person = p.wrappedValue
        let title = person.draft.title.trimmingCharacters(in:.whitespacesAndNewlines)
        func add() {
            guard !title.isEmpty else { return }
            var updated = p.wrappedValue
            updated.ideas.insert(updated.draft,at:0)
            updated.draft = Idea()
            p.wrappedValue = updated
        }
        return VStack(spacing:8) {
            HStack {
                Text(person.name).font(.headline).lineLimit(1)
                Text(person.dateLabel).fixedSize()
                Spacer()
                Button("Edit birthday") { model.shelf.edit = person }.foregroundStyle(gold)
            }
            HStack {
                TextField("Gift idea",text:p.draft.title).field().onSubmit(add)
                TextField("Price",text:p.draft.price).field().frame(width:88).onSubmit(add)
                Button("Add",action:add).foregroundStyle(gold).bold().disabled(title.isEmpty).frame(width:38,height:28)
            }
            ScrollView {
                if person.ideas.isEmpty { Text("Add an idea, then tick it when bought.").padding(.top,18) }
                ForEach(p.ideas) { idea in
                    HStack {
                        Button { idea.bought.wrappedValue.toggle() } label:{
                            Image(systemName:idea.wrappedValue.bought ? "checkmark.circle.fill":"circle").font(.title3).foregroundStyle(gold).frame(width:24,height:26)
                        }.help(idea.wrappedValue.bought ? "Mark as unbought":"Mark as bought")
                        TextField("Idea",text:idea.title).textFieldStyle(.plain)
                        TextField("Price",text:idea.price).textFieldStyle(.plain).frame(width:88)
                        Button { let id = idea.wrappedValue.id; p.ideas.wrappedValue.removeAll{$0.id == id} } label:{ Image(systemName:"trash").frame(width:30,height:26) }.help("Remove idea")
                    }
                }
            }
        }.padding(.horizontal,22).padding(.top,12)
    }
}
extension View {
    func field()->some View { textFieldStyle(.plain).padding(8).background(cream.opacity(0.13),in:RoundedRectangle(cornerRadius:8)) }
}
