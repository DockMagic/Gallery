import SwiftUI

struct EntryEditor: View {
    @ObservedObject var file: CaseFile
    let draft: Draft
    @State private var warning: String?
    @State var page = 0
    @State private var month: Date?
    @FocusState private var typing: Bool
    var meal: Bool { draft.kind == .meal }
    var calendar: Calendar { Clock.calendar }
    var shown: Date { month ?? draft.time }
    var first: Date { calendar.dateInterval(of:.month,for:shown)?.start ?? shown }
    var title: String {
        (draft.original == nil ? "New " : "Edit ") + (meal ? "meal":"symptom")
    }
    func edit(_ change: (inout Draft) -> Void) {
        warning = nil
        file.update(recount:false) { book in
            if var d = book.draft { change(&d); book.draft = d }
        }
    }

    var body: some View {
        VStack(spacing:9) {
            HStack {
                Text(title).font(.system(size:21,weight:.heavy,design:.serif))
                Spacer()
                Text(meal ? "Separate foods with commas" : "How strong did it feel?")
                    .font(.system(size:13,weight:.medium)).foregroundStyle(Color.faded)
                Tack().frame(width:12,height:12)
            }
            if meal {
                TextField("Food tags",text:Binding(get:{ file.book.draft?.text ?? "" },set:{ value in
                    guard value.utf8.count <= 32768 else {
                        warning = "That text exceeds 32 KB. Try a shorter list."
                        return
                    }
                    edit { $0.text = value }
                }),
                          prompt:Text("Enter foods here").foregroundColor(.faded))
                    .focused($typing).textFieldStyle(.plain).foregroundStyle(Color.ink).tint(.sea)
                    .font(.system(size:16,weight:.medium)).padding(.horizontal,10)
                    .frame(height:35).background(Color.white.opacity(0.55))
                    .overlay(RoundedRectangle(cornerRadius:3).stroke(typing ? Color.sea:Color.faded.opacity(0.5),lineWidth:1.4))
                ScrollView(.horizontal,showsIndicators:false) {
                    LazyHStack(spacing:5) {
                        if draft.tags.isEmpty {
                            Text("Each food becomes a tag.").foregroundStyle(Color.faded)
                        }
                        ForEach(draft.tags,id:\.self) { tag in
                            Text(tag).lineLimit(1).foregroundStyle(Color.ivory).padding(.horizontal,9).padding(.vertical,4)
                                .background(Color.sea,in:RoundedRectangle(cornerRadius:4))
                        }
                    }.font(.system(size:13,weight:.semibold))
                }.frame(height:27)
            } else {
                HStack {
                    ForEach(1...5,id:\.self) { value in
                        Button("\(value)") { edit { $0.strength = value } }
                            .buttonStyle(Press(color:draft.strength == value ? .rust:Color(0xf4ce98),
                                               ink:draft.strength == value ? .white:.ink,height:34,expand:true))
                    }
                }
                HStack {
                    Text("Mild")
                    Spacer()
                    Text("Strength \(draft.strength) of 5").bold()
                    Spacer()
                    Text("Severe")
                }.font(.system(size:13)).frame(height:27)
            }
            HStack(spacing:7) {
                Text(meal ? "Ate at" : "Started").fontWeight(.semibold)
                Button(Clock.label(draft.time,"MMM d, yyyy")) { page = 0; month = nil }
                    .buttonStyle(choice(0))
                Spacer()
                Button(Clock.label(draft.time,"HH")) { page = 1 }.buttonStyle(choice(1)).accessibilityLabel("Choose hour")
                Text(":").bold()
                Button(Clock.label(draft.time,"mm")) { page = 2 }.buttonStyle(choice(2)).accessibilityLabel("Choose minute")
                Button("Now") {
                    edit { $0.time = Clock.minute(Date()) }
                    month = nil
                    page = 0
                }.buttonStyle(Press(color:.gold,height:29))
            }.font(.system(size:14)).padding(.top,3)
            VStack(spacing:4) {
                if page == 0 { dateGrid } else { timeGrid }
            }.padding(8).frame(maxWidth:.infinity,maxHeight:.infinity)
                .background(RoundedRectangle(cornerRadius:5).fill(Color(0xe5c798).opacity(0.52)))
            Text(warning ?? "Draft saved as you go. Cancel discards it.")
                .font(.system(size:12,weight:.medium)).foregroundStyle(warning == nil ? Color.faded:Color.rust)
            HStack(spacing:12) {
                Button("Cancel") { file.update(recount:false) { $0.draft = nil } }
                    .buttonStyle(Press(color:Color(0xeed7aa),height:35))
                Button(draft.original == nil ? (meal ? "Save meal":"Save symptom") : "Save changes") {
                    if let issue = draft.problem(now:Date()) { warning = issue }
                    else { file.update { _ = $0.commit() } }
                }.buttonStyle(Press(color:.sea,ink:.white,height:35,expand:true))
            }
        }.padding(16).frame(maxHeight:.infinity).background(Paper())
    }
    func choice(_ index:Int) -> Press {
        Press(color:page == index ? .sea:Color(0xeed7aa),ink:page == index ? .white:.ink,height:29)
    }

    var dateGrid: some View {
        let offset = calendar.component(.weekday,from:first)-1
        let count = calendar.range(of:.day,in:.month,for:first)?.count ?? 0
        return VStack(spacing:3) {
            HStack {
                Button { month = calendar.date(byAdding:.month,value:-1,to:first) } label: { Image(systemName:"chevron.left") }
                    .accessibilityLabel("Previous month")
                Spacer()
                Text(Clock.label(first,"MMMM yyyy")).font(.system(size:16,weight:.bold,design:.serif))
                Spacer()
                Button { month = calendar.date(byAdding:.month,value:1,to:first) } label: { Image(systemName:"chevron.right") }
                    .disabled(calendar.isDate(first,equalTo:Date(),toGranularity:.month))
                    .accessibilityLabel("Next month")
            }.buttonStyle(Press(height:24))
            HStack(spacing:3) {
                ForEach(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"],id:\.self) { name in
                    Text(name).frame(maxWidth:.infinity)
                }
            }.font(.system(size:12,weight:.bold,design:.monospaced)).foregroundStyle(Color.faded)
            ForEach(0..<6,id:\.self) { row in
                HStack(spacing:3) {
                    ForEach(0..<7,id:\.self) { column in
                        let day = row*7+column-offset
                        if day >= 0 && day < count, let date = calendar.date(byAdding:.day,value:day,to:first) {
                            let future = calendar.startOfDay(for:date) > calendar.startOfDay(for:Date())
                            Button("\(day+1)") {
                                edit { $0.time = Clock.changingDay($0.time,to:date) }
                            }.buttonStyle(DayStyle(active:calendar.isDate(date,inSameDayAs:draft.time)))
                                .disabled(future).opacity(future ? 0.38:1)
                        } else {
                            Color.clear.frame(maxWidth:.infinity,maxHeight:.infinity)
                        }
                    }
                }.frame(maxHeight:.infinity)
            }
        }
    }
    private func chooseTime(_ value: Int, hour: Bool) {
        guard let time = Clock.setting(hour ? .hour:.minute, to:value, on:draft.time) else {
            warning = "That local time doesn’t exist. Choose another."
            return
        }
        edit { $0.time = time }
        month = nil
        // Stay on minutes so the stepper can fine-tune the chosen chip.
        if hour { page = 2 }
    }
    private func step(_ delta: Int) {
        edit { value in
            if let time = Clock.stepMinute(value.time, by:delta) { value.time = time }
        }
        month = nil
    }

    var timeGrid: some View {
        let hour = page == 1
        let selected = calendar.component(hour ? .hour:.minute,from:draft.time)
        return VStack(spacing:14) {
            Text(hour ? "Choose hour · 24-hour clock":"Choose minute")
                .font(.system(size:17,weight:.bold,design:.serif))
            VStack(spacing:14) {
                ForEach(0..<(hour ? 4:2),id:\.self) { row in
                    HStack(spacing:12) {
                        ForEach(0..<6,id:\.self) { col in
                            let value = (row * 6 + col) * (hour ? 1:5)
                            Button(String(format:"%02d",value)) {
                                chooseTime(value,hour:hour)
                            }.buttonStyle(TimeChip(active:value == selected))
                        }
                    }
                }
            }
            if !hour {
                HStack(spacing:16) {
                    Button("−1") { step(-1) }.accessibilityLabel("One minute earlier")
                    Text(Clock.label(draft.time,"HH:mm"))
                        .font(.system(size:21,weight:.bold,design:.monospaced))
                        .foregroundStyle(Color.sea)
                    Button("+1") { step(1) }.accessibilityLabel("One minute later")
                }.buttonStyle(Press(color:.gold,height:27)).padding(.top,4)
                Text("Adjust by one minute").font(.system(size:12,weight:.medium)).foregroundStyle(Color.faded)
            }
        }.padding(.horizontal,12)
    }
}

struct TimeChip: ButtonStyle {
    let active: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:16,weight:.bold,design:.rounded)).monospacedDigit()
            .foregroundStyle(active ? Color.white:Color.ink)
            .padding(.top,4).frame(maxWidth:.infinity,minHeight:34)
            .background(Paper(color:active ? .sea:.ivory,radius:5,depth:configuration.isPressed ? 0.35:1.3))
            .overlay(alignment:.top) {
                Tack(red:active).frame(width:8,height:8).offset(y:-3)
            }
            .offset(y:configuration.isPressed ? 1:0)
            .contentShape(Rectangle())
            .accessibilityAddTraits(active ? .isSelected:[])
    }
}

struct DayStyle: ButtonStyle {
    let active: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size:14,weight:.semibold,design:.rounded)).monospacedDigit()
            .foregroundStyle(active ? Color.white : Color.ink)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .background(active ? Color.sea:configuration.isPressed ? Color.gold:Color.ivory.opacity(0.64),in:RoundedRectangle(cornerRadius:4))
            .contentShape(Rectangle())
    }
}
