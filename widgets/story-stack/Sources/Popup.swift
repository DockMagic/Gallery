import SwiftUI
import DockMagicKit

struct StoryButton: ButtonStyle {
    var gold = false
    var danger = false
    func makeBody(configuration: Configuration) -> some View {
        let top = danger ? Color(ink:0xa33350) : gold ? Color(ink:0xffe0a0) : Color(ink:0x414364)
        let bottom = danger ? Color(ink:0x83203d) : gold ? Color(ink:0xf4a952) : Color(ink:0x2d2c4b)
        let shape = RoundedRectangle(cornerRadius:9,style:.continuous)
        configuration.label
            .font(.system(size:13,weight:.semibold,design:.rounded))
            .lineLimit(1)
            .foregroundStyle(gold ? Color.dusk : .cream)
            .padding(.horizontal,12).frame(minHeight:30)
            .background {
                shape.fill(LinearGradient(colors:[top,bottom],startPoint:.top,endPoint:.bottom))
                    .shadow(color:.black.opacity(0.35),radius:2,y:2)
                shape.strokeBorder(Color.cream.opacity(gold ? 0.6 : 0.2),lineWidth:0.8)
            }
            .brightness(configuration.isPressed ? -0.11 : 0)
            .contentShape(Rectangle())
    }
}

struct StoryPopup: View {
    let c: PopupContext
    @ObservedObject private var model = Library.shared
    @State private var history = false
    @State private var pickerMonth: Int?
    @State private var mistake: String?
    @State private var confirm = false
    @FocusState private var focused: Bool
    private var face: StoryFace {
        StoryFace(model,preview:c.isPreview,state:c.previewState,example:c.previewExample)
    }

    var body: some View {
        let f = face
        let draft = f.journal.draft
        let edit = draft.editID != nil
        VStack(spacing:0) {
            heading(f, editing:edit)
            if f.state != .ready {
                unavailable(f)
            } else {
                VStack(spacing:12) {
                    if let issue = f.issue {
                        HStack {
                            Text(issue).font(.system(size:12,weight:.medium)).foregroundStyle(Color.brass)
                            Spacer()
                            if issue.hasPrefix("Changes") { Button("Retry") { model.persist() } }
                        }
                    }
                    if let month = pickerMonth ?? (c.isPreview && c.previewExample == "Calendar" ? 20260101 : nil) {
                        calendarPage(month, today:f.today, selected:draft.day ?? f.today)
                    } else if draft.goal != nil {
                        goalPage(f)
                    } else {
                        if !edit { progress(f) }
                        if edit {
                            Text("Edit reading").font(.system(size:22,weight:.bold,design:.serif))
                                .frame(maxWidth:.infinity,alignment:.leading)
                        }
                        addRow(f, edit:edit)
                        if let mistake {
                            Text(mistake).font(.system(size:12,weight:.medium)).foregroundStyle(Color.brass)
                                .frame(maxWidth:.infinity,alignment:.leading)
                        }
                        if edit {
                            editOptions(f)
                        } else if f.journal.entries.isEmpty {
                            firstNight
                        } else {
                            let byMonth = history || (c.isPreview && c.previewExample == "History")
                            tabs(byMonth)
                            if byMonth { monthList(f) } else { favourites(f) }
                        }
                    }
                }.padding(.top,16).padding(.horizontal,20).padding(.bottom,12)
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
            }
        }
        .buttonStyle(StoryButton())
        .font(.system(size:14,design:.rounded))
        .foregroundStyle(Color.cream)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[Color(ink:0x292743),.dusk],startPoint:.top,endPoint:.bottom))
        .onAppear { model.updateDay() }
    }

    func heading(_ f: StoryFace, editing: Bool) -> some View {
        let j = f.journal
        let empty = j.entries.isEmpty
        return ZStack(alignment:.topLeading) {
            Bedroom(readings:j.entries,artWidth:empty ? 228 : 277,artHeight:220,pulse:model.drop,popup:true)
            VStack(alignment:.leading,spacing:6) {
                HStack(spacing:7) {
                    Image(systemName:"moon.stars.fill").foregroundStyle(Color.brass).font(.system(size:15))
                    Text("Story Stack").font(.system(size:21,weight:.semibold,design:.serif))
                }
                if f.state == .ready {
                    if empty {
                        Text("Our first night").font(.system(size:24,weight:.bold,design:.serif)).padding(.top,8)
                        Text("The lamp is on.").foregroundStyle(Color.brass)
                    } else {
                        Text(StoryRules.books(j.entries.count)).font(.system(size:34,weight:.bold,design:.serif))
                            .minimumScaleFactor(0.65).lineLimit(1)
                        Text(j.left > 0 ? StoryRules.number(j.left)+" to go" : "Goal reached!")
                            .font(.system(size:16,weight:.semibold,design:.rounded)).foregroundStyle(Color.brass)
                    }
                    if j.draft.goal == nil && !editing && pickerMonth == nil {
                        Button {
                            change { $0.goal = String(j.goal) }
                            mistake = nil
                        } label: {
                            HStack(spacing:6) {
                                Text("Goal  "+StoryRules.number(j.goal))
                                Image(systemName:"pencil")
                            }
                        }.padding(.top,5).accessibilityLabel("Change goal")
                    }
                } else {
                    Text(f.state == .failed ? "Shelf unavailable" : "Opening your shelf")
                        .font(.system(size:17,weight:.medium,design:.serif)).foregroundStyle(Color.brass).padding(.top,12)
                }
            }.frame(width:empty ? 235 : 183,alignment:.leading).padding(.leading,21).padding(.top,17)
        }.frame(height:220)
    }

    func unavailable(_ f: StoryFace) -> some View {
        VStack(spacing:14) {
            ornament
            Text(f.state == .failed ? "Your reading log couldn’t be opened." : "Looking for your reading log…")
                .font(.system(size:21,weight:.semibold,design:.serif))
            Text(f.state == .failed ? "Your saved copy is untouched. Try opening it again." : "Books and favourites are stored on this Mac.")
                .foregroundStyle(Color.lavender)
            if f.state == .failed {
                Button("Try again") { Task { await model.load() } }.buttonStyle(StoryButton(gold:true))
            }
            ornament
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    var ornament: some View {
        HStack(spacing:12) {
            Rectangle().frame(width:68,height:1)
            Image(systemName:"sparkles").font(.system(size:17))
            Rectangle().frame(width:68,height:1)
        }.foregroundStyle(Color.brass.opacity(0.78))
    }

    var firstNight: some View {
        VStack(spacing:13) {
            ornament
            Text("What did you read together?").font(.system(size:22,weight:.semibold,design:.serif))
            Text("Log a title above to start the pile.\nEvery re-read counts, even on the same night.")
                .multilineTextAlignment(.center).lineSpacing(4).foregroundStyle(Color.lavender)
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }

    func progress(_ f: StoryFace) -> some View {
        let s = f.stats
        return HStack(spacing:14) {
            metric("Nightly streak",StoryRules.nights(s.streak))
            seam
            metric(s.periodText, StoryRules.books(s.recent))
            seam
            metric(s.reached == nil ? "Estimated finish" : "Goal reached", s.finishText)
        }.frame(height:54)
    }

    var seam: some View {
        Rectangle().fill(Color.brass.opacity(0.24)).frame(width:1,height:32)
    }

    func metric(_ label:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.system(size:12,weight:.medium)).foregroundStyle(Color.lavender)
            Text(value).font(.system(size:17,weight:.bold,design:.serif)).lineLimit(1).minimumScaleFactor(0.73)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }

    func change(_ update:(inout StoryDraft)->Void) {
        var j = model.journal
        update(&j.draft)
        model.commit(j,recount:false)
    }

    func field(_ hint:String, text:Binding<String>) -> some View {
        TextField("",text:text,prompt:Text(hint).foregroundColor(.lavender))
            .textFieldStyle(.plain).focused($focused)
            .font(.system(size:15,weight:.medium,design:.serif))
            .padding(.horizontal,12).frame(height:39)
            .background(RoundedRectangle(cornerRadius:9).fill(Color(ink:0x121428)))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(Color.brass.opacity(focused ? 0.9 : 0.36)))
            .accessibilityLabel(hint)
    }

    func addRow(_ f:StoryFace, edit:Bool) -> some View {
        let d = f.journal.draft
        let day = d.day ?? f.today
        return HStack(spacing:8) {
            field("Book title",text:Binding(get:{ d.title },set:{ text in
                change { $0.title = String(decoding:text.utf8.prefix(4096),as:UTF8.self) }
            })).onSubmit { log() }
            Button {
                confirm = false
                pickerMonth = day/100*100+1
            } label: {
                HStack(spacing:5) {
                    Image(systemName:"calendar")
                    Text(StoryRules.relative(day,today:f.today))
                }.frame(height:39)
            }.fixedSize()
            Button { log() } label: {
                Text(edit ? "Save" : "Log book").frame(height:39)
            }.buttonStyle(StoryButton(gold:true)).fixedSize()
        }
    }

    func log(_ repeatBook: Reading? = nil) {
        model.updateDay()
        var j = model.journal
        let d = j.draft
        let day = repeatBook == nil ? d.day ?? model.today : model.today
        let error = j.record(repeatBook?.title ?? d.title,on:day,today:model.today,replacing:d.editID)
        mistake = error
        guard error == nil else { return }
        if repeatBook == nil { j.draft.finish() }
        confirm = false
        model.commit(j,falling:d.editID == nil)
    }

    func tabs(_ months:Bool) -> some View {
        HStack(spacing:20) {
            ForEach([false,true], id:\.self) { tab in
                Button {
                    history = tab
                    mistake = nil
                } label: {
                    VStack(spacing:7) {
                        Text(tab ? "By month" : "Read again").font(.system(size:16,weight:.bold,design:.serif))
                        Rectangle().frame(height:2).foregroundStyle(months == tab ? Color.brass : Color.clear)
                    }.foregroundStyle(months == tab ? Color.brass : .lavender).fixedSize(horizontal:true,vertical:false)
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
            }
            Spacer()
            Text(months ? "Tap a title to edit" : "Tap a spine to log today").font(.system(size:11)).foregroundStyle(Color.lavender)
        }.padding(.top,5)
    }

    func favourites(_ f:StoryFace) -> some View {
        let ranked = f.stats.ranked
        let pins = f.journal.pins
        let others = ranked.filter { !pins.contains($0.id) }
        return ScrollView {
            LazyVStack(alignment:.leading,spacing:8) {
                if !pins.isEmpty {
                    sectionTitle("Favourites")
                    VStack(spacing:8) {
                        ForEach(ranked.filter { pins.contains($0.id) }) { item in favouriteRow(item,pinned:true) }
                    }
                }
                if !others.isEmpty {
                    sectionTitle(pins.isEmpty ? "Most read" : "Other books · most read first")
                    ForEach(others) { item in favouriteRow(item,pinned:false) }
                }
            }.padding(.trailing,5)
        }
    }

    func sectionTitle(_ title:String) -> some View {
        Text(title).font(.system(size:12,weight:.semibold)).foregroundStyle(Color.lavender)
    }

    func favouriteRow(_ item:Favourite,pinned:Bool) -> some View {
        let book = ClothBook(title:item.reading.title)
        return HStack(spacing:9) {
            Button { log(item.reading) } label: {
                Canvas { g,s in
                    g.translateBy(x:s.width/2,y:s.height/2)
                    book.draw(g,width:s.width,height:s.height)
                }.frame(height:34).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityLabel("Read "+book.title+" again").help(book.title)
            Text(StoryRules.number(item.count)+(item.count == 1 ? " read" : " reads"))
                .font(.system(size:13,weight:.medium)).frame(minWidth:62,alignment:.trailing)
            Button {
                var j = model.journal
                if pinned { j.pins.remove(item.id) } else { j.pins.insert(item.id) }
                model.commit(j,recount:false)
            } label: {
                Image(systemName:pinned ? "heart.fill" : "heart").font(.system(size:17))
                    .foregroundStyle(pinned ? Color(ink:0xff9799) : .lavender).frame(width:30,height:30)
            }.buttonStyle(.plain).accessibilityLabel(pinned ? "Remove from favourites" : "Add to favourites")
        }
    }

    func monthList(_ f:StoryFace) -> some View {
        ScrollView {
            LazyVStack(alignment:.leading,spacing:7) {
                ForEach(f.stats.months,id:\.self) { month in
                    let list = f.stats.piles[month] ?? []
                    HStack {
                        Canvas { g,s in
                            for (i,item) in list.prefix(4).enumerated() {
                                var layer = g
                                layer.translateBy(x:s.width/2,y:s.height-3-CGFloat(i)*6)
                                ClothBook(title:item.title).draw(layer,width:s.width-2-CGFloat(i%2)*5,height:6)
                            }
                        }.frame(width:43,height:26)
                        if list.count > 4 { Text("+"+StoryRules.number(list.count-4)).font(.system(size:11)) }
                        Text(StoryRules.stamp(month,"MMMM yyyy")).font(.system(size:16,weight:.bold,design:.serif))
                        Spacer()
                        Text(StoryRules.books(list.count)).font(.system(size:13,weight:.semibold))
                    }.foregroundStyle(Color.brass).padding(.top,3)
                    ForEach(list) { item in
                        Button {
                            change { $0.begin(item) }
                            mistake = nil
                            confirm = false
                        } label: {
                            HStack(spacing:12) {
                                Text(StoryRules.stamp(item.day,"MMM d")).foregroundStyle(Color.lavender)
                                    .frame(width:56,alignment:.leading)
                                Text(item.title).multilineTextAlignment(.leading).fixedSize(horizontal:false,vertical:true)
                                Spacer()
                                Image(systemName:"pencil").foregroundStyle(Color.brass)
                            }.padding(.horizontal,10).padding(.vertical,7)
                                .background(RoundedRectangle(cornerRadius:7).fill(ClothBook(title:item.title).color.opacity(0.36)))
                        }.buttonStyle(.plain)
                    }
                }
            }.padding(.trailing,7)
        }
    }


    func editOptions(_ f:StoryFace) -> some View {
        VStack(alignment:.leading,spacing:18) {
            if confirm {
                Text("Delete this reading? The book count will drop by one.")
                HStack {
                    Button("Keep entry") { confirm = false }
                    Button("Delete reading") {
                        var j = model.journal
                        if let id = j.draft.editID { j.remove(id) }
                        model.commit(j)
                        mistake = nil
                        confirm = false
                    }.buttonStyle(StoryButton(danger:true))
                }
            } else {
                Text("Only this reading will change.").foregroundStyle(Color.lavender)
                HStack {
                    Button("Cancel") {
                        change { $0.finish() }
                        mistake = nil
                    }
                    Spacer()
                    Button("Delete…") { confirm = true }.buttonStyle(StoryButton(danger:true))
                }
            }
        }.padding(.top,10)
    }

    func goalPage(_ f:StoryFace) -> some View {
        VStack(alignment:.leading,spacing:14) {
            Text("Reading goal").font(.system(size:23,weight:.bold,design:.serif))
            Text("Choose between 1 and 9,999 books. Every reading counts.").foregroundStyle(Color.lavender)
            field("Number of books",text:Binding(get:{ f.journal.draft.goal ?? "" },set:{ s in
                change { $0.goal = String(decoding:s.utf8.prefix(128),as:UTF8.self) }
            })).onSubmit { saveGoal() }
            if let mistake { Text(mistake).foregroundStyle(Color.brass) }
            HStack {
                Button("Cancel") { change { $0.goal = nil }; mistake = nil }
                Button("Set goal") { saveGoal() }.buttonStyle(StoryButton(gold:true))
            }
            ornament.frame(maxWidth:.infinity).padding(.top,25)
            Text("Your estimate appears on the seventh night. It counts every night from your first reading through today, including quiet nights, up to the last 28 nights. We round up to a whole day.")
                .foregroundStyle(Color.lavender).multilineTextAlignment(.center).lineSpacing(3)
        }
    }

    func saveGoal() {
        var j = model.journal
        guard let n = StoryRules.goal(j.draft.goal ?? "") else {
            mistake = "Enter a whole number from 1 to 9,999."
            return
        }
        j.goal = n
        j.draft.goal = nil
        model.commit(j)
        mistake = nil
    }

    func calendarPage(_ month:Int,today:Int,selected:Int) -> some View {
        let date = StoryRules.date(month) ?? Date()
        let offset = StoryRules.calendar.component(.weekday,from:date)-1
        let length = StoryRules.calendar.range(of:.day,in:.month,for:date)?.count ?? 0
        return VStack(spacing:10) {
            HStack {
                Button("Previous") { pickerMonth = StoryRules.shift(month,months:-1) }
                    .disabled(month <= 19000101).opacity(month <= 19000101 ? 0.4 : 1)
                Spacer()
                Text(StoryRules.stamp(month,"MMMM yyyy")).font(.system(size:20,weight:.bold,design:.serif))
                Spacer()
                Button("Next") { pickerMonth = StoryRules.shift(month,months:1) }
                    .disabled(month/100 >= today/100).opacity(month/100 >= today/100 ? 0.4 : 1)
            }
            LazyVGrid(columns:Array(repeating:GridItem(.flexible()),count:7),spacing:5) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { label in
                    Text(label).font(.system(size:12,weight:.medium)).foregroundStyle(Color.lavender)
                }
                ForEach(0..<(offset+length),id:\.self) { index in
                    if index < offset { Color.clear.frame(height:34) }
                    else {
                        let day = month+index-offset
                        Button {
                            change { $0.day = day == today && $0.editID == nil ? nil : day }
                            mistake = nil
                            pickerMonth = nil
                        } label: {
                            Text(String(day%100)).frame(width:43,height:34)
                                .foregroundStyle(day == selected ? Color.dusk : .cream)
                                .background(RoundedRectangle(cornerRadius:8).fill(day == selected ? Color.brass : Color.white.opacity(0.065)))
                        }.buttonStyle(.plain).disabled(day > today).opacity(day > today ? 0.28 : 1)
                    }
                }
            }
            HStack {
                Button("Cancel") { pickerMonth = nil }
                Spacer()
                Button("Today") {
                    change { $0.day = $0.editID == nil ? nil : today }
                    pickerMonth = nil
                    mistake = nil
                }.buttonStyle(StoryButton(gold:true))
            }
        }
    }
}
