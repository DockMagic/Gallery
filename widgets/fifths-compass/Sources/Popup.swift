import SwiftUI

struct Plate: ButtonStyle {
    var gold = false
    var dark = false
    var danger = false
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c:Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius:7)
        c.label.font(.system(size:13,weight:.semibold))
            .foregroundStyle(danger ? Color.rust : dark ? Color.parchment : Color.deep)
            .padding(.horizontal,10).frame(minHeight:31)
            .background {
                shape.fill(dark ? enamel : gold ? brass : vellum)
                    .shadow(color:.deep.opacity(0.65),radius:1,y:c.isPressed ? 0 : 2)
                    .overlay(shape.strokeBorder(dark ? Color.gilded.opacity(0.7) : .bronze,lineWidth:1))
                    .overlay(shape.inset(by:2).stroke(.white.opacity(dark ? 0.14 : 0.6),lineWidth:1))
            }
            .contentShape(shape)
            .brightness(c.isPressed ? -0.13 : 0)
            .offset(y:c.isPressed ? 1 : 0)
            .opacity(enabled ? 1 : 0.55)
    }
}
struct Leaf: View {
    var body: some View {
        let shape = RoundedRectangle(cornerRadius:10)
        shape.fill(vellum)
            .overlay(shape.strokeBorder(Color.bronze,lineWidth:1.5))
            .overlay(shape.inset(by:5).stroke(Color.bronze.opacity(0.58),lineWidth:0.8))
            .shadow(color:.deep.opacity(0.38),radius:3,y:3)
    }
}

struct CompassPopup: View {
    @ObservedObject var model: CompassModel
    @State var library = false
    @Environment(\.accessibilityReduceMotion) var reduce
    @Namespace private var cursor
    @State private var slot: Int?
    @State private var confirm = false
    @State private var deleting: UUID?
    @State private var message = ""
    @State private var now = Date.now
    var book: Book { model.book }
    var tune: Tune { book.tune }
    var key: Key? { model.key }
    @State private var snapOnOpen = false
    func clear() {
        slot = nil; confirm = false; message = ""; deleting = nil
    }
    func open(_ id:UUID?) {
        clear()
        model.update { $0.open(id) }
        if library {
            snapOnOpen = true
        } else {
            model.align(reduceMotion:reduce)
        }
        library = false
    }
    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:12) {
                Rose(simple:true).frame(width:29,height:29)
                Text("Fifths Compass").font(.atlas(22))
                Spacer()
                if model.unsaved {
                    Button("Not saved · Retry") { model.persist() }.buttonStyle(Plate(gold:true))
                }
                if model.phase == .ready {
                    Button { clear(); model.stop(); library.toggle(); now = .now } label: {
                        Label(library ? "Compass" : "Songbook (\(book.songs.count))",systemImage:library ? "arrow.left" : "book.closed")
                    }.buttonStyle(Plate(dark:true))
                }
            }.padding(.horizontal,18).frame(height:51).foregroundStyle(Color.parchment)
            Rectangle().fill(brass).frame(height:3)
            if model.phase != .ready { unavailable }
            else if library { songs }
            else {
                HStack(spacing:26) {
                    Dial(model:model, change:clear)
                        .onAppear {
                            if snapOnOpen {
                                snapOnOpen = false
                                model.align(reduceMotion:reduce)
                            }
                        }
                    details.frame(width:256,height:294).background(Leaf())
                }.frame(maxWidth:.infinity).frame(height:356)
                Rectangle().fill(brass).frame(height:3)
                instrument
            }
        }
        .background(alignment:.top) {
            VStack(spacing:0) {
                Color.clear.frame(height:54)
                SeaChart().frame(height:library || model.phase != .ready ? 572 : 356)
                Spacer(minLength:0)
            }
        }.background(enamel)
        .frame(width:660,height:626)
        .onAppear { now = .now }
        .onReceive(NotificationCenter.default.publisher(for:.NSCalendarDayChanged)) { _ in now = .now }
        .onDisappear { model.stop() }
    }
    var unavailable: some View {
        VStack(spacing:24) {
            MiniCompass(angle:0,size:234)
            VStack(spacing:12) {
                if model.phase == .failed {
                    Text("Can’t read the songbook").font(.atlas(21))
                    Text("Your saved songs are untouched. Try opening it again.")
                    Button("Try again") { Task { await model.load() } }.buttonStyle(Plate(dark:true))
                } else {
                    Text("Opening the songbook").font(.atlas(21))
                    Text("Reading your songs and drafts on this Mac.")
                }
            }.foregroundStyle(Color.deep).padding(22).background(Leaf())
        }.frame(maxWidth:.infinity,maxHeight:.infinity)
    }
    @ViewBuilder var details: some View {
        VStack(spacing:8) {
            if let key {
                musicText(key.name + " major",size:30)
                Text(key.count).font(.system(size:15,weight:.semibold)).foregroundStyle(Color.rust)
                Staff(key:key).padding(.horizontal,21)
                if key.fifths != 0 {
                    musicText(key.signature,size:16,weight:.semibold).lineLimit(1).minimumScaleFactor(0.83)
                }
                Rectangle().fill(Color.bronze.opacity(0.45)).frame(width:192,height:1).padding(.vertical,3)
                HStack {
                    Text("Relative minor").font(.system(size:14))
                    musicText(key.relative,size:17)
                }
                if let twin = key.twin {
                    Button("Spell as " + twin.name + " major") { clear(); model.choose(twin,reduceMotion:reduce) }
                        .buttonStyle(Plate(dark:true)).padding(.top,5)
                } else {
                    Label("Drag the dial or tap a key",systemImage:"arrow.triangle.2.circlepath")
                        .font(.system(size:12,weight:.medium)).padding(.top,9)
                }
            } else {
                Text("Choose a key").font(.atlas(25))
                MiniCompass(angle:0,size:96).padding(.vertical,9)
                Text("Tap a letter or turn the dial to bring a key to the red pointer.")
                    .font(.atlas(15,bold:false)).multilineTextAlignment(.center)
                Text("Major outside · Minor inside").font(.system(size:12,weight:.semibold)).foregroundStyle(Color.rust)
            }
        }.padding(.horizontal,12).foregroundStyle(Color.deep)
    }
    var instrument: some View {
        VStack(spacing:10) {
            HStack(spacing:8) {
                ForEach(0..<7,id:\.self) { i in
                    Button {
                        let target = slot
                        model.stop()
                        model.update { $0.tune.put(i,replacing:target) }
                        clear()
                        if let key { model.sound(key.triad(i)) }
                    } label: {
                        VStack(spacing:3) {
                            Text(Key.degrees[i]).font(.atlas(14)).foregroundStyle(Color.bronze)
                            ZStack {
                                if let key {
                                    musicText(key.chord(i),size:20).id(key.fifths)
                                        .transition(.asymmetric(insertion:.offset(x:84),removal:.offset(x:-84)))
                                } else { Text("—").font(.atlas(20)) }
                            }.frame(maxWidth:.infinity).frame(height:25).clipped()
                            .animation(reduce ? nil : .easeInOut(duration:0.2),value:key?.fifths)
                        }.frame(minWidth:0,maxWidth:.infinity).frame(height:59)
                    }.buttonStyle(Plate(gold:slot != nil)).disabled(key == nil)
                }
            }
            HStack(spacing:7) {
                Button {
                    if model.playing == nil { model.play() } else { model.stop() }
                } label: {
                    Label(model.playing == nil ? "Play" : "Stop",systemImage:model.playing == nil ? "play.fill" : "stop.fill")
                        .frame(width:61,height:37)
                }.buttonStyle(Plate(gold:true)).disabled(tune.steps.isEmpty)
                ForEach(0..<8,id:\.self) { i in
                    let filled = tune.steps.indices.contains(i)
                    let lit = model.playing == i || slot == i
                    Button {
                        clear()
                        slot = i
                    } label: {
                        musicText(filled ? key?.chord(tune.steps[i]) ?? "" : "·",size:16)
                            .frame(minWidth:0,maxWidth:.infinity).frame(height:36).foregroundStyle(lit ? Color.deep : .parchment)
                            .background(RoundedRectangle(cornerRadius:6).fill(lit ? Color.gilded : Color.deep))
                            .overlay(RoundedRectangle(cornerRadius:6).strokeBorder(Color.gilded.opacity(filled ? 0.75 : 0.28),lineWidth:1))
                    }.buttonStyle(.plain)
                    .overlay(alignment:.bottom) {
                        if model.playing == i {
                            Capsule().fill(brass).frame(width:40,height:4)
                                .matchedGeometryEffect(id:"position",in:cursor)
                                .offset(y:6)
                        }
                    }
                    .disabled(!filled).accessibilityLabel("Edit chord \(i+1)")
                }
            }.animation(reduce ? nil : .easeInOut(duration:0.2),value:model.playing)
            HStack(spacing:9) {
                TextField("",text:Binding(get:{ tune.title },set:{ value in
                    guard value.utf8.count <= 4096 else {
                        message = "That paste is too long. Enter a title up to 160 characters."
                        return
                    }
                    model.update { $0.tune.title = value }
                    message = ""
                }),prompt:Text("Song title").foregroundColor(.ocean.opacity(0.75)))
                .font(.atlas(15,bold:false)).foregroundStyle(Color.deep).textFieldStyle(.plain)
                .padding(.horizontal,10).frame(height:33)
                .background(RoundedRectangle(cornerRadius:6).fill(vellum))
                .colorScheme(.light).accessibilityLabel("Song title")
                .onSubmit(save)
                Button(book.active == nil ? "Save song" : "Save changes",action:save)
                    .buttonStyle(Plate(gold:true)).disabled(!book.dirty)
                if book.active != nil {
                    Button(!book.draft.hasContent ? "New song" : "Draft") { open(nil) }.buttonStyle(Plate(dark:true))
                }
                if book.dirty {
                    Button(book.active == nil ? "Clear" : "Revert") { clear(); confirm = true }
                        .buttonStyle(Plate(dark:true))
                }
            }
            HStack {
                if confirm {
                    Text(slot != nil ? "Remove this chord?" : book.active == nil ? "Clear this draft?" : "Discard these edits?")
                    Button("Cancel",action:clear).buttonStyle(Plate(dark:true))
                    Button("Confirm") {
                        if let slot { model.update { $0.tune.remove(slot) } }
                        else { model.update { $0.reset() }; model.align(reduceMotion:reduce) }
                        clear()
                    }.buttonStyle(Plate(danger:true))
                } else if let slot {
                    Text("Tap a chord above to replace chord \(slot+1).")
                    Button("Remove") { confirm = true }.buttonStyle(Plate(danger:true))
                    Button("Cancel",action:clear).buttonStyle(Plate(dark:true))
                } else {
                    Text(hint)
                }
            }.font(.system(size:13,weight:.medium)).foregroundStyle(Color.parchment).frame(height:31)
        }.padding(.horizontal,18).frame(height:213)
    }
    var hint: String {
        if model.unsaved { return "Changes are in memory only. Retry saving before quitting." }
        if model.audioFailed { return "Can’t play sound. Check your audio output and try again." }
        if !message.isEmpty { return message }
        if tune.clean.count > 160 { return "Shorten the title to 160 characters." }
        if key == nil { return "Choose a key to unlock its seven chords." }
        if tune.steps.isEmpty { return "Tap a chord above to hear it and start a progression of up to eight." }
        if tune.steps.count == 8 { return "8 of 8 chords · Tap above to listen or select a step to edit." }
        return "\(tune.steps.count) of 8 chords · Tap a step to edit · Turning the dial transposes the song"
    }
    func save() {
        if let issue = tune.issue { message = issue; return }
        model.update { $0.save() }
        clear()
    }
    var songs: some View {
        VStack(spacing:12) {
            HStack {
                Text("Songbook").font(.atlas(24))
                Spacer()
                Button(!book.draft.hasContent ? "New song" : "Continue draft") { open(nil) }.buttonStyle(Plate(dark:true))
            }
            Divider()
            if book.songs.isEmpty {
                Spacer()
                MiniCompass(angle:0,size:150)
                Text("No saved songs yet").font(.atlas(20))
                Text("Choose a key, add chords and give your song a title.")
                Spacer()
            } else {
                ScrollView {
                    LazyVStack(spacing:12) {
                        ForEach(book.songs) { song in
                            HStack(spacing:10) {
                                VStack(alignment:.leading,spacing:5) {
                                    Text(song.saved.title).font(.atlas(17)).lineLimit(1).truncationMode(.middle).help(song.saved.title)
                                    musicText((song.saved.key?.name ?? "") + " major   ·   " + song.saved.sequence,size:14,weight:.regular)
                                    Text(song.stamp(now:now) + (song.edit == nil ? "" : " · Unfinished edits"))
                                        .font(.system(size:12)).foregroundStyle(Color.rust)
                                }
                                Spacer()
                                if deleting == song.id {
                                    Button("Cancel") { deleting = nil }.buttonStyle(Plate(dark:true))
                                    Button("Confirm delete") { model.update { $0.delete(song.id) }; clear(); model.align() }
                                        .buttonStyle(Plate(danger:true))
                                } else {
                                    Button(song.edit == nil ? "Open" : "Resume") { open(song.id) }.buttonStyle(Plate(dark:true))
                                    Button("Delete") { deleting = song.id }.buttonStyle(Plate(danger:true))
                                }
                            }
                            Divider()
                        }
                    }.padding(4)
                }
            }
        }.foregroundStyle(Color.deep).padding(24).frame(maxWidth:.infinity,maxHeight:.infinity).background(Leaf()).padding(24)
    }
}
