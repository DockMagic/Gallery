import SwiftUI
import DockMagicKit

func typewriter(_ size:CGFloat,_ weight:Font.Weight = .bold) -> Font {
    .system(size:size,weight:weight,design:.monospaced)
}

struct BoardPopup:View {
    let c:PopupContext
    @ObservedObject private var model = BoardModel.shared
    @Environment(\.accessibilityReduceMotion) var reduced
    var body:some View {
        TimelineView(.periodic(from:.now,by:1)) { tick in
            let r = Reading(model,at:tick.date,preview:c.isPreview,state:c.previewState,example:c.previewExample)
            let list = r.schedule.upcoming(r.now)
            VStack(spacing:11) {
                HStack(spacing:10) {
                    Screw()
                    HStack(spacing:3) {
                        ForEach(0..<3) { i in
                            Rectangle().fill([vermilion,amber,ivory][i]).frame(width:5,height:15)
                                .transformEffect(.init(a:1,b:0,c:-0.3,d:1,tx:2,ty:0))
                        }
                    }
                    Text("LIFTOFF BOARD").font(typewriter(17,.heavy)).tracking(1.6)
                    Spacer()
                    Button { model.pin(nil) } label:{
                        HStack(spacing:5) {
                            Lamp(color:r.pinned ? amber : signal)
                            Text(r.pinned ? "UNPIN" : "AUTO").font(typewriter(11))
                        }.frame(width:68,height:23).background(ink,in:RoundedRectangle(cornerRadius:5))
                    }.buttonStyle(.plain).disabled(!r.pinned).help(r.pinned ? "Return to next launch" : "Tracking the next timed launch")
                    Screw()
                }.foregroundStyle(ivory)
                instrument(r)
                VStack(spacing:0) {
                    HStack(spacing:6) {
                        Text("UPCOMING").tracking(1.3)
                        Text(String(format:"%02d",list.count)).foregroundStyle(Color(0x995022))
                        Spacer()
                        Button { model.zone() } label:{
                            HStack(spacing:3) {
                                Image(systemName:"clock")
                                Text(r.choices.utc ? "UTC" : "LOCAL")
                                Image(systemName:"arrow.left.arrow.right").font(.system(size:9))
                            }.frame(height:24).padding(.horizontal,7)
                                .overlay(RoundedRectangle(cornerRadius:4).stroke(ink.opacity(0.5)))
                        }.buttonStyle(.plain).help("Switch between local time and UTC")
                    }.font(typewriter(12)).padding(.horizontal,14).frame(height:38)
                        .background(Color(0xe4d6b6))
                    Rectangle().fill(ink.opacity(0.45)).frame(height:1)
                    if list.isEmpty {
                        VStack(spacing:10) {
                            Image(systemName:r.loading ? "antenna.radiowaves.left.and.right" : "calendar")
                                .font(.system(size:24))
                            Text(r.loading ? "Reading launch schedule" : r.schedule.error ?? "No upcoming launches").font(typewriter(15))
                            Text(r.loading ? "Waiting for flight data." : r.schedule.error == nil ? "The next update will check for new flights." : "Check network access. Updates are limited to once an hour.")
                                .multilineTextAlignment(.center).font(.system(size:13))
                        }.padding(18).frame(maxWidth:.infinity,maxHeight:.infinity)
                    } else {
                        ScrollView {
                            LazyVStack(spacing:0) {
                                ForEach(list) { f in
                                    FlightRow(f:f,utc:r.choices.utc,onTile:r.target == f,pinned:r.choices.pin == f.id,
                                              alerted:r.choices.alerts[f.id].map { $0 > r.now } ?? false,
                                              canAlert:f.alertDate(r.now) != nil, busy:model.busy || r.loading,
                                              pin:{ model.pin(f) }, remind:{ Task { await model.toggle(f) } })
                                    Rectangle().fill(ink.opacity(0.25)).frame(height:1).padding(.horizontal,14)
                                }
                            }
                        }
                    }
                }.foregroundStyle(ink).background(Color(0xf8efd7))
                    .clipShape(RoundedRectangle(cornerRadius:7))
                    .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(.black.opacity(0.45),lineWidth:1.5))
                if let notice = model.notice {
                    Button { model.notice = nil } label:{
                        HStack {
                            Text(notice)
                            Image(systemName:"xmark.circle")
                        }.font(.system(size:12,weight:.medium)).foregroundStyle(ivory)
                    }.buttonStyle(.plain)
                }
                HStack(spacing:6) {
                    Lamp(color:r.loading || r.stale || r.schedule.error != nil ? amber : signal)
                    Text(r.loading ? "Updating" : r.schedule.updated == nil ? "No signal" :
                        (r.stale ? "Cached · " : "Updated · ") + r.schedule.age(r.now))
                    Spacer()
                    Text("Scheduled times may shift")
                }.font(typewriter(11,.medium)).foregroundStyle(ivory).padding(.horizontal,3)
            }
            .padding(15).frame(width:c.size.width,height:c.size.height)
            .background(enamel).environment(\.locale,Locale(identifier:"en_US"))
        }
    }

    func instrument(_ r:Reading) -> some View {
        let h = min(46,c.size.width*0.091)
        let count = r.count ?? Countdown(0)
        let nums = [count.days,count.hours,count.minutes,count.remainder]
        let flapH = h * min(1, 8 / CGFloat(6 + max(2,String(count.days).count)))
        return HStack(spacing:12) {
            Group {
                if !c.isPreview && !reduced && (r.vent || r.lift != nil) {
                    DMAnimation(c,fps:r.vent ? 8 : 20) { phase in
                        PadScene(phase:phase,steam:r.vent,lift:r.lift == nil ? nil : Date().timeIntervalSince(r.target?.net ?? Date()))
                    }
                } else { PadScene(phase:0.7,steam:r.vent,lift:r.lift) }
            }.frame(width:h*2.17,height:h*2.86)
                .clipShape(RoundedRectangle(cornerRadius:5))
            VStack(alignment:.leading,spacing:7) {
                HStack(spacing:6) {
                    Lamp(color:r.light)
                    Text(r.target == nil ? "PAD" : r.pinned ? "PINNED" : "NEXT").foregroundStyle(r.light)
                    Text(r.target?.rocket.uppercased() ?? "STANDBY").lineLimit(1).minimumScaleFactor(0.72)
                    if let target = r.target {
                        Text(target.label).font(typewriter(11)).foregroundStyle(r.light).fixedSize()
                    }
                }.font(typewriter(13)).foregroundStyle(ivory)
                if r.count != nil {
                    HStack(alignment:.top,spacing:flapH*0.205) {
                        Text("T−").font(typewriter(flapH*0.6)).foregroundStyle(amber).frame(height:flapH)
                        ForEach(0..<4,id:\.self) { i in
                            VStack(spacing:4) {
                                Digits(text:Countdown.pair(nums[i]),h:flapH)
                                Text(["DAYS","HRS","MIN","SEC"][i]).font(typewriter(10)).tracking(1.4).foregroundStyle(Color(0xb6c8bb))
                            }
                        }
                    }
                } else {
                    Text(r.target == nil ? r.offline : "TIME PENDING").font(typewriter(20)).foregroundStyle(amber).frame(height:h)
                }
            }.frame(maxWidth:.infinity,alignment:.leading)
        }.padding(8).background(Color(0x0e1719),in:RoundedRectangle(cornerRadius:9))
            .overlay(RoundedRectangle(cornerRadius:9).strokeBorder(.black,lineWidth:1.5))
            .shadow(color:.white.opacity(0.25),radius:0,y:1)
    }
}

struct FlightRow:View {
    let f:Flight
    let utc,onTile,pinned,alerted,canAlert,busy:Bool
    let pin,remind:()->Void
    var body:some View {
        HStack(alignment:.top,spacing:10) {
            VStack(alignment:.leading,spacing:5) {
                HStack(alignment:.firstTextBaseline,spacing:7) {
                    Text(f.rocket).font(.system(size:16,weight:.bold))
                    HStack(spacing:4) {
                        Lamp(color:f.firm && f.timed ? signal : amber)
                        Text(f.label).font(typewriter(11)).foregroundStyle(ivory)
                    }.padding(.horizontal,6).padding(.vertical,3).background(ink,in:RoundedRectangle(cornerRadius:4))
                }
                Text(f.stamp(utc:utc).uppercased()).font(typewriter(12)).foregroundStyle(Color(0x98421d))
                Text(f.site).font(.system(size:13,weight:.semibold))
                Text(f.brief).font(.system(size:13)).foregroundStyle(Color(0x45504b)).lineSpacing(1)
            }.fixedSize(horizontal:false,vertical:true).frame(maxWidth:.infinity,alignment:.leading)
            VStack(spacing:7) {
                switchButton(pinned,"pin.fill",pinned ? "Pinned" : "Pin",pin)
                    .accessibilityLabel(pinned ? "Unpin \(f.rocket)" : "Pin \(f.rocket)")
                switchButton(alerted,"bell.fill","10 min",remind)
                    .disabled(busy || (!alerted && !canAlert))
                    .opacity(alerted || canAlert ? 1 : 0.46)
                    .accessibilityLabel(alerted ? "Cancel reminder" : "Remind me ten minutes before launch")
                    .help(alerted ? "Cancel reminder" : canAlert ? "Remind me ten minutes before launch" : "Available for timed launches more than 10 minutes and up to 30 days away")
            }.padding(.top,2)
        }.padding(.horizontal,15).padding(.vertical,12)
            .background(onTile ? Color(0xffe2a2).opacity(0.48) : .clear)
            .overlay(alignment:.leading) { if onTile { Rectangle().fill(vermilion).frame(width:4) } }
    }
    func switchButton(_ active:Bool,_ icon:String,_ text:String,_ action:@escaping ()->Void) -> some View {
        Button(action:action) {
            HStack(spacing:4) {
                Image(systemName:icon).font(.system(size:11))
                Text(text).font(typewriter(11))
                Spacer(minLength:1)
                Lamp(color:active ? signal : Color(0x606760),size:8)
            }.padding(.horizontal,7).frame(width:89,height:27)
                .foregroundStyle(active ? ivory : ink)
                .background(active ? ink : Color(0xe8dbbd),in:RoundedRectangle(cornerRadius:5))
                .overlay(RoundedRectangle(cornerRadius:5).strokeBorder(ink.opacity(0.4)))
                .shadow(color:.white.opacity(0.85),radius:0,y:1)
        }.buttonStyle(.plain).accessibilityValue(active ? "On" : "Off")
    }
}
