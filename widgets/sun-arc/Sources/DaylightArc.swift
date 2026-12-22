import DockMagicKit
import SwiftUI

struct DaylightArc: DockWidget {
    let id="daylight-arc", name="Daylight Arc", symbol="sun.horizon"
    var previewStates:[PreviewState] { [.loading] }
    var previewExamples:[String] { ["Night","Coordinates"] }
    var tileWidth:TileWidth { .extraWide }
    var tileChrome:TileChrome { .fullBleed }
    var handlesGlyphTier:Bool { true }
    var popupSizing:PopupSizing {
        let s=CGSize(width:486,height:586)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { Negative(c:c) }
    func popup(_ c:PopupContext)->some View { Sheet(c:c) }
}

struct Settings:Codable {
    var place=Place.cities[0]
    var latitude="",longitude="", draftZone:String?
    var alarm:Date?
    var label=""
}
@MainActor final class Roll:ObservableObject {
    static let shared=Roll()
    @Published var data=Settings() { didSet { if ready { save() } } }
    @Published var ready=false
    @Published var message=""
    @Published var busy=false
    private var pending:Task<Void,Never>?
    init(){
        Task {
            do {
                if let raw=try await DM.storageGet("daylight"),let bytes=raw.data(using:.utf8) {
                    data=try JSONDecoder().decode(Settings.self,from:bytes)
                }
            } catch {message="Could not read saved settings."}
            ready=true
        }
    }
    private var season:(place:Place,day:Date,next:Date?)?
    func countdown(_ day:SolarDay,_ p:Place,_ now:Date)->Int? {
        if let n=day.minutes(p,now) {return n}
        if season?.place != p || season?.day != day.start {
            season=(p,day.start,day.nextSeason(p))
        }
        return season?.next.map{Int(ceil($0.timeIntervalSince(now)/60))}
    }
    func save(){
        let previous=pending, snapshot=data
        pending=Task {
            await previous?.value
            do {try await DM.storageSet("daylight",String(decoding:try JSONEncoder().encode(snapshot),as:UTF8.self))}
            catch {message="Settings could not be saved."}
        }
    }
    func remind(_ event:Date?,_ p:Place){
        busy=true
        Task {
            defer {busy=false}
            do {
                if let event {
                    let fire=event.addingTimeInterval(-900)
                    let label=p.name+" · "+p.stamp(event.addingTimeInterval(30),"MMM d, HH:mm")
                    try await DM.scheduleNotification(id:"daylight",title:"Golden hour in 15 minutes",body:label,at:fire)
                    data.label=label; data.alarm=fire
                } else {
                    try await DM.cancelNotification(id:"daylight")
                    data.alarm=nil
                }
                message=""
            } catch {message=event==nil ? "Could not cancel reminder." : "Reminder off. Check notification access."}
        }
    }
}
let sampleTime=Date(timeIntervalSince1970:1750435200)
struct Negative:View {
    let c:TileContext
    @ObservedObject var roll=Roll.shared
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)){ tick in
            let now=c.isPreview ? sampleTime.addingTimeInterval(c.previewExample=="Night" ? 25200:0):tick.date
            let p=c.isPreview ? Place.cities[0]:roll.data.place
            let day=SolarDay(p,now)
            let minutes=roll.countdown(day,p,now)
            let w=c.size.width,h=c.size.height
            let wide=w>=h*1.6
            let full=h>=54
            let loading = c.previewState == .loading || (!roll.ready && !c.isPreview)
            let value=loading ? "Sun" : minutes.map{ count in
                if count==0 {return "Now"}
                if count>=2880 {return "\(count/1440)d"}
                if w<40 && count>=100 {return "\(count/60)h"}
                if count>=1000 && w<110 {return "\(count/60)h"}
                return "\(count)m"
            } ?? "None"
            let label=loading ? "Finding light":"Golden hour"
            let shape=RoundedRectangle(cornerRadius:min(11,h*0.19))
            let scene=Landscape(place:p,day:day,time:now,small:true)
            let number=Text(value).font(.system(size:max(12,h*(wide ? 0.44:(full ? 0.33:0.46))),weight:.bold,design:.rounded)).fontWidth(w<55 ? .condensed:.standard).minimumScaleFactor(0.77).foregroundStyle(amber)
            Group {
                if wide {
                    HStack(spacing:3){
                        scene.frame(width:w*0.43).clipShape(RoundedRectangle(cornerRadius:4))
                        VStack(spacing:0){
                            number
                            if h>=40 && w>=126 { Text(label).font(.system(size:max(10,h*0.17),weight:.medium)) }
                        }.frame(maxWidth:.infinity)
                    }
                } else if full {
                    VStack(spacing:1){scene.frame(height:h*0.42); number}
                } else { number }
            }.padding(4).frame(width:w,height:h).foregroundStyle(paper)
            .background(c.isPressed ? Color(ink:0x734125):c.isHovered ? Color(ink:0x463831):blackFilm)
            .clipShape(shape).overlay(shape.strokeBorder(c.isPopupOpen ? amber:paper.opacity(0.24),lineWidth:c.isPopupOpen ? 2:1))
            .tileValue(label+" "+value)
        }
    }
}
