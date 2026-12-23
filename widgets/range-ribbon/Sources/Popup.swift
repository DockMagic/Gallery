import SwiftUI

struct BindingTrim: ViewModifier {
    var selected = false
    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius:8,style:.continuous)
        content.background {
            shape.fill(selected ? Color.honey.gradient : Color.velvet.gradient)
                .shadow(color:.black.opacity(0.38),radius:1,y:2)
            shape.inset(by:2.5).strokeBorder(selected ? Color.mulberry.opacity(0.42) : Color.flax.opacity(0.4),
                                            style: StrokeStyle(lineWidth:0.9,dash:[3,2.5]))
        }
    }
}
struct TabStyle: ButtonStyle {
    var selected = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:13,weight:.semibold,design:.rounded))
            .padding(.horizontal,9).frame(minHeight:31)
            .foregroundStyle(selected ? Color.mulberry : .linen)
            .modifier(BindingTrim(selected:selected))
            .brightness(configuration.isPressed ? -0.15 : 0)
            .contentShape(Rectangle())
    }
}
extension View {
    func panel() -> some View {
        self.padding(12).background {
            RoundedRectangle(cornerRadius:12).fill(Color.black.opacity(0.18))
            RoundedRectangle(cornerRadius:12).strokeBorder(Color.flax.opacity(0.23))
        }
    }
}
func stamp(_ date: Date, year: Bool = false) -> String {
    let fmt = DateFormatter()
    fmt.locale = Locale(identifier:"en_US_POSIX")
    fmt.dateFormat = year ? "MMM d, yyyy · HH:mm" : "MMM d · HH:mm"
    return fmt.string(from:date)
}
struct RibbonPopup: View {
    @ObservedObject var model: LoomModel
    var example: String?
    @State private var page = "Log"
    @State private var picking = false
    @State private var deletion: UUID?
    @State private var message = ""
    @State private var replacing: UUID?
    var book: Book { model.book }
    var stats: Summary { model.summary }
    var draft: Draft { book.draft }
    var unit: UnitChoice { book.unit }
    var section: String { example ?? page }
    var targetText: String { "\(unit.show(book.target.low))–\(unit.show(book.target.high)) \(unit.rawValue)" }
    var body: some View {
        VStack(spacing:12) {
            HStack {
                Text("Range Ribbon").font(.system(size:26,weight:.semibold,design:.serif))
                Spacer()
                if model.phase == .ready || model.phase == .unsaved {
                    ForEach(UnitChoice.allCases,id:\.self) { option in
                        Button(option.rawValue) {
                            var next = book
                            if next.changeUnit(option) { model.update(next); message = "" }
                            else {
                                let entryInvalid = !draft.field.text.isEmpty && draft.field.value(unit) == nil
                                navigate(entryInvalid ? "Log" : "Target")
                                message = "Correct or clear the unfinished value first."
                            }
                        }.buttonStyle(TabStyle(selected:unit == option))
                    }
                }
            }
            if model.phase == .loading || model.phase == .failed {
                unavailable
            } else {
                banner
                HStack(spacing:8) {
                    Button("Log") { navigate("Log") }.buttonStyle(TabStyle(selected:section == "Log"))
                    Button("History") { navigate("History") }.buttonStyle(TabStyle(selected:section == "History"))
                    Spacer()
                    Button("Target  \(targetText)") { navigate("Target") }.buttonStyle(TabStyle(selected:section == "Target"))
                }
                if model.phase == .unsaved {
                    HStack {
                        Text("Changes unsaved. Check storage before closing.")
                        Spacer()
                        Button("Retry") { model.flush() }
                    }.foregroundStyle(Band.above.dye)
                }
                if section == "History" { history }
                else if section == "Target" { targetPanel }
                else {
                    editor
                    if stats.items.isEmpty { firstRun } else { report }
                }
            }
        }
        .buttonStyle(TabStyle()).font(.system(size:13,weight:.medium,design:.rounded))
        .monospacedDigit().foregroundStyle(Color.linen)
        .padding(18).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.top)
        .background { Cloth() }
        .overlay {
            if picking || section == "Date picker" {
                ZStack {
                    Color.mulberry.opacity(0.86)
                    DateLoom(date:draft.time ?? Date()) { result in
                        if let result { modify { $0.draft.time = result } }
                        picking = false
                    }
                }
            }
        }
        .onAppear { model.refresh() }
    }
    func navigate(_ tab: String) {
        page = tab
        deletion = nil
        replacing = nil
        message = ""
    }
    func modify(_ change: (inout Book) -> Void) {
        var next = book
        change(&next)
        message = ""
        model.update(next)
    }
    var banner: some View {
        VStack(spacing:10) {
            HStack(spacing:12) {
                VStack(alignment:.leading,spacing:1) {
                    Text("Last 14 days").foregroundStyle(Color.flax)
                    Text(stats.percent(.inside)).font(.system(size:33,weight:.bold)).lineLimit(1).minimumScaleFactor(0.8).foregroundStyle(Color.sea)
                    Text("In range")
                }.frame(width:94,alignment:.leading)
                Loom(stats:stats,event:model.pull).frame(height:66)
                VStack(alignment:.trailing,spacing:2) {
                    Text("Latest glucose").foregroundStyle(Color.flax)
                    if let item = stats.items.first {
                        let band = book.target.band(item.ticks)
                        Text(unit.show(item.ticks)).font(.system(size:26,weight:.bold)).lineLimit(1).minimumScaleFactor(0.78).foregroundStyle(band.dye)
                        Text("\(band.mark) \(unit.rawValue)").foregroundStyle(band.dye)
                    } else {
                        Text("No reading").font(.headline)
                    }
                }.frame(width:98,alignment:.trailing)
            }
            HStack(spacing:0) {
                ForEach(Band.allCases,id:\.self) { band in
                    HStack(spacing:5) {
                        Text(band.mark).bold()
                        Text(band.rawValue)
                        Text(stats.percent(band)).bold()
                    }.foregroundStyle(band.dye).frame(maxWidth:.infinity)
                }
            }.frame(height:28).background(Color.black.opacity(0.22),in:Capsule())
        }
    }
    func field(_ title: String, _ key: WritableKeyPath<Draft,EntryField>, fallback:Int? = nil) -> some View {
        let binding = Binding<String>(get:{
            let s = draft[keyPath:key].text
            return s.isEmpty && fallback != nil && !changingTarget ? fallback.map(unit.show) ?? "" : s
        },set:{ value in
            modify { next in
                if fallback != nil && !changingTarget {
                    next.draft.lower.display(next.target.low,unit)
                    next.draft.upper.display(next.target.high,unit)
                }
                if value.utf8.count <= 96 { next.draft[keyPath:key] = EntryField(text:value) }
                else { next.draft[keyPath:key] = EntryField(text:"Too long") }
            }
        })
        return TextField(title,text:binding,prompt:Text(title).foregroundColor(.flax.opacity(0.8)))
            .textFieldStyle(.plain).font(.system(size:16,weight:.semibold,design:.rounded))
            .padding(.horizontal,10).frame(height:34)
            .background(Color.mulberry,in:RoundedRectangle(cornerRadius:7))
            .overlay { RoundedRectangle(cornerRadius:7).strokeBorder(Color.honey.opacity(0.55)) }
            .accessibilityLabel(title)
    }
    var changingTarget: Bool { !draft.lower.text.isEmpty || !draft.upper.text.isEmpty }
    var editor: some View {
        VStack(spacing:9) {
            HStack {
                Text(draft.editing == nil ? "New reading" : "Edit reading").font(.headline)
                Spacer()
                if draft.time != nil { Button("Now") { modify { $0.draft.time = nil } } }
                Button { picking = true } label: {
                    HStack { Image(systemName:"calendar"); Text(draft.time.map { stamp($0,year:true) } ?? "Now") }
                }
            }
            HStack(spacing:6) {
                ForEach(Meal.allCases,id:\.self) { meal in
                    Button { modify { $0.draft.meal = meal } } label: {
                        Text(meal.rawValue).frame(maxWidth:.infinity)
                    }.buttonStyle(TabStyle(selected:draft.meal == meal))
                }
            }
            HStack(spacing:10) {
                field("Reading",\.field).onSubmit { submit() }
                Text(unit.rawValue).foregroundStyle(Color.flax)
                if draft.editing != nil || !draft.field.text.isEmpty || draft.time != nil {
                    Button(draft.editing != nil ? "Cancel" : "Clear") { modify { $0.cancelEntry() } }
                }
                Button(draft.editing == nil ? "Add reading" : "Save changes") { submit() }.buttonStyle(TabStyle(selected:true))
            }
            if !message.isEmpty { Text(message).foregroundStyle(Color.honey) }
        }.panel()
    }
    func submit() {
        var next = book
        let now = Date()
        guard (draft.time ?? now) <= now else { message = "Choose a time up to now."; return }
        guard let id = next.record(now:now) else {
            message = "Enter \(unit.hint) with at most one decimal place."
            return
        }
        model.update(next,stitch:id)
        message = model.summary.items.contains(where: { $0.id == id }) ? "" : "Saved in history outside the last 14 days."
    }
    var targetPanel: some View {
        VStack(alignment:.leading,spacing:16) {
            Text("Your target · \(unit.rawValue)").font(.title3.bold())
            Text("Both limits count as in range. Changes apply to all readings.").foregroundStyle(Color.flax)
            HStack {
                VStack(alignment:.leading) { Text("Lower limit"); field("Lower",\.lower,fallback:book.target.low) }
                VStack(alignment:.leading) { Text("Upper limit"); field("Upper",\.upper,fallback:book.target.high) }
            }
            Text("Use \(unit.hint) with up to one decimal place.")
            if !message.isEmpty { Text(message).foregroundStyle(Color.honey) }
            HStack {
                Button("Use 70–180 mg/dL") { modify {
                    $0.draft.lower.display(700,unit)
                    $0.draft.upper.display(1800,unit)
                } }
                Spacer()
                Button("Cancel") { modify { $0.draft.lower = EntryField(); $0.draft.upper = EntryField() }; navigate("Log") }
                Button("Save target") {
                    let l = changingTarget ? draft.lower.value(unit) : book.target.low
                    let u = changingTarget ? draft.upper.value(unit) : book.target.high
                    guard let l, let u, l < u, unit.show(l) != unit.show(u) else {
                        message = "Enter two valid limits with the lower one first."
                        return
                    }
                    modify {
                        $0.target = Target(low:l,high:u)
                        $0.draft.lower = EntryField()
                        $0.draft.upper = EntryField()
                    }
                    navigate("Log")
                }.buttonStyle(TabStyle(selected:true))
            }
        }.panel().frame(maxHeight:.infinity,alignment:.top)
    }
    var history: some View {
        VStack(alignment:.leading,spacing:8) {
            Text("All readings · \(book.readings.count)").font(.headline)
            if book.readings.isEmpty { firstRun }
            else {
                ScrollView {
                    LazyVStack(spacing:6) {
                        ForEach(book.readings.reversed().sorted { $0.time > $1.time }) { item in
                            HStack {
                                let band = book.target.band(item.ticks)
                                VStack(alignment:.leading,spacing:3) {
                                    Text("\(band.mark) \(unit.show(item.ticks)) \(unit.rawValue) · \(item.meal.rawValue)").foregroundStyle(band.dye).bold()
                                    Text(stamp(item.time,year:true)).foregroundStyle(Color.flax)
                                }
                                Spacer()
                                if deletion == item.id {
                                    Button("Keep") { deletion = nil }
                                    Button("Confirm delete") { modify { $0.remove(item.id) }; deletion = nil }
                                } else if replacing == item.id {
                                    Button("Keep") { replacing = nil }
                                    Button("Replace draft") { edit(item) }
                                } else {
                                    Button("Edit") {
                                        if !draft.field.text.isEmpty || draft.time != nil {
                                            replacing = item.id; deletion = nil
                                        } else { edit(item) }
                                    }
                                    Button("Delete") { deletion = item.id; replacing = nil }
                                }
                            }.padding(9).background(Color.black.opacity(0.18),in:RoundedRectangle(cornerRadius:9))
                        }
                    }
                }
            }
        }
    }
    func edit(_ item:Reading) {
        modify {
            $0.draft.editing = item.id
            $0.draft.field.display(item.ticks,unit)
            $0.draft.time = item.time
            $0.draft.meal = item.meal
        }
        navigate("Log")
    }
    var report: some View {
        VStack(spacing:10) {
            HStack {
                Text("Time of day · \(unit.rawValue)").font(.headline)
                Spacer()
                Text("\(stats.items.count) \(stats.items.count == 1 ? "reading" : "readings")").foregroundStyle(Color.flax)
            }
            Scatter(stats:stats)
            HStack(spacing:12) {
                Text("Tag averages").font(.headline)
                Rectangle().fill(Color.flax.opacity(0.35)).frame(height:1)
                Text(unit.rawValue).foregroundStyle(Color.flax)
            }
            HStack(spacing:0) {
                ForEach(Meal.allCases,id:\.self) { meal in
                    VStack(spacing:3) {
                        Text(meal.rawValue).foregroundStyle(Color.flax)
                        Text(stats.mean(meal)).font(.system(size:17,weight:.bold))
                    }.frame(maxWidth:.infinity)
                }
            }
        }.panel()
    }
    var firstRun: some View {
        VStack(spacing:12) {
            Text(book.readings.isEmpty ? "Start your ribbon" : "No readings in the last 14 days").font(.system(size:21,weight:.semibold,design:.serif))
            Text("Choose a tag, enter a meter reading and select Add reading. Each stitch marks one reading.").multilineTextAlignment(.center).foregroundStyle(Color.flax)
            Text("Your 24-hour scatter plot and tag averages will appear here.").foregroundStyle(Color.honey)
        }.padding().frame(maxWidth:.infinity,maxHeight:.infinity).panel()
    }
    var unavailable: some View {
        VStack(spacing:24) {
            Loom(stats:stats,event:nil).frame(height:118).padding(.horizontal,20)
            Text(model.phase == .loading ? "Opening your log" : "Your log could not be read").font(.system(size:22,weight:.semibold,design:.serif))
            if model.phase == .failed {
                Text("Saving is paused to protect your readings.")
                Button("Try again") { model.load() }.buttonStyle(TabStyle(selected:true))
            } else { Text("Reading the entries saved on this Mac.").foregroundStyle(Color.flax) }
        }.frame(maxHeight:.infinity).panel()
    }
}
