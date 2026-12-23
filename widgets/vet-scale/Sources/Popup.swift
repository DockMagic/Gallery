import SwiftUI
import DockMagicKit

struct Cap: ButtonStyle {
    var tint: Color? = nil
    var height: CGFloat = 31
    @Environment(\.isEnabled) var enabled
    func makeBody(configuration c: Configuration) -> some View {
        let rim = RoundedRectangle(cornerRadius:9,style:.continuous)
        c.label
            .font(.system(size:13,weight:.semibold,design:.rounded))
            .lineLimit(1)
            .foregroundStyle(tint == nil ? Color.milk : .deep)
            .padding(.horizontal,9).frame(minWidth:26,minHeight:height)
            .background {
                rim.fill(.linearGradient(colors:[tint ?? Color(0x37676A),tint?.opacity(0.85) ?? Color(0x205054)],startPoint:.top,endPoint:.bottom))
                    .overlay(rim.strokeBorder(.white.opacity(0.21),lineWidth:1))
                    .shadow(color:.black.opacity(c.isPressed ? 0 : 0.25),radius:1,y:2)
            }
            .contentShape(rim)
            .opacity(enabled ? (c.isPressed ? 0.74 : 1) : 0.43)
    }
}
extension View {
    func well(_ inset:CGFloat = 12) -> some View {
        self.padding(inset).background {
            let shape = RoundedRectangle(cornerRadius:15,style:.continuous)
            shape.fill(Color(0x082629).opacity(0.64))
                .overlay(shape.strokeBorder(Color.muted.opacity(0.21)))
        }
    }
    func heading(_ size:CGFloat = 16) -> some View {
        font(.system(size:size,weight:.bold,design:.rounded)).foregroundStyle(Color.milk)
    }
    func caption(_ color:Color = .muted) -> some View {
        font(.system(size:12,weight:.medium,design:.rounded)).foregroundStyle(color)
    }
}

struct Kilograms: View {
    let title: String
    @Binding var text: String
    @FocusState private var focused: Bool
    var body: some View {
        VStack(alignment:.leading,spacing:5) {
            Text(title).caption()
            HStack {
                TextField("",text:$text,prompt:Text("Weight").foregroundColor(.muted.opacity(0.75)))
                    .textFieldStyle(.plain).focused($focused).accessibilityLabel(title)
                    .font(.system(size:19,weight:.semibold,design:.rounded)).monospacedDigit()
                Text("kg").caption(.mint)
            }
            .padding(.horizontal,12).frame(height:40)
            .background(Color.deep,in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(focused ? Color.honey : .muted.opacity(0.38)))
        }
    }
}

struct VetScalePopup: View {
    let c: PopupContext
    @ObservedObject var store = ScaleStore.shared
    @State var calendar = false
    @State var confirm = false
    @State private var copyState = ""
    var face: Face { Face(store:store,preview:c.isPreview,state:c.previewState,example:c.previewExample) }

    var body: some View {
        let f = face
        ZStack {
            enamel
            VStack(spacing:12) {
                if f.unsaved {
                    HStack {
                        Text("Not saved. Keep this app open and retry.").caption(.honey)
                        Spacer()
                        Button("Retry") { store.flush() }
                    }
                }
                if let note = f.log.note {
                    editor(f,note)
                } else if let range = f.log.rangeNote {
                    target(f,range)
                } else {
                    header(f)
                    if let last = f.last {
                        overview(f,last)
                    } else {
                        welcome(f)
                    }
                }
            }
            .padding(16)
            .disabled(calendar || confirm)
            if let note = f.log.note, calendar || (c.isPreview && c.previewExample == "Calendar") {
                Color.black.opacity(0.56).onTapGesture { calendar = false }
                DayPanel(selected:note.day,today:f.today) { day in
                    if let day { mutate { $0.note?.day = day } }
                    calendar = false
                }
            }
            if confirm {
                Color.black.opacity(0.58).onTapGesture { confirm = false }
                VStack(spacing:16) {
                    Text(f.log.note == nil ? "Remove the vet’s target?" : "Delete this weighing?").heading(19)
                    if let id = f.log.note?.editing, let entry = f.log.entries.first(where: { $0.id == id }) {
                        Text(entry.day.label + "  •  " + Mass.kg(entry.weight)).caption()
                    } else {
                        Text("Your weighings will stay in the record.").caption()
                    }
                    HStack {
                        Button("Keep") { confirm = false }
                        Button("Delete") {
                            mutate { log in
                                if let id = log.note?.editing { log.remove(id) }
                                else { log.target = nil; log.rangeNote = nil }
                            }
                            confirm = false
                        }.buttonStyle(Cap(tint:.honey))
                    }
                }.padding(24).background(enamel,in:RoundedRectangle(cornerRadius:18))
            }
        }
        .buttonStyle(Cap())
        .foregroundStyle(Color.milk)
        .font(.system(size:14,weight:.medium,design:.rounded))
        .tint(.honey).environment(\.locale,Locale(identifier:"en_US"))
        .onAppear { store.checkDay() }
    }
    func mutate(_ action: (inout Journal) -> Void) {
        copyState = ""
        store.update { action(&$0.current) }
    }
    func header(_ f:Face) -> some View {
        HStack(spacing:6) {
            Text("Vet Scale").heading(22)
            Spacer()
            if f.status == .ready {
                ForEach(Pet.allCases,id:\.self) { pet in
                    Button { store.update { $0.pet = pet }; copyState = "" } label: {
                        Text(pet.rawValue).frame(width:42)
                    }.buttonStyle(Cap(tint:f.pet == pet ? .mint : nil))
                }
            }
        }
    }
    func scene(_ f:Face,weight:Int?) -> some View {
        Instrument(event:DialEvent(pet:f.pet,weight:weight,trigger:0,reading:f.last?.id),preview:c.isPreview)
    }
    func add(_ f:Face) -> some View {
        Button {
            store.checkDay()
            mutate { $0.note = Note(day:store.today) }
        } label: {
            Label("Add weighing",systemImage:"plus").frame(maxWidth:.infinity)
        }.buttonStyle(Cap(tint:.honey,height:38))
    }
    func rangeButton(_ f:Face) -> some View {
        Button {
            mutate { $0.rangeNote = RangeNote($0.target) }
        } label: {
            HStack(spacing:6) {
                if let band = f.log.target {
                    Circle().fill(Color.mint).frame(width:9,height:9)
                    Text("Target  " + band.label)
                    Image(systemName:"pencil")
                } else { Text("Set vet target") }
            }
        }
    }
    func welcome(_ f:Face) -> some View {
        VStack(spacing:18) {
            Spacer(minLength:0)
            scene(f,weight:nil).frame(maxWidth:360,maxHeight:210)
            if f.status == .ready {
                Text("No \(f.pet.rawValue.lowercased()) weighings yet").heading(21)
                Text("Weigh your \(f.pet.rawValue.lowercased()) directly, or hold them on the scale and subtract your weight.").caption()
                    .multilineTextAlignment(.center).frame(width:310)
                rangeButton(f)
                Spacer(minLength:0)
                add(f)
            } else if f.status == .loading {
                Text("Opening your record").heading(19)
                Text("Reading the weighings saved on this Mac.").caption()
                Spacer()
            } else {
                Text("Couldn’t open your record").heading(19)
                Text("Your saved data is untouched. Try reading it again.").caption()
                Button("Try again") { Task { await store.load() } }.buttonStyle(Cap(tint:.honey))
                Spacer()
            }
        }.frame(maxWidth:.infinity)
    }
    @ViewBuilder func overview(_ f:Face,_ last:Reading) -> some View {
        HStack(spacing:20) {
            scene(f,weight:last.weight).frame(width:212,height:120)
            VStack(alignment:.leading,spacing:4) {
                Text("Latest • " + last.day.label).caption()
                Text(Mass.kg(last.weight)).heading(34).monospacedDigit().lineLimit(1).minimumScaleFactor(0.8)
                if let delta = f.delta, let base = f.log.baseline(f.today) {
                    Text(Mass.kg(delta,signed:true) + " in 3 months").foregroundStyle(Color.honey)
                        .lineLimit(1).minimumScaleFactor(0.84)
                    Text("Baseline • " + base.day.label).caption()
                } else {
                    Text("No 3-month comparison yet").caption()
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }
        VStack(spacing:6) {
            HStack {
                Text("Weight over time").heading()
                Spacer()
                rangeButton(f)
            }
            WeightTrace(log:f.log).frame(height:107)
        }.well(10)
        history(f)
        HStack(spacing:10) {
            Button {
                let report = f.log.report(f.pet,today:f.today)
                Task {
                    do { try await DM.copy(report); copyState = "Copied" }
                    catch { copyState = "Copy failed • retry" }
                }
            } label: {
                Label(copyState.isEmpty ? "Copy record" : copyState,systemImage:copyState == "Copied" ? "checkmark" : "doc.on.doc").frame(minWidth:120)
            }.buttonStyle(Cap(height:38))
            add(f)
        }
    }
    func history(_ f:Face) -> some View {
        let ends = f.log.monthEnds
        return VStack(alignment:.leading,spacing:5) {
            HStack {
                Text("Weighings (\(f.log.entries.count))").heading()
                Spacer()
                Text("Change vs. last reading in prior month").caption()
            }
            HStack(spacing:0) {
                Text("Date").frame(width:108,alignment:.leading)
                Text("Weight").frame(width:87,alignment:.leading)
                Text("Score").frame(width:57)
                Text("Monthly %").frame(width:104)
            }.caption()
            ScrollView {
                LazyVStack(spacing:0) {
                    ForEach(f.log.entries.reversed()) { item in
                        HStack(spacing:0) {
                            Text(item.day.label).frame(width:108,alignment:.leading)
                            Text(Mass.kg(item.weight)).frame(width:87,alignment:.leading)
                            Text(item.score.map { "\($0)/9" } ?? "—").frame(width:57)
                            Text(f.log.change(item,ends:ends)).foregroundStyle(Color.mint).frame(width:104)
                            Spacer()
                            Button("Edit") { mutate { $0.note = Note(day:f.today,entry:item) } }
                                .buttonStyle(Cap(height:25))
                                .accessibilityLabel("Edit weighing on \(item.day.label)")
                        }.font(.system(size:13,weight:.semibold,design:.rounded)).monospacedDigit()
                            .padding(.trailing,10).frame(height:40)
                            .overlay(alignment:.top) { Rectangle().fill(Color.muted.opacity(0.16)).frame(height:1) }
                    }
                }
            }
        }
    }
}
