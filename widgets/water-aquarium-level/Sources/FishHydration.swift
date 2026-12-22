import DockMagicKit
import SwiftUI

struct FishHydration: DockWidget {
    let id = "fish-hydration"
    let name = "Fish Hydration"
    let symbol = "fish.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var previewStates: [PreviewState] { [.empty,.loading] }
    var previewExamples: [String] { ["Goal reached"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:370,height:488)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { Aquarium(c:c) }
    func popup(_ c: PopupContext) -> some View { Journal(c:c) }
}

struct Aquarium: View {
    let c: TileContext
    @ObservedObject var model = Reef.shared
    var body: some View {
        TimelineView(.periodic(from:Date.now,by:60)) { tick in content(tick.date) }
    }
    func content(_ now: Date) -> some View {
            let v = c.isPreview ? WaterLog.sample(now,empty:c.previewState == .empty || c.previewState == .loading,full:c.previewExample == "Goal reached") : model.log
            let percent = v.percent(now)
            let h = c.size.height, w = c.size.width
            let tiny = c.tier == .glyph
            let narrow = tiny && w < 43
            let width = narrow ? w-4 : min(w*0.61,max(31,h*0.84))
            let shape = RoundedRectangle(cornerRadius:min(15,h*0.23))
            return HStack(spacing:0) {
                if !narrow {
                DMAnimation(c,fps:12) { t in
                    Tank(progress:Double(percent)/100,fish:v.fish,time:t,splash:model.splash)
                }
                }
                VStack(spacing:0) {
                    Text("\(percent)%").font(roundFont(max(11.5,min(width*0.40,h*0.35)),.heavy))
                        .minimumScaleFactor(0.82).lineLimit(1).frame(maxHeight:.infinity)
                    if !tiny {
                        Image(systemName:"plus").font(roundFont(max(11,h*0.2),.heavy))
                            .frame(width:max(20,width*0.72),height:max(14,h*0.32))
                            .background(reefColor(0xffc546),in:Capsule())
                            .frame(width:width,height:max(20,h*0.4))
                            .tileAction("drink",label:"Add a glass")
                            .padding(.bottom,h<40 ? -2:h*0.045)
                    }
                }.frame(width:width,height:narrow ? 15:nil)
                    .background(cream,in:Capsule())
                    .padding(.trailing,narrow ? 0:2)
            }
            .frame(width:w,height:h).foregroundStyle(ink).background {
                if narrow { Tank(progress:Double(percent)/100,fish:v.fish,time:0,splash:.distantPast) } else { cream }
            }.clipShape(shape)
            .overlay(shape.strokeBorder(c.isPopupOpen ? reefColor(0xff9a31):.white.opacity(c.isHovered ? 1:0.46),lineWidth:c.isHovered || c.isPopupOpen ? 2:1))
            .scaleEffect(c.isPressed ? 0.93:1)
            .tileValue("\(percent)% of today’s goal")
    }
}

struct Journal: View {
    let c: PopupContext
    @ObservedObject var model = Reef.shared
    func binding<T>(_ path: WritableKeyPath<WaterLog,T>,_ v:WaterLog) -> Binding<T> {
        Binding(get:{c.isPreview ? v[keyPath:path] : model.log[keyPath:path]},set:{ value in
            model.log[keyPath:path] = value
            model.save()
        })
    }
    var body: some View {
        TimelineView(.periodic(from:Date.now,by:60)) { tick in content(tick.date) }
    }
    func content(_ now: Date) -> some View {

            let v = c.isPreview ? WaterLog.sample(now,empty:c.previewState == .empty || c.previewState == .loading,full:c.previewExample == "Goal reached") : model.log
            let total = v.total(now)
            let ready = c.isPreview ? c.previewState != .loading : model.ready
            return VStack(spacing:12) {
                HStack {
                    Text("Fish Hydration").font(roundFont(20,.heavy))
                    Spacer()
                    ForEach(0..<4) { i in
                        Button {
                            model.log.fish = i
                            model.save()
                        } label: {
                            Circle().fill(reefColor(paints[i])).frame(width:18,height:18)
                                .frame(width:24,height:24)
                                .overlay(Circle().strokeBorder(i==v.fish ? ink:.clear,lineWidth:2))
                        }.accessibilityLabel(["Orange","Pink","Purple","Gold"][i]+" fish")
                    }
                }
                HStack(spacing:0) {
                    DMAnimation(c,fps:16) { t in
                        Tank(progress:Double(v.percent(now))/100,fish:v.fish,time:t,splash:model.splash)
                    }
                    VStack(spacing:3) {
                        Text(!ready ? "Loading tank" : total >= v.goal ? "Goal reached!" : "Today").foregroundStyle(reefColor(0x006978))
                        Text("\(total) ml").font(roundFont(30,.heavy)).minimumScaleFactor(0.75).lineLimit(1)
                        Text("of \(v.goal) ml").font(roundFont(14,.medium))
                    }.frame(width:154)
                }.frame(height:112).background(.white).clipShape(RoundedRectangle(cornerRadius:18))
                HStack {
                    Button { model.drink() } label: {
                        Label("Add a glass · \(v.glass) ml",systemImage:"plus")
                            .frame(maxWidth:.infinity).frame(height:38).background(reefColor(0xffc546),in:Capsule())
                    }.disabled(total+v.glass > 99999)
                    Button { model.drink(true) } label: {
                        Label("Undo",systemImage:"arrow.uturn.backward").frame(width:82,height:38)
                    }.disabled(total==0)
                }
                chart(v,now)
                HStack {
                    setting("Daily goal",binding(\.goal,v),100...10000,100)
                    Spacer()
                    setting("Glass size",binding(\.glass,v),25...1000,25)
                }
                HStack {
                    Toggle("Every 3 hours",isOn:binding(\.reminders,v)).toggleStyle(.switch).tint(reefColor(0x008477)).controlSize(.small)
                    Spacer()
                    hour(binding(\.start,v),0...v.end)
                    Text("to")
                    hour(binding(\.end,v),v.start...23)
                }
                if model.error != "" {
                    Button(model.error) {
                        if ready { model.save() } else { Task { await model.load() } }
                    }
                } else {
                    Text(v.reminders ? "Daily reminders within these hours" : "Reminders are off").font(roundFont(12,.medium))
                }
            }.buttonStyle(.plain).font(roundFont(14)).foregroundStyle(ink)
            .disabled(!ready && model.error.isEmpty)
            .padding(16).frame(maxWidth:.infinity,maxHeight:.infinity).background(cream)
            .environment(\.colorScheme,.light)
    }
    func chart(_ v:WaterLog,_ now:Date) -> some View {
                VStack(alignment:.leading,spacing:6) {
                    Text("Last 7 days · ml").font(roundFont(14))
                    HStack(spacing:3) {
                        ForEach(WaterLog.week(now),id:\.self) { day in
                            let n = v.total(day)
                            VStack(spacing:3) {
                                Text("\(n)").font(roundFont(11))
                                ZStack(alignment:.bottom) {
                                    Capsule().fill(reefColor(0xe2f3f4))
                                    Capsule().fill(n>=v.goal ? reefColor(0xff993b):reefColor(0x00b5be))
                                        .frame(height:32*Double(v.percent(day))/100)
                                }.frame(width:16,height:32)
                                Text(["Sun","Mon","Tue","Wed","Thu","Fri","Sat"][WaterLog.calendar.component(.weekday,from:day)-1]).font(roundFont(12))
                            }.frame(maxWidth:.infinity)
                        }
                    }
                }.padding(12).background(.white,in:RoundedRectangle(cornerRadius:16))
    }
    func setting(_ name:String,_ value:Binding<Int>,_ range:ClosedRange<Int>,_ step:Int) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(name).font(roundFont(13))
            HStack(spacing:0) {
                Button { value.wrappedValue -= step } label: { Image(systemName:"minus").frame(width:32,height:30) }.disabled(value.wrappedValue<=range.lowerBound)
                Text("\(value.wrappedValue) ml").frame(width:90)
                Button { value.wrappedValue += step } label: { Image(systemName:"plus").frame(width:32,height:30) }.disabled(value.wrappedValue>=range.upperBound)
            }.background(.white,in:Capsule())
        }
    }
    func hour(_ value:Binding<Int>,_ range:ClosedRange<Int>) -> some View {
        Picker("Hour",selection:value) {
            ForEach(Array(range),id:\.self) { i in Text(String(format:"%02d:00",i)).tag(i) }
        }.labelsHidden().frame(width:72,height:26).background(.white,in:Capsule())
    }
}
