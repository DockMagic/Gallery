import SwiftUI
import DockMagicKit

struct JuicePopup: View {
    let c:PopupContext
    @Environment(\.accessibilityReduceMotion) private var reduced
    @ObservedObject var meter = Meter.shared
    var body:some View {
        let r = c.isPreview ? Reading.sample(c.previewState,c.previewExample) : meter.reading
        let accent = r.colours[0]
        VStack(alignment:.leading,spacing:14) {
            HStack {
                VStack(alignment:.leading,spacing:3) {
                    Text("Juice Glass").font(.system(size:17,weight:.bold)).foregroundStyle(accent)
                    if let n = r.level {
                        Text("\(n)%").font(.system(size:48,weight:.black,design:.rounded))
                    } else {
                        Text(r.message == "Checking battery" ? "One moment" : "No reading").font(.title.bold()).frame(height:55)
                    }
                    Label(r.status,systemImage:r.charging ? "bolt.fill" : r.plugged == true && r.level != nil ? "powerplug.fill" : "battery.50")
                        .font(.system(size:14,weight:.semibold))
                }
                Spacer()
                ZStack {
                    Circle().fill(accent.opacity(0.13)).frame(width:104,height:104)
                    Group {
                        if r.level != nil && !reduced {
                            DMAnimation(c,fps:r.charging ? 12 : 2) { time in Drink(r:r,phase:time,hero:true) }
                        } else { Drink(r:r,hero:true) }
                    }.frame(width:88,height:112).rotationEffect(.degrees(6))
                    ZStack {
                        Circle().fill(Color(hex:0xffae22))
                        Circle().fill(cream).padding(3)
                        ForEach(0..<8,id:\.self) { i in
                            Circle().trim(from:0.01,to:0.115).stroke(Color(hex:0xff9422),lineWidth:13).padding(12)
                                .rotationEffect(.degrees(Double(i)*45))
                        }
                    }.frame(width:44,height:44).offset(x:31,y:34)
                }.padding(.trailing,6)
            }.frame(height:112)
            History(points:r.journal.points,accent:accent)
            VStack(alignment:.leading,spacing:8) {
                Text("Flavour").font(.headline)
                HStack(spacing:6) {
                    ForEach(Flavour.allCases,id:\.self) { f in
                        let selected = f == r.journal.flavour
                        Button {
                            meter.reading.journal.flavour = f
                            meter.save()
                        } label: {
                            VStack(spacing:4) {
                                Circle().fill(LinearGradient(colors:f.pair,startPoint:.topLeading,endPoint:.bottomTrailing)).frame(width:20,height:20)
                                    .overlay { if selected { Image(systemName:"checkmark").font(.system(size:11,weight:.black)).foregroundStyle(ink) } }
                                Text(f.rawValue).font(.system(size:12,weight:.semibold))
                            }.frame(maxWidth:.infinity).frame(height:56)
                            .background(selected ? f.pair[0].opacity(0.16) : Color.white.opacity(0.06),in:RoundedRectangle(cornerRadius:12))
                            .overlay(RoundedRectangle(cornerRadius:12).stroke(selected ? f.pair[0] : .clear,lineWidth:1.5))
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Label(r.alertError ? "Notifications unavailable" : "Low battery reminder",systemImage:"bell.fill").font(.system(size:13,weight:.semibold))
                Spacer()
                Picker("Reminder",selection:Binding(get:{ r.journal.reminder },set:{ n in
                    meter.reading.alertError = false
                    meter.reading.journal.reminder = n
                    meter.reading.journal.warned = false
                    meter.save()
                })) {
                    Text("Off").tag(0)
                    ForEach([5,10,15,20,25,30],id:\.self) { Text("\($0)%").tag($0) }
                }.labelsHidden().frame(width:78)
            }.frame(height:32)
        }
        .disabled(!c.isPreview && !meter.ready)
        .foregroundStyle(cream).padding(18)
        .frame(width:c.size.width,height:c.size.height)
        .background(LinearGradient(colors:[Color(hex:0x4b2844),ink,Color(hex:0x19172a)],startPoint:.topTrailing,endPoint:.bottomLeading))
        .environment(\.colorScheme,.dark)
    }
}

struct History:View {
    let points:[PointSample]
    let accent:Color
    var body:some View {
        VStack(spacing:8) {
            HStack {
                Text("Today").font(.headline)
                Spacer()
                if let low = points.map(\.level).min(), let high = points.map(\.level).max() {
                    Text("Low \(low)%    High \(high)%").font(.system(size:12,weight:.medium))
                }
            }
            if let first = points.first,let last = points.last {
                Canvas { g,size in
                    let span = max(1,last.date.timeIntervalSince(first.date))
                    var path = Path()
                    var previous:Date?
                    for item in points {
                        let x = 4+(size.width-8)*item.date.timeIntervalSince(first.date)/span
                        let y = 4+(size.height-8)*(1-Double(item.level)/100)
                        let p = CGPoint(x:x,y:y)
                        if let previous,item.date.timeIntervalSince(previous)<900 { path.addLine(to:p) }
                        else { path.move(to:p) }
                        previous = item.date
                        let radius:Double = item.date == last.date ? 3.5 : 1.5
                        g.fill(Path(ellipseIn:CGRect(x:x-radius,y:y-radius,width:radius*2,height:radius*2)),with:.color(accent))
                    }
                    g.stroke(path,with:.color(accent),lineWidth:2.5)
                }
                HStack {
                    Text(first.date,format:.dateTime.hour(.twoDigits(amPM:.omitted)).minute())
                    Spacer()
                    if points.count == 1 { Text("First reading") }
                    else { Text(last.date,format:.dateTime.hour(.twoDigits(amPM:.omitted)).minute()) }
                }.font(.system(size:11,weight:.medium)).foregroundStyle(cream.opacity(0.8))
            } else {
                Label("Waiting for today’s first reading",systemImage:"chart.xyaxis.line").frame(maxHeight:.infinity)
            }
        }.padding(12).frame(height:108).background(.white.opacity(0.07),in:RoundedRectangle(cornerRadius:15))
    }
}
