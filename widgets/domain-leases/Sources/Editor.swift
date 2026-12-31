import SwiftUI

struct Editor:View {
    @ObservedObject var drawer:Drawer
    let remove:(UUID)->Void
    let calendarPreview:Bool
    @State private var confirming = false
    @State private var picking:String?
    var draft:Draft { drawer.book.draft ?? Draft() }
    func binding<T>(_ path:WritableKeyPath<Draft,T>) -> Binding<T> {
        Binding(get:{ draft[keyPath:path] },set:{ value in
            guard var item = drawer.book.draft else { return }
            item[keyPath:path] = value
            drawer.edit(item)
        })
    }
    var body:some View {
        VStack(alignment:.leading,spacing:10) {
            HStack {
                Text(draft.editing == nil ? "New lease deed" : "Edit lease deed")
                    .font(.system(size:21,weight:.bold,design:.serif))
                Spacer()
                if draft.editing != nil {
                    Button("Delete…") { confirming = true }.buttonStyle(Press(paper:true))
                }
            }
            if confirming, let id = draft.editing {
                Text("Delete \(drawer.book.leases.first(where: { $0.id == id })?.name ?? "this deed") and its reminders?")
                    .font(.system(size:16,weight:.semibold)).fixedSize(horizontal:false,vertical:true)
                HStack {
                    Button("Keep deed") { confirming = false }.buttonStyle(Press(paper:true))
                    Button("Delete deed") { remove(id) }.buttonStyle(Press(danger:true))
                }
                Spacer()
            } else {
                ScrollView {
                    VStack(alignment:.leading,spacing:8) {
                        field("Domain","Registered domain",\.domain)
                        field("Client","Optional client name",\.client)
                        field("Yearly cost","USD · optional",\.cost)
                        if let name = draft.name, !Domain.supported(name) {
                            Text("This ending can only be entered by hand.").fontWeight(.bold).foregroundStyle(Color.brownInk)
                        } else {
                            HStack {
                                Button(draft.manual ? "Use public record" : "Enter by hand") {
                                    binding(\.manual).wrappedValue.toggle()
                                }.buttonStyle(Press(paper:true))
                                Text(draft.manual ? "Manual dates" : ".com and .net lookup")
                            }
                        }
                        if draft.byHand {
                            HStack {
                                pick("Expiry",draft.expires)
                                pick("Created",draft.created)
                                if draft.created != nil {
                                    Button("Clear") { binding(\.created).wrappedValue = nil }.buttonStyle(Press(paper:true))
                                }
                            }
                            field("Registrar","Optional registrar",\.registrar)
                            field("Status","Optional status",\.status)
                            field("Nameservers","Separate with commas",\.servers)
                        } else {
                            Text("Filing reads the registrar, creation and expiry dates, status and nameservers. Registry dates use UTC.")
                                .foregroundStyle(Color.brownInk).lineSpacing(2)
                                .fixedSize(horizontal:false,vertical:true).padding(.vertical,7)
                        }
                    }.padding(3)
                }
                if !drawer.message.isEmpty {
                    Text(drawer.message).fontWeight(.semibold).foregroundStyle(Term.urgent.printColor).fixedSize(horizontal:false,vertical:true)
                }
                HStack {
                    Button("Cancel") { drawer.edit(nil) }.buttonStyle(Press(paper:true))
                    Spacer()
                    Button(drawer.filing ? "Reading record…" : draft.editing == nil ? "File deed" : "Save changes") {
                        Task { await drawer.file() }
                    }.keyboardShortcut(.defaultAction).buttonStyle(Press())
                }
            }
        }.font(.system(size:13)).foregroundStyle(Color.ink).disabled(drawer.filing || picking != nil)
        .padding(19).background(Paper()).environment(\.colorScheme,.light)
        .overlay {
            if let picking = calendarPreview ? "Expiry" : picking {
                ZStack {
                    Color.ink.opacity(0.52)
                    MonthPage(day:(picking == "Expiry" ? draft.expires : draft.created) ?? drawer.today,
                              title:picking,today:drawer.today) { date in
                        if let date { binding(picking == "Expiry" ? \.expires : \.created).wrappedValue = date }
                        self.picking = nil
                    }
                }
            }
        }.padding(.horizontal,17).padding(.vertical,12)
    }
    func pick(_ title:String,_ day:Day?) -> some View {
        VStack(alignment:.leading,spacing:3) {
            Text(title).fontWeight(.semibold)
            Button(day?.label ?? (title == "Expiry" ? "Pick date" : "Optional")) {
                picking = title
            }.buttonStyle(Press())
        }
    }
    func field(_ label:String,_ hint:String,_ key:WritableKeyPath<Draft,String>) -> some View {
        HStack {
            Text(label).fontWeight(.semibold).frame(width:90,alignment:.leading)
            TextField(hint,text:binding(key)).textFieldStyle(.plain)
                .padding(7).background(RoundedRectangle(cornerRadius:4).fill(.white.opacity(0.48)))
                .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(Color.brownInk.opacity(0.42)))
                .accessibilityLabel(label)
        }
    }
}

struct MonthPage:View {
    let day:Day
    let title:String
    let today:Day
    let finish:(Day?)->Void
    @State private var shift = 0
    var first:Day {
        let base = Day(day.year,day.month,1)
        return Day(Day.calendar.date(byAdding:.month,value:shift,to:base.date) ?? base.date)
    }
    var body:some View {
        let start = first
        let offset = Day.calendar.component(.weekday,from:start.date)-1
        VStack(spacing:10) {
            Text("Choose \(title.lowercased()) date").font(.system(size:17,weight:.bold,design:.serif))
            HStack {
                arrow(-12,"«")
                arrow(-1,"‹")
                Text("\(Day.months[start.month-1]) \(String(start.year))").font(.system(size:15,weight:.bold)).frame(width:90)
                arrow(1,"›")
                arrow(12,"»")
            }
            LazyVGrid(columns:Array(repeating:GridItem(.fixed(38),spacing:5),count:7),spacing:4) {
                ForEach(["Su","Mo","Tu","We","Th","Fr","Sa"],id:\.self) { Text($0).bold() }
                ForEach(0..<42,id:\.self) { index in
                    let date = start.plus(index-offset)
                    if date.month == start.month {
                        Button {
                            finish(date)
                        } label:{
                            Text(String(date.day)).frame(width:36,height:28)
                                .background(RoundedRectangle(cornerRadius:5).fill(date == day ? Color.enamel : Color.brass.opacity(0.21)))
                                .foregroundStyle(date == day ? Color.vellum : Color.ink)
                        }.buttonStyle(.plain)
                    } else { Color.clear.frame(height:28) }
                }
            }
            HStack {
                Button("Cancel") { finish(nil) }.buttonStyle(Press(paper:true))
                Spacer()
                Button("Today") { finish(today) }.buttonStyle(Press())
            }
        }.frame(width:308).font(.system(size:13)).foregroundStyle(Color.ink).padding(16).background(Paper())
    }
    func arrow(_ months:Int,_ text:String) -> some View {
        let year = Day(Day.calendar.date(byAdding:.month,value:months,to:first.date) ?? first.date).year
        return Button(text) { shift += months }.buttonStyle(Press(paper:true))
            .accessibilityLabel((months < 0 ? "Previous " : "Next ") + (abs(months) == 1 ? "month" : "year"))
            .disabled(year < 1900 || year > today.year+100)
    }
}
