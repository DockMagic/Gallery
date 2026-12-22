import DockMagicKit
import SwiftUI

struct SeasonWheel: DockWidget {
    let id = "season-wheel"
    let name = "Season Wheel"
    let symbol = "tree.fill"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var popupSizing: PopupSizing {
        let size = CGSize(width:420,height:420)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewExamples:[String] { ["Southern spring","Winter","Summer"] }
    func tile(_ c: TileContext) -> some View { SeasonWheelTile(c: c) }
    func popup(_ c: PopupContext) -> some View { SeasonWheelPopup(c: c) }
}

func snapshot(_ example:String?,_ now:Date,_ preview:Bool,_ lat:Double) -> Solar {
    guard preview else { return Solar(now,lat) }
    let month = example == "Winter" ? 1 : example == "Summer" ? 7 : 10
    return Solar(Calendar(identifier:.gregorian).date(from:DateComponents(year:2026,month:month,day:21,hour:10))!,example == "Southern spring" ? -38 : 45)
}

struct SeasonWheelTile:View {
    let c:TileContext
    @ObservedObject var setting = Latitude.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let solar = snapshot(c.previewExample,clock.date,c.isPreview,setting.degrees)
            ZStack {
                Ring(solar:solar)
                DMAnimation(c,fps:5) { time in Tree(solar:solar,time:time) }
            }
            .padding(1)
            .brightness(c.isPressed ? -0.18 : c.isHovered ? 0.12 : 0)
            .scaleEffect(c.isPressed ? 0.90:1)
            .overlay {
                if c.isPopupOpen { Circle().strokeBorder(ivory,lineWidth:2) }
            }
            .tileValue(solar.name)
        }
    }
}

struct SeasonWheelPopup:View {
    let c:PopupContext
    @ObservedObject var setting = Latitude.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { clock in
            let solar = snapshot(c.previewExample,clock.date,c.isPreview,setting.degrees)
            let week = solar.week
            let delta = week[7].1-week[0].1
            VStack(spacing:12) {
                HStack(spacing:14) {
                    ZStack {
                        Ring(solar:solar)
                        DMAnimation(c,fps:10) { time in Tree(solar:solar,time:time) }
                    }.frame(width:144,height:144)
                    VStack(alignment:.leading,spacing:6) {
                        Text(solar.name.uppercased()+"  •  TODAY").tracking(1.4)
                            .font(.system(size:11,weight:.bold)).foregroundStyle(Color(paint:0x98502e))
                        Text(solar.countdown).font(.system(size:34,weight:.bold,design:.serif)).monospacedDigit()
                        Text("until the "+solar.event.lowercased()).font(.system(size:16,weight:.semibold,design:.serif))
                        Text("≈ "+solar.local).font(.system(size:12,weight:.medium))
                    }.frame(maxWidth:.infinity,alignment:.leading)
                }
                Text(solar.sentence).font(.system(size:15,design:.serif)).lineSpacing(2)
                    .frame(maxWidth:.infinity,minHeight:40,alignment:.leading)
                VStack(spacing:9) {
                    HStack {
                        Text("Daylight").font(.system(size:18,weight:.bold,design:.serif))
                        Spacer()
                        Text(change(delta)).font(.system(size:12,weight:.semibold))
                    }
                    HStack(spacing:4) {
                        ForEach(0..<8,id:\.self) { i in
                            let m = week[i].1
                            VStack(spacing:5) {
                                Text(week[i].0)
                                ZStack(alignment:.bottom) {
                                    Capsule().fill(ivory.opacity(0.19)).frame(width:13,height:36)
                                    Capsule().fill(Color(paint:0xffc260)).frame(width:13,height:Double(m)/40)
                                }
                                Text(String(format:"%d:%02d",m/60,m%60)).monospacedDigit()
                            }.font(.system(size:11,weight:i == 0 ? .bold:.medium)).frame(maxWidth:.infinity)
                        }
                    }
                }.padding(12).foregroundStyle(ivory).background(Color(paint:0x214d41),in:RoundedRectangle(cornerRadius:15))
                HStack(spacing:10) {
                    Text("Latitude").bold()
                    Text("South")
                    Slider(value:Binding(get:{c.isPreview ? solar.latitude : setting.degrees},set:{setting.set($0.rounded())}),in:-90...90).background(Capsule().fill(bark.opacity(0.5)).frame(height:4)).accessibilityLabel("Latitude")
                    Text("North")
                    Text(solar.latitude == 0 ? "Equator" : "\(Int(abs(solar.latitude)))° "+(solar.latitude < 0 ? "S":"N"))
                        .bold().frame(width:62,height:28).background(bark.opacity(0.09),in:Capsule())
                }.font(.system(size:12))
            }.padding(16).frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(bark).background(Color(paint:0xffefd2))
        }
    }
    func change(_ d:Int)->String {
        if d == 0 { return "Steady over 7 days" }
        let m = abs(d)
        let duration = m < 60 ? "\(m) min" : "\(m/60)h \(m%60) min"
        return duration + (d>0 ? " more":" less") + " in 7 days"
    }
}
