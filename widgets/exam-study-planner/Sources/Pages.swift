import SwiftUI
import DockMagicKit

struct InkButton: ButtonStyle {
    var primary = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(type(13,.bold)).padding(.horizontal,12).frame(height:32)
            .foregroundStyle(primary ? Color.white : pen)
            .background(primary ? pen : pen.opacity(0.09),in:RoundedRectangle(cornerRadius:9))
            .opacity(configuration.isPressed ? 0.62 : 1)
    }
}

struct MonthGrid: View {
    let book: Notebook
    @Binding var date: Day
    var editing = false
    var start: Day { date.gridStart }

    var body: some View {
        HStack(spacing:3) {
            Text(date.heading).font(handwriting(18)).cleanPaper()
            Spacer(minLength:1)
            ForEach([-1,1],id:\.self) { delta in
                Button { date = date.shift(delta) } label: {
                    Image(systemName:delta < 0 ? "chevron.left" : "chevron.right")
                        .frame(width:24,height:26).contentShape(Rectangle())
                }.foregroundStyle(pen).accessibilityLabel(delta < 0 ? "Previous month" : "Next month")
            }
        }.frame(height:28).cleanPaper()
        VStack(spacing:0) {
            HStack(spacing:0) {
                ForEach(["Mo","Tu","We","Th","Fr","Sa","Su"],id:\.self) { name in
                    Text(name).font(type(11)).foregroundStyle(muted).frame(maxWidth:.infinity)
                }
            }.frame(height:21)
            ForEach(0..<6,id:\.self) { row in
                HStack(spacing:0) {
                    ForEach(0..<7,id:\.self) { col in
                        cell(start.plus(row*7+col))
                    }
                }
            }
        }.padding(3).background(paper,in:RoundedRectangle(cornerRadius:10))
            .overlay(RoundedRectangle(cornerRadius:10).strokeBorder(pen.opacity(0.23)))
    }

    func cell(_ d: Day) -> some View {
        let chosen = date == d
        let exams = book.plan.exams.filter { $0.includes(d) }
        let isExam = exams.contains { $0.day == d }
        let disabled = editing && d < book.today
        return Button { date = d } label: {
            VStack(spacing:1) {
                Text(String(d.number)).font(type(13,chosen || d == book.today ? .bold : .medium))
                    .foregroundStyle(chosen ? .white : (isExam ? coral : ink))
                HStack(spacing:1) {
                    if isExam {
                        Capsule().fill(chosen ? Color.white : coral).frame(width:12,height:3)
                    } else {
                        ForEach(exams.prefix(3)) { e in
                            Circle().fill(chosen ? Color.white : e.tint).frame(width:4,height:4)
                        }
                    }
                }.frame(height:4)
            }.frame(maxWidth:.infinity).frame(height:28)
                .background(chosen ? pen : Color.clear,in:RoundedRectangle(cornerRadius:8))
                .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(d == book.today && !chosen ? pen : .clear,lineWidth:1.4))
                .opacity(disabled ? 0.29 : (d.first == date.first ? 1 : 0.52)).contentShape(Rectangle())
        }.disabled(disabled).accessibilityLabel("\(d.short) \(d.parts.year!)\(isExam ? ", exam" : "")")
    }
}

struct Pages: View {
    @ObservedObject var book: Notebook
    @State private var selection: Day?
    @State private var all = false
    @State private var confirming = false
    var today: Day { book.today }
    var date: Day { selection ?? today }
    var plan: Plan { book.plan }
    var draft: Exam? { plan.draft }
    var editing: Bool { draft != nil || plan.exams.isEmpty }
    var body: some View {
        VStack(spacing:12) {
            HStack(spacing:10) {
                BookSketch().frame(width:45,height:40).cleanPaper(1)
                Text("Exam Countdown").font(handwriting(27)).foregroundStyle(pen).cleanPaper()
                Spacer()
                if book.phase == .ready {
                    if !editing {
                        Button { edit(Exam(day: today.plus(14),color:plan.exams.count % colors.count)) } label: {
                            Label("Add exam",systemImage:"plus")
                        }.buttonStyle(InkButton(primary:true)).keyboardShortcut("n")
                    } else {
                        Text(plan.exams.isEmpty ? "Your first exam" : existing ? "Edit exam" : "New exam")
                            .font(handwriting(17)).foregroundStyle(muted).cleanPaper()
                    }
                }
            }.frame(height:42)
            Rectangle().fill(pen.opacity(0.45)).frame(height:1)
            switch book.phase {
            case .ready:
                if editing { editor }
                else { dashboard }
            case .failed, .loading:
                Spacer()
                VStack(spacing:14) {
                    BookSketch().frame(width:88)
                    Text(book.phase == .loading ? "Opening your notebook" : "Couldn’t open your notebook")
                        .font(handwriting(23))
                    if book.phase == .failed {
                        Text("Your saved plan hasn’t been changed.")
                        Button("Try again") { Task { await book.load() } }.buttonStyle(InkButton(primary:true))
                    }
                }.padding().cleanPaper()
                Spacer()
            }
            if book.writeFailed {
                Button("Changes haven’t been saved. Click to retry.") { book.save() }
                    .foregroundStyle(coral).cleanPaper()
            }
        }
        .padding(.leading,34).padding(.trailing,20).padding(.vertical,17)
        .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        .background {
            ZStack(alignment:.leading) {
                Squares()
                Rectangle().fill(coral.opacity(0.48)).frame(width:1).padding(.leading,23)
                VStack(spacing:0) {
                    ForEach(0..<8,id:\.self) { _ in
                        Circle().fill(ink.opacity(0.21)).frame(width:8,height:8)
                            .overlay(Circle().strokeBorder(ink.opacity(0.23),lineWidth:1))
                            .frame(maxHeight:.infinity)
                    }
                }.padding(.leading,8)
            }
        }
        .buttonStyle(.plain).foregroundStyle(ink).font(type(13))
        .environment(\.locale,Locale(identifier:"en_US")).environment(\.colorScheme,.light)
        .onAppear { book.pulse(.now) }
        .onDisappear { if plan.running != nil { book.change { _ in } } }
    }
    var dashboard: some View {
        HStack(alignment:.top,spacing:13) {
            VStack(alignment:.leading,spacing:6) {
                MonthGrid(book:book,date:Binding(get:{date},set:{ selection = $0; all = false }))
                HStack(spacing:5) {
                    Capsule().fill(coral).frame(width:11,height:3)
                    Text("Exam")
                    Circle().fill(pen).frame(width:5,height:5).padding(.leading,6)
                    Text("Study or review")
                    Spacer()
                    Button("Today") { selection = nil; all = false }.foregroundStyle(pen).frame(height:22)
                }.font(type(11)).foregroundStyle(muted).cleanPaper()
                HStack {
                    Text("Progress").font(handwriting(19)).cleanPaper()
                    Spacer()
                    Text("Select to edit").font(type(11)).foregroundStyle(muted).cleanPaper()
                }.frame(height:27)
                ScrollView {
                    VStack(spacing:6) {
                        ForEach(plan.exams) { exam in
                            Button { edit(exam) } label: {
                                VStack(spacing:4) {
                                    HStack(spacing:5) {
                                        Circle().fill(exam.tint).frame(width:8,height:8)
                                        Text(exam.subject).lineLimit(1).font(type(13,.bold)).minimumScaleFactor(0.8)
                                        Spacer(minLength:1)
                                        Text("\(exam.count)/\(exam.topics.count)").font(type(12)).foregroundStyle(muted)
                                        Image(systemName:"pencil").font(type(12)).foregroundStyle(pen)
                                    }
                                    GeometryReader { geo in
                                        Capsule().fill(exam.tint.opacity(0.15))
                                        Marker(color:exam.tint).frame(width:geo.size.width * exam.progress)
                                    }.frame(height:5)
                                }.padding(.horizontal,4).frame(height:36).background(paper).contentShape(Rectangle())
                            }.help("\(exam.subject) • \(exam.day.short) • \(exam.countdown(today))")
                        }
                    }.padding(.vertical,1).padding(.trailing,4)
                }
            }.frame(width:220)
            Rectangle().fill(pen.opacity(0.23)).frame(width:1)
            VStack(alignment:.leading,spacing:10) {
                HStack {
                    Text(all ? "All topics" : date == today ? "Today" : date.short)
                        .font(handwriting(22)).foregroundStyle(pen).cleanPaper()
                    if !all && date == today { Text(date.short).foregroundStyle(muted).cleanPaper() }
                    Spacer()
                    Button(all ? "Day plan" : "All topics") { all.toggle() }
                        .font(type(12,.bold)).foregroundStyle(pen).frame(height:26).cleanPaper()
                }.frame(height:31)
                let visible = plan.exams.filter { all || $0.includes(date) }
                if visible.isEmpty {
                    Spacer()
                    VStack(spacing:9) {
                        BookSketch().frame(width:56)
                        Text("A free day").font(handwriting(20))
                        Text("Choose a marked day or open all topics to study ahead.").foregroundStyle(muted)
                            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
                    }.padding(12).cleanPaper()
                    Spacer()
                } else {
                    ScrollView {
                        VStack(alignment:.leading,spacing:15) {
                            ForEach(visible) { exam in group(exam) }
                        }.padding(.vertical,4).padding(.trailing,6)
                    }.id(all ? "all" : String(date.value))
                }
                if let id = plan.running, let t = plan.topic(id) {
                    HStack {
                        VStack(alignment:.leading,spacing:0) {
                            Text("Studying").font(type(11)).foregroundStyle(muted)
                            Text(t.title).lineLimit(1).minimumScaleFactor(0.8)
                        }
                        Spacer(minLength:2)
                        clock(t)
                    }.padding(.horizontal,7).frame(height:38).background(paper)
                        .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(pen))
                } else if let next = plan.next(today), !all, date != next.review, date != next.day {
                    Button {
                        selection = next.day
                        all = false
                    } label: {
                        HStack(spacing:10) {
                            VStack(spacing:0) {
                                Text(String(next.day.month.prefix(3)).uppercased())
                                    .font(type(10,.bold)).foregroundStyle(.white)
                                    .frame(width:39,height:15).background(coral)
                                Text(String(next.day.number)).font(type(18,.bold)).frame(height:24)
                            }.clipShape(RoundedRectangle(cornerRadius:6))
                                .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(coral))
                            VStack(alignment:.leading,spacing:2) {
                                Text(next.day == today ? "Exam today" : "Next exam · " + next.countdown(today))
                                    .font(type(12)).foregroundStyle(muted)
                                Text(next.subject).font(type(14,.bold)).lineLimit(1).minimumScaleFactor(0.8)
                            }
                            Spacer(minLength:1)
                            Image(systemName:"arrow.up.right").foregroundStyle(pen)
                        }.padding(.horizontal,8).frame(height:55).background(paper)
                            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(pen.opacity(0.33)))
                    }.help("Show exam day")
                }
            }.frame(maxWidth:.infinity)
        }
    }
    func group(_ exam: Exam) -> some View {
        let review = !all && exam.review == date
        let test = !all && exam.day == date
        let items = all || review ? exam.topics : exam.due(date)
        return VStack(alignment:.leading,spacing:7) {
            HStack(spacing:6) {
                RoundedRectangle(cornerRadius:3).fill(exam.tint).frame(width:6,height:18)
                Text(exam.subject).font(type(15,.bold)).fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:1)
                Text(all ? exam.day.short : test ? "Exam" : review ? "Review" : exam.countdown(today))
                    .font(type(12,.bold)).foregroundStyle(test ? coral : muted)
            }.frame(minHeight:22).cleanPaper(1)
            if test || review {
                Text(test ? "Exam day • Good luck!" : "Review all topics. Catch up on any still unchecked.")
                    .font(handwriting(15)).foregroundStyle(pen).fixedSize(horizontal:false,vertical:true).cleanPaper()
            }
            ForEach(items) { t in
                HStack(alignment:.center,spacing:5) {
                    Button { book.change { $0.toggle(t.id,today:today) } } label: {
                        Image(systemName:t.done ? "checkmark.square.fill" : "square")
                            .font(.system(size:18,weight:.medium)).foregroundStyle(t.done ? exam.tint : pen)
                            .frame(width:22,height:29).contentShape(Rectangle())
                    }.accessibilityLabel(t.done ? "Reopen \(t.title)" : "Finish \(t.title)")
                    VStack(alignment:.leading,spacing:1) {
                        Text(t.title).font(handwriting(17)).fixedSize(horizontal:false,vertical:true)
                            .padding(.bottom,6)
                            .overlay(alignment:.bottom) { Marker(visible:t.done).frame(height:6) }
                        let note = t.done ? "Done" : all ? t.scheduled?.short : nil
                        Text(t.level.label + (note.map { " · " + $0 } ?? ""))
                            .font(type(11)).foregroundStyle(muted)
                    }
                    Spacer(minLength:0)
                    clock(t).fixedSize()
                }.padding(.horizontal,3).padding(.vertical,3).background(paper)
            }
        }
    }
    func clock(_ t: Topic) -> some View {
        let playing = plan.running == t.id
        return Button { book.change { $0.play(t.id,now:.now) } } label: {
            HStack(spacing:5) {
                if playing && !book.preview {
                    TimelineView(.periodic(from:.now,by:1)) { tick in
                        Text(Topic.duration(t.seconds + plan.elapsed(tick.date)))
                            .onChange(of:tick.date) { _,now in book.pulse(now) }
                    }
                } else { Text(Topic.duration(t.seconds)) }
                Image(systemName:playing ? "pause.circle.fill" : "play.circle").font(.system(size:20))
            }.font(type(12)).monospacedDigit().foregroundStyle(playing ? coral : pen)
                .frame(height:28).contentShape(Rectangle())
        }.help(playing ? "Pause timer" : "Study \(t.title)")
    }
}

extension Pages {
    var existing: Bool { plan.exams.contains { $0.id == draft?.id } }
    func edit(_ exam: Exam?) {
        confirming = false
        book.change { $0.draft = exam }
    }
    func field<T>(_ path: WritableKeyPath<Exam,T>, _ fallback: T) -> Binding<T> {
        Binding(get:{ book.plan.draft?[keyPath:path] ?? fallback },set:{ new in
            book.change { $0.draft?[keyPath:path] = new }
        })
    }
    func topicField<T>(_ id: UUID, _ path: WritableKeyPath<Topic,T>, _ fallback: T) -> Binding<T> {
        Binding(get:{ book.plan.draft?.topics.first { $0.id == id }?[keyPath:path] ?? fallback },set:{ new in
            book.change { p in
                if let i = p.draft?.topics.firstIndex(where: { $0.id == id }) {
                    p.draft?.topics[i][keyPath:path] = new
                }
            }
        })
    }
    @ViewBuilder var editor: some View {
        if let exam = draft {
            let allowed = exam.valid && (exam.day >= today || plan.exams.contains { $0.id == exam.id && $0.day == exam.day })
            HStack(alignment:.top,spacing:13) {
                VStack(alignment:.leading,spacing:8) {
                    Text("Exam date").font(handwriting(19)).cleanPaper()
                    MonthGrid(book:book,date:field(\.day,today),editing:true)
                    VStack(alignment:.leading,spacing:5) {
                        Text("\(exam.day.short)  ·  \(exam.countdown(today))").font(type(15,.bold)).foregroundStyle(pen)
                        if exam.day > today {
                            Text("Review on \(exam.review.short)").font(type(13))
                        } else if exam.day == today {
                            Text("Only exam day remains.")
                        } else { Text("Select a new date to reschedule.") }
                    }.padding(8).cleanPaper()
                    Spacer(minLength:2)
                    Text("Harder topics come first. Missed work moves to the days left before review.")
                        .font(handwriting(15)).foregroundStyle(pen).fixedSize(horizontal:false,vertical:true).cleanPaper()
                }.frame(width:220)
                Rectangle().fill(pen.opacity(0.23)).frame(width:1)
                VStack(alignment:.leading,spacing:8) {
                    Text("Subject").font(handwriting(19)).cleanPaper()
                    TextField("Subject name",text:field(\.subject,"")).inputPaper()
                    HStack {
                        Text("Topics").font(handwriting(19))
                        Spacer()
                        Text("Difficulty").foregroundStyle(muted).font(type(12)).padding(.trailing,30)
                    }.cleanPaper()
                    ScrollViewReader { proxy in
                        ScrollView {
                            VStack(spacing:7) {
                                ForEach(exam.topics) { t in
                                    HStack(spacing:4) {
                                        TextField("Topic name",text:topicField(t.id,\.title,"")).inputPaper()
                                        Menu {
                                            ForEach(Level.allCases,id:\.rawValue) { level in
                                                Button(level.label) { topicField(t.id,\.level,.medium).wrappedValue = level }
                                            }
                                        } label: {
                                            HStack(spacing:3) {
                                                Text(t.level.label)
                                                Image(systemName:"chevron.down").font(type(10))
                                            }.frame(width:73,height:30).foregroundStyle(pen)
                                        }.menuStyle(.borderlessButton).menuIndicator(.hidden).fixedSize()
                                        Button { book.change { $0.draft?.topics.removeAll { $0.id == t.id } } } label: {
                                            Image(systemName:"minus.circle").frame(width:21,height:28)
                                        }.disabled(exam.topics.count == 1).opacity(exam.topics.count == 1 ? 0.3 : 1).accessibilityLabel("Remove topic")
                                    }.padding(.trailing,3).background(paper).id(t.id)
                                }
                                Button { book.change { $0.draft?.topics.append(Topic()) } } label: {
                                    Label("Add topic",systemImage:"plus.circle").foregroundStyle(pen).frame(height:28)
                                }.frame(maxWidth:.infinity,alignment:.leading).cleanPaper(0).id("add")
                            }
                        }.onChange(of:exam.topics.count) { a,b in if b > a { proxy.scrollTo("add",anchor:.bottom) } }
                    }
                    if confirming {
                        Text("Delete this exam, topics and study times?").foregroundStyle(coral).cleanPaper()
                        HStack {
                            Button("Keep") { confirming = false }.buttonStyle(InkButton())
                            Spacer()
                            Button("Delete exam") {
                                book.change { p in
                                    p.exams.removeAll { $0.id == exam.id }
                                    if let id = p.running, p.topic(id) == nil { p.stop() }
                                    p.draft = p.exams.isEmpty ? Exam(day:today.plus(14)) : nil
                                    p.schedule(from:today,force:true)
                                }
                                confirming = false
                            }.buttonStyle(InkButton(primary:true))
                        }
                    } else {
                        if !allowed {
                            Text(exam.valid ? "Select today or a future date." : "Enter a subject and name each topic.")
                                .font(type(12)).foregroundStyle(muted).fixedSize(horizontal:false,vertical:true).cleanPaper()
                        }
                        HStack(spacing:7) {
                            if existing {
                                Button { confirming = true } label: {
                                    Image(systemName:"trash").foregroundStyle(coral).frame(width:24,height:30)
                                }.accessibilityLabel("Delete exam").cleanPaper()
                            }
                            if !plan.exams.isEmpty { Button("Cancel") { edit(nil) }.buttonStyle(InkButton()) }
                            Spacer(minLength:0)
                            Button(existing ? "Save exam" : "Plan exam") {
                                book.change { $0.commit(today:today) }
                                all = false
                                selection = nil
                            }.buttonStyle(InkButton(primary:true)).disabled(!allowed).opacity(allowed ? 1 : 0.53)
                        }.cleanPaper(0)
                    }
                }
            }
        }
    }
}
extension View {
    func inputPaper() -> some View {
        textFieldStyle(.plain).font(type(13)).padding(.horizontal,7).frame(height:32)
            .background(Color.white,in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(pen.opacity(0.38)))
    }
}
