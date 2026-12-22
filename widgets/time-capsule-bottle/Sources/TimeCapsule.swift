import DockMagicKit
import SwiftUI

struct TimeCapsule: DockWidget {
    let id = "time-capsule"
    let name = "Time Capsule"
    let symbol = "envelope"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:410,height:472)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Ashore","Write","Opened","Long voyage"] }
    func tile(_ c:TileContext) -> some View { CapsuleTile(c:c) }
    func popup(_ c:PopupContext) -> some View { Cabin(c:c) }
}

extension Journal {
    static func example(_ name:String?,_ now:Date) -> Journal {
        var j = Journal()
        func offset(_ days:Int) -> Date { Calendar.current.date(byAdding:.day,value:days,to:now)! }
        j.letters = [
            Letter(text:"Do you still take the long way home by the sea?",sent:offset(-90),due:offset(-5),opened:offset(-4)),
            Letter(text:"Dear future me,",sent:offset(-12),due:offset(name == "Ashore" ? 0 : name == "Long voyage" ? 12450 : 18))
        ]
        return j
    }
}
struct CapsuleTile: View {
    let c:TileContext
    @ObservedObject var model = Logbook.shared
    var body: some View {
        let sample = c.isPreview
        let loading = sample ? c.previewState == .loading : !model.ready && !model.failed
        let failed = sample ? c.previewState == .failed : model.failed || model.saveError
        let book = sample ? (c.previewState == .empty || loading || failed ? Journal() : Journal.example(c.previewExample,model.now)) : model.book
        let days = book.pending.first?.days(model.now)
        let label = failed ? "Retry" : loading ? "Loading" : days == 0 ? "Open" : days == nil ? "Write" : days == 1 ? "day" : "days"
        let w = c.size.width, h = c.size.height
        let glyph = c.tier == .glyph
        let value = days ?? 0
        let count = value > 0 && !failed
        let radius = min(13,h*0.22)
        let stack = count && !glyph && Double(String(value).count)*8+33 > w
        let sea = glyph || (stack && h < 40) ? 5.0 : h*0.26
        VStack(spacing:0) {
            Group {
                if glyph {
                    if count && Double(String(value).count)*6.8 <= w-7 {
                        Text(String(value)).font(.system(size:14,weight:.bold,design:.serif)).minimumScaleFactor(0.74)
                    } else {
                        Image(systemName:failed ? "exclamationmark.envelope" : loading ? "hourglass" : days == nil ? "square.and.pencil" : count ? "envelope" : "envelope.open.fill").font(.system(size:13))
                    }
                } else if stack {
                    VStack(spacing:-1) {
                        Text(String(value)).font(.system(size:min(h*0.4,(w-9)/(0.61*Double(String(value).count))),weight:.bold,design:.serif)).monospacedDigit()
                        Text(label).font(.system(size:10,weight:.medium))
                    }
                } else if count {
                    HStack(alignment:.firstTextBaseline,spacing:3) {
                        Text(String(value)).font(.system(size:max(13,min(h*0.48,(w-35)/(0.63*Double(String(value).count)))),weight:.bold,design:.serif))
                        Text(label).font(.system(size:max(10,min(14,h*0.21)),weight:.semibold))
                    }.minimumScaleFactor(0.85)
                } else {
                    Text(label).font(.system(size:min(h*0.37,w/(loading ? 4.8 : 3.4)),weight:.bold,design:.serif))
                }
            }.lineLimit(1).padding(.horizontal,4).frame(maxWidth:.infinity,maxHeight:.infinity)
            DMAnimation(c,fps:6) { t in Tide(time:t,miniature:true) }.frame(height:sea)
        }
        .foregroundStyle(ink)
        .frame(width:w,height:h)
        .background(c.isPressed ? wash : c.isPopupOpen ? wash.opacity(0.36) : c.isHovered ? wash.opacity(0.17) : Color.clear)
        .background(paper)
        .clipShape(RoundedRectangle(cornerRadius:radius))
        .overlay(RoundedRectangle(cornerRadius:radius).strokeBorder(ink.opacity(c.isPopupOpen ? 1 : 0.45),lineWidth:c.isPopupOpen ? 2.5 : 1))
        .tileValue(count ? "\(value) \(label)" : label)
        .task { if !sample { await model.load() } }
        .background {
            if !sample {
                TimelineView(.periodic(from:.now,by:60)) { ctx in
                    Color.clear.onChange(of:ctx.date) { _,_ in model.tick() }
                }
            }
        }
    }
}

struct Cabin: View {
    let c: PopupContext
    @ObservedObject var model = Logbook.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    @State private var writing = false
    @State private var archive = false
    @State private var reading:Letter?
    var book: Journal {
        if !c.isPreview { return model.book }
        return c.previewState == .empty || c.previewState == .loading || c.previewState == .failed ? Journal() : Journal.example(c.previewExample,model.now)
    }
    var compose:Bool { writing || c.previewExample == "Write" }
    var history:Bool { archive || c.previewExample == "Opened" }
    var body: some View {
        VStack(spacing:13) {
            HStack {
                Text("Time Capsule").font(.custom("Georgia-Bold",size:24))
                Spacer()
                if compose || reading != nil || history {
                    Button("Done") {
                        if reading != nil { reading = nil }
                        else { writing = false; archive = false }
                    }.keyboardShortcut(.cancelAction)
                } else if c.isPreview ? (c.previewState != .failed && c.previewState != .loading) : model.ready {
                    Button { archive = true } label: {
                        Label("Opened (\(book.archive.count))",systemImage:"tray")
                    }
                }
            }.frame(height:32)
            if !c.isPreview && model.saveError {
                Button("Changes not saved · Retry") { model.save() }
            }
            if let reading {
                Text("Sealed \(stamp(reading.sent,reading.zone))  ·  Opened \(stamp(reading.opened!))").font(.callout)
                ScrollView {
                    Text(verbatim:"Dear future me,\n\n" + reading.text).font(.custom("Georgia",size:17)).lineSpacing(5).textSelection(.enabled).frame(maxWidth:.infinity,alignment:.leading).padding(12)
                }.background(.white.opacity(0.45))
            } else if compose {
                editor
            } else if history {
                Text("Opened letters").font(.custom("Georgia",size:21))
                if book.archive.isEmpty {
                    scene
                    Text("Letters you open will be kept here.")
                    Spacer()
                } else { list(book.archive,opened:true) }
            } else {
                scene
                if c.isPreview ? c.previewState == .failed : model.failed {
                    Spacer()
                    Text("Couldn’t load your letters.")
                    Button("Try again") { Task { await model.load() } }
                    Spacer()
                } else if c.isPreview ? c.previewState == .loading : !model.ready {
                    Spacer()
                    Text("Loading your letters…").font(.custom("Georgia",size:18))
                    Spacer()
                } else {
                    if book.pending.isEmpty {
                        Spacer()
                        Text("A letter to your future self").font(.custom("Georgia",size:21))
                        Text("Choose a day for your bottle to return.").font(.system(size:14))
                        Spacer()
                    } else { list(book.pending,opened:false) }
                    HStack {
                        Toggle("Arrival alerts",isOn:Binding(get:{book.alerts},set:{ model.book.alerts = $0; model.save(); model.tick() })).toggleStyle(.switch).controlSize(.small)
                        Spacer()
                        action(book.draft.isEmpty ? "Write a letter" : "Continue draft",icon:"square.and.pencil") { writing = true }
                    }
                    if model.alertError { Text(book.alerts ? "Some alerts are off. Check notification access." : "Couldn’t cancel all alerts.").font(.caption) }
                }
            }
        }
        .buttonStyle(.plain).font(.system(size:14,weight:.medium)).foregroundStyle(ink).tint(ink)
        .padding(20).frame(maxWidth:.infinity,maxHeight:.infinity).background(paper)
        .environment(\.locale,Locale(identifier:"en_US")).environment(\.colorScheme,.light)
        .task { if !c.isPreview { await model.load() } }
    }
    var scene:some View {
        let letters = book.pending
        let afloat = letters.contains { $0.due > model.now }
        let arrived = letters.contains { $0.due <= model.now }
        return ZStack {
            Headland()
            DMAnimation(c,fps:10) { t in Tide(time:t,atSea:afloat) }
            if arrived {
                Canvas { g,size in
                    bottle(g,x:size.width*0.8575,y:size.height*0.861,angle:-0.38,scale:1.04)
                }
                .transition(.offset(x:-140,y:-33))
            }
        }.animation(reduced || !arrived ? nil : .easeOut(duration:2.6),value:arrived).frame(height:166).clipped().overlay(Rectangle().strokeBorder(ink,lineWidth:1.3)).padding(3).overlay(Rectangle().strokeBorder(ink.opacity(0.6)))
    }
    func action(_ title:String,icon:String,perform:@escaping ()->Void) -> some View {
        Button(action:perform) {
            Label(title,systemImage:icon).padding(.horizontal,16).frame(height:38).foregroundStyle(paper).background(ink,in:RoundedRectangle(cornerRadius:8))
        }
    }
    func list(_ letters:[Letter],opened:Bool) -> some View {
        ScrollView {
            LazyVStack(spacing:0) {
                ForEach(letters) { l in
                    let days = l.days(model.now)
                    HStack(spacing:12) {
                        Image(systemName:opened ? "envelope.open" : days == 0 ? "envelope.fill" : "lock").font(.title3).frame(width:24)
                        VStack(alignment:.leading,spacing:4) {
                            Text(opened ? "Opened \(stamp(l.opened!))" : days == 0 ? "Washed ashore" : "Arrives \(stamp(l.due,l.zone))").font(.custom("Georgia-Bold",size:16))
                            Text("Sealed \(stamp(l.sent,l.zone))").font(.system(size:12))
                        }
                        Spacer()
                        if opened || days == 0 {
                            Button(opened ? "Read" : "Open") {
                                if let letter = model.book.open(l.id,at:Date()) {
                                    reading = letter
                                    model.save()
                                    model.tick()
                                }
                            }.padding(9).background(wash.opacity(0.15),in:Capsule())
                        } else { Text(days == 1 ? "1 day" : "\(days) days").font(.custom("Georgia-Bold",size:17)) }
                    }.padding(.vertical,11).padding(.horizontal,4)
                    Divider()
                }
            }
        }
    }
    var editor:some View {
        let tomorrow = Calendar.current.startOfDay(for:Calendar.current.date(byAdding:.day,value:1,to:model.now)!)
        let valid = !book.draft.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && book.date >= tomorrow
        return VStack(alignment:.leading,spacing:12) {
            Text("Dear future me,").font(.custom("Georgia-Italic",size:19))
            TextEditor(text:Binding(get:{model.book.draft},set:{model.book.draft = $0; model.save()}))
                .font(.custom("Georgia",size:16)).scrollContentBackground(.hidden).padding(8).background(.white.opacity(0.58)).border(ink.opacity(0.4))
            DatePicker("Open on",selection:Binding(get:{max(tomorrow,model.book.date)},set:{model.book.date = $0; model.save()}),in:tomorrow...,displayedComponents:.date).datePickerStyle(.field)
            Text("Once sealed, this letter stays closed until midnight on the chosen day (\(TimeZone.current.identifier)).").font(.system(size:12)).fixedSize(horizontal:false,vertical:true)
            HStack {
                Text(model.saveError ? "Save failed" : "Draft autosaves").font(.caption)
                Spacer()
                action("Seal in bottle",icon:"lock") {
                    if model.book.seal(Date()) { model.save(); model.tick(); writing = false }
                }.disabled(!valid || model.saveError).opacity(valid ? 1 : 0.5)
            }
        }.onChange(of:tomorrow) { _,day in if !c.isPreview && model.book.date < day { model.book.date = day; model.save() } }.onAppear { if !c.isPreview && model.book.date < tomorrow { model.book.date = tomorrow; model.save() } }
    }
}
