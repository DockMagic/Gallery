import SwiftUI

struct Turn: AnimatableModifier {
    var angle: Double
    var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }
    func body(content: Content) -> some View {
        content.opacity(abs(angle) < 90 ? 1 : 0)
            .rotation3DEffect(.degrees(angle),axis:(x:0,y:1,z:0),perspective:0.18)
    }
}

struct Flashcard: View {
    var card: Card
    var answer: Bool
    var flip: () -> Void
    var rate: (Bool) -> Void
    var body: some View {
        ZStack {
            side(false).modifier(Turn(angle:answer ? -180 : 0)).allowsHitTesting(!answer).accessibilityHidden(answer)
            side(true).modifier(Turn(angle:answer ? 0 : 180)).allowsHitTesting(answer).accessibilityHidden(!answer)
        }
    }
    func side(_ back: Bool) -> some View {
        let text = back ? card.back : card.front
        let title = Text(text).font(book(text.count < 70 ? 29 : 20))
            .multilineTextAlignment(.center).fixedSize(horizontal:false,vertical:true)
        return VStack(spacing:13) {
            HStack {
                Text(back ? "ANSWER" : "QUESTION")
                    .tracking(2).foregroundStyle(faded)
                Spacer()
                Circle().fill(tabs[card.box-1]).frame(width:9,height:9)
                Text("Box \(card.box)").foregroundStyle(faded)
            }.font(.system(size:12,weight:.bold))
            Rectangle().fill(Color(0xB66A52).opacity(0.57)).frame(height:1)
            ViewThatFits(in:.vertical) {
                title
                ScrollView { title.frame(maxWidth:.infinity).padding(.horizontal,8) }.id(card.id)
            }
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .contentShape(Rectangle())
            .onTapGesture(perform:flip)
            if back {
                HStack(spacing:12) {
                    ForEach([false,true],id:\.self) { good in
                        let next = card.rated(good,on:0)
                        Button { rate(good) } label: {
                            VStack(spacing:4) {
                                Text(good ? "2   Remembered" : "1   Again").font(.system(size:15,weight:.bold))
                                Text("Box \(next.box)  ·  \(next.due == 1 ? "Tomorrow" : "In \(next.due) days")")
                                    .font(.system(size:12,weight:.medium))
                            }.frame(maxWidth:.infinity).frame(height:55)
                                .foregroundStyle(good ? cream : Color(0x86331F))
                                .background(good ? forest : Color(0xF1D6BD),in:RoundedRectangle(cornerRadius:8))
                        }.buttonStyle(.plain)
                    }
                }
            } else {
                Button(action:flip) {
                    HStack(spacing:9) {
                        Image(systemName:"arrow.triangle.2.circlepath")
                        Text("Flip card")
                        Text("Space").font(.system(size:11,weight:.bold))
                            .padding(.horizontal,6).padding(.vertical,2)
                            .overlay(RoundedRectangle(cornerRadius:4).strokeBorder(cream.opacity(0.6)))
                    }
                }.buttonStyle(DeskButton(primary:true,light:true))
            }
        }
        .padding(.horizontal,28).padding(.vertical,22)
        .background(Stationery())
    }
}

struct CardEditor: View {
    @Binding var data: Catalog
    let day: Int
    @Binding var note: String
    let close: (SectionName?) -> Void
    enum Field { case title, front, back, many }
    @FocusState var field: Field?
    var first: Bool { data.deck == nil }
    var naming: Bool { first || data.editor == .deck }
    var batch: Bool { data.editor == .batch }
    var edit: Bool { data.editing != nil }
    var body: some View {
        Group {
            if naming {
                VStack(spacing:16) {
                    Image(systemName:"books.vertical").font(.system(size:38)).foregroundStyle(forest)
                    Text(first ? "Create your first deck" : "New deck").font(book(26,bold:true))
                    Text("Start in Box 1. Cards you remember move up and come back less often.")
                        .font(.system(size:14)).foregroundStyle(faded).multilineTextAlignment(.center)
                    HStack(spacing:12) {
                        TextField("Deck name",text:$data.title).textFieldStyle(.plain)
                            .padding(10).background(.white.opacity(0.8),in:RoundedRectangle(cornerRadius:6))
                            .focused($field,equals:.title).onSubmit { data.create() }
                        Button("Create deck") { data.create() }.disabled(!data.validName).buttonStyle(DeskButton(primary:true,light:true))
                        if !first { Button("Cancel") { close(nil) }.buttonStyle(DeskButton(light:true)) }
                    }.frame(maxWidth:470)
                    if !data.title.trimmed.isEmpty && !data.validName { Text("That deck name is already in use.").foregroundStyle(faded) }
                }
            } else {
                let parsed = Batch(data.paste)
                let valid = batch ? parsed.errors.isEmpty && !parsed.pairs.isEmpty : !data.front.trimmed.isEmpty && !data.back.trimmed.isEmpty
                VStack(spacing:10) {
                    HStack {
                        Text(edit ? "Edit card" : "Add cards").font(book(19,bold:true))
                        Spacer()
                        if !edit {
                            Picker("Entry", selection:$data.editor) {
                                Text("One card").tag(Editor.single as Editor?)
                                Text("Paste lines").tag(Editor.batch as Editor?)
                            }.labelsHidden().pickerStyle(.segmented).frame(width:210)
                        }
                    }
                    if batch {
                        Text("One pair per line. Separate the front and back with a tab or |.")
                            .frame(maxWidth:.infinity,alignment:.leading).foregroundStyle(faded)
                        entry($data.paste,.many)
                    } else {
                        HStack(spacing:16) {
                            ForEach([Field.front,.back],id:\.self) { f in
                                VStack(alignment:.leading,spacing:5) {
                                    Text(f == .front ? "Front · Question" : "Back · Answer").fontWeight(.medium).foregroundStyle(faded)
                                    entry(f == .front ? $data.front : $data.back,f)
                                }
                            }
                        }
                    }
                    HStack(spacing:10) {
                        if batch && !parsed.errors.isEmpty {
                            Text("Check line \(parsed.errors[0])  ·  \(parsed.errors.count) invalid").foregroundStyle(Color(0x8C3022))
                        } else {
                            Text(batch ? "\(parsed.pairs.count) ready" : note).foregroundStyle(forest)
                        }
                        Spacer()
                        Button(edit ? "Cancel" : (data.front.isEmpty && data.back.isEmpty && data.paste.isEmpty) ? "Done" : "Discard draft") { close(edit ? .cards : nil) }.buttonStyle(DeskButton(light:true))
                        Button(edit ? "Save changes" : batch ? "Add all" : "Add card") {
                            let isEdit = edit
                            let count = data.add(on:day)
                            if count > 0 {
                                if batch && (!data.front.isEmpty || !data.back.isEmpty) {
                                    data.editor = .single
                                } else if isEdit || batch { close(.cards) }
                                else { note = "Card added"; field = .front }
                            }
                        }.buttonStyle(DeskButton(primary:true,light:true)).disabled(!valid).keyboardShortcut(.return,modifiers:.command)
                    }
                }
            }
        }.font(.system(size:14)).padding(22)
            .onAppear { field = naming ? .title : batch ? .many : .front }
            .onChange(of:data.editor) { _,_ in field = batch ? .many : .front; note = "" }
    }

    func entry(_ text: Binding<String>,_ f: Field) -> some View {
        TextEditor(text:text).font(.system(size:15)).scrollContentBackground(.hidden)
            .focused($field,equals:f).padding(8)
            .background(.white.opacity(0.76),in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(field == f ? forest : faded.opacity(0.4)))
    }
}

struct ProgressPage: View {
    let deck: Deck
    let day: Int
    var body: some View {
        let weeks = deck.weeks(day)
        let peak = max(1,weeks.map { $0.counts.reduce(0,+) }.max() ?? 0)
        VStack(spacing:13) {
            HStack {
                Text("Weekly progress").font(book(19,bold:true))
                Spacer()
                Text("Cards by box  ·  Last 8 weeks").foregroundStyle(faded)
            }
            HStack(spacing:14) {
                ForEach(0..<5) { i in
                    HStack(spacing:5) {
                        RoundedRectangle(cornerRadius:2).fill(tabs[i]).frame(width:11,height:11)
                        Text("Box \(i+1)")
                    }
                }
            }.font(.system(size:12,weight:.medium))
            if deck.history.isEmpty {
                Spacer()
                Text("Add cards to start tracking progress.").foregroundStyle(faded)
                Spacer()
            } else {
                HStack(spacing:2) {
                    ForEach(weeks,id:\.start) { week in
                        VStack(spacing:5) {
                            Text("\(week.counts.reduce(0,+))").bold()
                            GeometryReader { frame in
                                VStack(spacing:0) {
                                    Spacer(minLength:0)
                                    ForEach((0..<5).reversed(),id:\.self) { i in
                                        Rectangle().fill(tabs[i])
                                            .frame(height:frame.size.height * CGFloat(week.counts[i])/CGFloat(peak))
                                    }
                                }.frame(width:frame.size.width)
                            }.frame(width:33)
                            Text(week.start == Day.monday(day) ? "This week" : Day.label(week.start))
                            Text("↑ \(week.promotions)").foregroundStyle(forest).bold()
                        }
                        .frame(maxWidth:.infinity)
                        .help(week.counts.enumerated().map { "Box \($0.offset+1) · \($0.element)" }.joined(separator:"\n"))
                    }
                }.font(.system(size:12)).monospacedDigit()
                Text("↑  Times a card moved up a box that week").foregroundStyle(faded)
            }
        }.font(.system(size:13)).padding(20)
    }
}
