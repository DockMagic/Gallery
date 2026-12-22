import DockMagicKit
import SwiftUI

struct DayCandle: DockWidget {
    let id = "day-candle"
    let name = "Day Candle"
    let symbol = "flame.fill"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var previewStates:[PreviewState] { [.empty,.loading] }
    var previewExamples:[String] { ["Moonlight","Wake"] }
    var popupSizing: PopupSizing {
        let s = CGSize(width:464,height:422)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c: TileContext) -> some View { DayCandleTile(c: c) }
    func popup(_ c: PopupContext) -> some View { DayCandlePopup(c: c) }
}

struct DayCandleTile:View {
    let c:TileContext
    @ObservedObject var store = Store.shared
    var body:some View {
        TimelineView(.periodic(from:Calendar.current.dateInterval(of:.minute,for:.now)?.start ?? .now,by:60)) { tick in
            let b = Burn(c.isPreview ? Plan() : store.plan,c.isPreview ? (c.previewExample == "Wake" ? Burn.preview(false).addingTimeInterval(-15300) : Burn.preview(c.previewExample == "Moonlight")) : tick.date)
            let w = c.size.width, h = c.size.height
            let small = w < 49
            let art = min(w*0.34,h*0.56)
            let shape = RoundedRectangle(cornerRadius:min(h,w)*0.21,style:.continuous)
            HStack(spacing:0) {
                if !small {
                    DMAnimation(c,fps:8) { t in Painting(b:b,t:t) }
                        .frame(width:art,height:h*0.93)
                }
                VStack(spacing:0) {
                    Text(b.percent).font(.system(size:small ? 12 : max(13,min(h*0.46,w*0.255)),weight:.bold,design:w < 55 ? .rounded : .serif)).monospacedDigit().fontWidth(w < 55 ? .condensed : .standard)
                        .minimumScaleFactor(0.61).lineLimit(1)
                    if h >= 49 && w >= 78 {
                        Text(b.lit ? "day left" : "asleep").font(.system(size:min(14,max(10,h*0.17)),weight:.medium)).foregroundStyle(gold)
                    }
                }.frame(maxWidth:.infinity)
            }
            .foregroundStyle(ivory).padding(.horizontal,small ? 3 : 4)
            .frame(width:w,height:h)
            .background(LinearGradient(colors:[b.lit ? pigment(0x50230e) : pigment(0x253048),dark],startPoint:.leading,endPoint:.trailing))
            .brightness(c.isPressed ? -0.15 : c.isHovered ? 0.1 : 0)
            .clipShape(shape)
            .overlay(shape.strokeBorder(gold.opacity(c.isPopupOpen ? 1 : 0.32),lineWidth:c.isPopupOpen ? 2 : 1))
            .tileValue(b.percent+" of day left")
        }
    }
}

struct ClockField:View {
    @Binding var minute:Int
    let label:String
    var body:some View {
        DatePicker(label,selection:Binding(get:{
            Burn.time(minute,on:Date(timeIntervalSince1970:1704888000),.current)
        },set:{ date in
            minute = Calendar.current.component(.hour,from:date)*60+Calendar.current.component(.minute,from:date)
        }),displayedComponents:.hourAndMinute).labelsHidden().datePickerStyle(.field)
    }
}

struct DayCandlePopup:View {
    let c:PopupContext
    @ObservedObject var store = Store.shared
    func schedule(_ name:String,_ hours:Binding<Hours>,_ active:Bool) -> some View {
        HStack {
            Image(systemName:active ? "sun.max.fill" : "sun.max").foregroundStyle(gold).frame(width:22)
            Text(name).font(.system(size:15,weight:.medium,design:.serif))
            Spacer()
            Text("Wake").foregroundStyle(gold)
            ClockField(minute:hours.wake,label:name+" wake time")
            Spacer()
            Text("Bed").foregroundStyle(gold)
            ClockField(minute:hours.bed,label:name+" bedtime")
        }
    }
    var body:some View {
        TimelineView(.periodic(from:Calendar.current.dateInterval(of:.minute,for:.now)?.start ?? .now,by:60)) { tick in
            let loading = c.isPreview ? c.previewState == .loading : !store.ready
            let plan:Binding<Plan> = c.isPreview ? .constant(.sample(c.previewState == .empty || loading,c.previewExample == "Wake")) : $store.plan
            let b = Burn(plan.wrappedValue,c.isPreview ? (c.previewExample == "Wake" ? Burn.preview(false).addingTimeInterval(-15300) : Burn.preview(c.previewExample == "Moonlight")) : tick.date)
            VStack(spacing:14) {
                HStack(spacing:18) {
                    DMAnimation(c,fps:10) { t in
                        Painting(b:b,t:t,marks:plan.wrappedValue.marks,large:true)
                    }
                    .frame(width:148,height:272)
                    .background(LinearGradient(stops:[.init(color:pigment(0x110e0c),location:0),.init(color:b.lit ? pigment(0x411b10) : pigment(0x171925),location:0.84),.init(color:pigment(0x63331b),location:0.841),.init(color:dark,location:1)],startPoint:.top,endPoint:.bottom))
                    .clipShape(RoundedRectangle(cornerRadius:12))
                    .overlay(RoundedRectangle(cornerRadius:12).strokeBorder(gold.opacity(0.35)))
                    VStack(alignment:.leading,spacing:4) {
                        Text("DAY CANDLE").tracking(2.5).font(.system(size:12,weight:.semibold)).foregroundStyle(gold)
                        HStack(alignment:.firstTextBaseline) {
                            Text(b.percent).font(.system(size:42,weight:.medium,design:.serif))
                            Text("of day left").font(.system(size:16,design:.serif))
                        }
                        Text(b.remaining(b.lit ? b.end : b.start)+(b.lit ? " until bedtime" : " until wake time")).foregroundStyle(gold)
                        Divider().padding(.vertical,4)
                        HStack {
                            Text("Wax marks").font(.system(size:17,weight:.semibold,design:.serif))
                            Spacer()
                            if plan.wrappedValue.marks.count < 4 && !loading {
                                Button("Add mark",systemImage:"plus") {
                                    let fraction = [0.5,0.75,0.25,0.875][plan.wrappedValue.marks.count]
                                    let midpoint = b.start.addingTimeInterval(b.end.timeIntervalSince(b.start)*fraction)
                                    let m = b.cal.component(.hour,from:midpoint)*60+b.cal.component(.minute,from:midpoint)
                                    plan.wrappedValue.marks.append(Mark(minute:m))
                                }.buttonStyle(.borderedProminent).tint(pigment(0x92451c))
                            }
                        }.frame(height:26)
                        if loading || plan.wrappedValue.marks.isEmpty {
                            Spacer()
                            Text(loading ? (store.failed ? "Schedule unavailable" : "Reading your schedule") : "Add a time for lunch, a school run or another daily ritual.").foregroundStyle(ivory.opacity(0.8)).lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                            Spacer()
                        } else {
                            ForEach(plan.marks) { $mark in
                                HStack(spacing:5) {
                                    VStack(alignment:.leading,spacing:0) {
                                        TextField("Mark name",text:$mark.name).textFieldStyle(.plain).lineLimit(1)
                                        Text(b.mark(mark.minute).map { b.remaining($0) } ?? "Outside day").font(.system(size:11)).foregroundStyle(gold)
                                    }
                                    ClockField(minute:$mark.minute,label:"Mark time")
                                    Button { let id = mark.id; plan.wrappedValue.marks.removeAll{$0.id == id} } label:{
                                        Image(systemName:"minus.circle").frame(width:22,height:24)
                                    }.buttonStyle(.plain).accessibilityLabel("Remove mark")
                                }.frame(height:28)
                            }
                            Spacer(minLength:0)
                        }
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }.frame(height:272)
                Divider()
                schedule("Weekdays",plan.weekdays,!b.weekend)
                schedule("Weekend",plan.weekend,b.weekend)
            }
            .disabled(loading)
            .padding(16).frame(width:c.size.width,height:c.size.height)
            .background(LinearGradient(colors:[pigment(0x301c15),dark],startPoint:.topLeading,endPoint:.bottomTrailing))
            .overlay {
                if store.failed && !c.isPreview {
                    Button(store.ready ? "Retry saving" : "Retry loading") {
                        if store.ready { store.save() } else { Task { await store.load() } }
                    }.padding().background(dark)
                }
            }
            .font(.system(size:13)).foregroundStyle(ivory).environment(\.locale,Locale(identifier:"en_GB")).environment(\.colorScheme,.dark)
        }
    }
}
