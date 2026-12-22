import DockMagicKit
import SwiftUI

struct WakingSun: DockWidget {
    let id = "waking-sun"
    let name = "Waking Sun"
    let symbol = "sun.max"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:384,height:468)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples: [String] { ["Morning","Evening","Night","Schedule"] }
    func tile(_ c: TileContext) -> some View { SunTile(c:c) }
    func popup(_ c: PopupContext) -> some View { SunPopup(c:c) }
}

struct SunTile: View {
    let c: TileContext
    @ObservedObject var store = SunStore.shared
    var body: some View {
        TimelineView(.everyMinute) { tick in
            let d = Day.show(c.isPreview ? .sample : store.plan,tick.date,c.isPreview,c.previewExample)
            let m = d.night ? d.untilWake : d.left
            let value = d.invalid ? "Set" : (m < 60 ? "\(m)m" : "\(m/60)h")
            let h = c.size.height
            let shape = RoundedRectangle(cornerRadius:h*0.21,style:.continuous)
            ZStack {
                Sky(day:d)
                Text(c.size.width >= 74 && !d.invalid ? duration(m) : value)
                    .font(.system(size:max(10,min(h*0.29,c.size.width*0.21)),weight:.bold,design:.rounded)).monospacedDigit()
                    .foregroundStyle(d.night ? .white : ink(0x17192d))
                    .minimumScaleFactor(0.78).padding(.horizontal,4).offset(y:h*(h < 28 ? 0.27 : 0.30))
            }
            .frame(width:c.size.width,height:h)
            .clipShape(shape)
            .brightness(c.isPressed ? -0.12 : c.isHovered ? 0.08 : 0)
            .overlay(shape.strokeBorder(.white.opacity(c.isPopupOpen ? 1 : c.isHovered ? 0.8 : 0.2),lineWidth:c.isPopupOpen ? 2.5 : 1))
            .scaleEffect(c.isPressed ? 0.92 : 1)
            .tileValue(d.invalid ? "Check schedule" : duration(m) + (d.night ? " until wake-up" : " left"))
        }
    }
}

struct TimeControl: View {
    @Binding var time: Int
    var body: some View {
        DatePicker("",selection:Binding(get:{
            Date(timeIntervalSince1970:Double(time*60))
        },set:{ date in
            time = (Int(date.timeIntervalSince1970/60)%1440+1440)%1440
        }),displayedComponents:.hourAndMinute)
        .labelsHidden().environment(\.timeZone,TimeZone(secondsFromGMT:0)!)
        .environment(\.locale,Locale(identifier:"en_GB")).fixedSize()
    }
}

struct SunPopup: View {
    let c: PopupContext
    @ObservedObject var store = SunStore.shared
    @State var editing = false
    var plan: Plan { c.isPreview ? .sample : store.plan }
    var body: some View {
        VStack(spacing:0) {
            HStack {
                Text("Waking Sun").font(.system(size:18,weight:.semibold))
                Spacer()
                Button(editing || c.previewExample == "Schedule" ? "Done" : "Edit schedule") { editing.toggle() }
                    .disabled(!store.ready && !c.isPreview)
            }.padding(16)
            if !store.error.isEmpty && !c.isPreview {
                HStack {
                    Text(store.error)
                    Button("Retry") { if store.ready { store.save() } else { store.load() } }
                }
            }
            if editing || c.previewExample == "Schedule" { editor }
            else {
                TimelineView(.everyMinute) { tick in
                    let d = Day.show(plan,tick.date,c.isPreview,c.previewExample)
                    if d.invalid {
                        Text("Choose different wake and stop times in Edit schedule.").padding()
                    } else { overview(d) }
                }
            }
            Spacer(minLength:0)
        }
        .frame(maxWidth:.infinity,maxHeight:.infinity).foregroundStyle(ink(0xf8f6ff)).background(ink(0x191a29)).preferredColorScheme(.dark)
    }

    func stat(_ label:String,_ value:String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(label).font(.system(size:12)).foregroundStyle(ink(0xc1c1da))
            Text(value).font(.system(size:20,weight:.semibold,design:.rounded)).monospacedDigit()
        }.frame(maxWidth:.infinity,alignment:.leading)
    }
    func overview(_ d:Day) -> some View {
        VStack(spacing:0) {
            Sky(day:d,large:true).frame(height:186)
                .overlay(alignment:.bottom) {
                    HStack {
                        Text(clock(d.night ? plan.stop : plan.wake))
                        Spacer()
                        Text(d.night ? "REST" : "WAKING DAY").tracking(1)
                        Spacer()
                        Text(clock(d.night ? plan.wake : plan.stop))
                    }.font(.system(size:11,weight:.semibold)).monospacedDigit()
                    .foregroundStyle(d.night ? Color.white : ink(0x25223a))
                    .padding(.horizontal,18).padding(.bottom,7)
                }
            HStack(spacing:8) {
                stat(d.night ? "Until wake-up" : "Time left",duration(d.night ? d.untilWake : d.left))
                stat(d.night ? "Next work" : "Work left",duration(d.work))
                stat(d.night ? "Next free time" : "Free time left",duration(d.free))
            }.padding(16)
            Divider()
            HStack {
                Text(d.night ? "Next waking day" : "Moments").font(.headline)
                Spacer()
                Button("Add moment",systemImage:"plus"){ add() }.buttonStyle(.plain)
                    .foregroundStyle(ink(0xffcea2)).disabled(!store.ready && !c.isPreview)
            }.padding(.horizontal,16).padding(.vertical,10)
            ScrollView {
                if d.marks.isEmpty { Text("Add a moment within waking hours.").foregroundStyle(.secondary) }
                ForEach(d.marks.indices,id:\.self) { i in
                    let m = d.marks[i]
                    HStack {
                        Text("\(i+1)").font(.system(size:11,weight:.bold))
                            .frame(width:18,height:18).background(ink(0x41415b),in:Circle())
                        Text(m.0).lineLimit(1)
                        Spacer()
                        Text(clock(m.1)).monospacedDigit()
                    }.padding(.horizontal,16).frame(height:25)
                    .opacity(!d.night && m.2 < d.fraction ? 0.65 : 1)
                }
            }
        }
    }
    func add() {
        store.plan.moments.insert(Moment(minute:(plan.wake + ((plan.stop-plan.wake+1440)%1440)/2)%1440),at:0)
        editing = true
    }
    func range(_ label:String,_ a:Binding<Int>,_ b:Binding<Int>) -> some View {
        HStack {
            Text(label)
            Spacer()
            TimeControl(time:a)
            Text("to")
            TimeControl(time:b)
        }.frame(height:30)
    }
    var editor: some View {
        VStack(alignment:.leading,spacing:10) {
            range("Wake to stop",$store.plan.wake,$store.plan.stop)
            range("Work",$store.plan.start,$store.plan.finish)
            range("Lunch break",$store.plan.lunch,$store.plan.resume)
            Text(plan.wake == plan.stop ? "Wake and stop must differ." : "Earlier end times cross midnight. Match both times to turn off work or lunch. Lunch counts as free time.")
                .font(.system(size:12)).foregroundStyle(.secondary).fixedSize(horizontal:false,vertical:true)
            Divider()
            HStack {
                Text("Daily moments").font(.headline)
                Spacer()
                Button("Add moment",systemImage:"plus"){ add() }
            }
            ScrollView {
                ForEach(c.isPreview ? Binding.constant(Plan.sample.moments) : $store.plan.moments) { $item in
                    HStack {
                        TextField("Moment name",text:$item.name)
                        TimeControl(time:$item.minute)
                        let id = item.id
                        Button { store.plan.moments.removeAll { $0.id == id } } label: {
                            Image(systemName:"minus.circle").frame(width:22,height:22)
                        }.buttonStyle(.plain).accessibilityLabel("Remove moment")
                    }
                }
            }
            Text("Only named moments within waking hours appear.").font(.caption).foregroundStyle(.secondary)
        }.padding(.horizontal,16).padding(.bottom,16)
    }
}
