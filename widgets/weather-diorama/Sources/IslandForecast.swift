import SwiftUI
import DockMagicKit

struct IslandForecast: DockWidget {
    let id = "island-forecast"
    let name = "Island Forecast"
    let symbol = "cloud.sun.fill"
    var handlesGlyphTier:Bool { true }
    var tileWidth:TileWidth { .wide }
    var tileChrome:TileChrome { .fullBleed }
    var refreshInterval:TimeInterval? { 1800 }
    var popupSizing:PopupSizing {
        let size = CGSize(width:620,height:480)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var previewStates:[PreviewState] { [.empty,.loading,.failed] }
    var previewExamples:[String] { ["Rain","Snow","Night"] }
    func tile(_ c: TileContext) -> some View { IslandForecastTile(c:c) }
    func popup(_ c: PopupContext) -> some View { ForecastPopup(c:c) }
}

struct Face {
    var saved:SavedForecast
    var busy:Bool
    var failure:String?
    var now:Double
    var stale:Bool { failure != nil || saved.age(now) >= 60 }
    var w:Weather? { saved.forecast?.current }
    var climate:Climate {
        guard let forecast = saved.forecast else { return .zero }
        return forecast.climate(forecast.current,0)
    }
    var status:String {
        if busy { return "Loading" }
        if failure != nil { return "Retry" }
        return "Set town"
    }
    @MainActor static func snapshot(_ model:IslandModel,_ preview:Bool,_ state:PreviewState?,_ example:String?,_ date:Date) -> Self {
        if !preview { return Face(saved:model.saved,busy:model.busy,failure:model.failure,now:date.timeIntervalSince1970) }
        let now = 1778612400.0 + (example == "Night" ? 36000:0)
        let town = Town(id:1,name:"Portland",latitude:45.5,longitude:-122.6,admin1:"Oregon",country:"United States")
        if state == .empty { return Face(saved:.init(),busy:false,now:now) }
        if state == .loading { return Face(saved:.init(town:town),busy:true,now:now) }
        if state == .failed { return Face(saved:.init(town:town),busy:false,failure:"You’re offline",now:now) }
        var list = [Weather]()
        for i in 0...168 {
            let h = (i+12+(example == "Night" ? 10:0))%24
            let code = [2,0,61,63,3,1,0,2][i/24]
            let temp = 14+5*cos(Double(h-14)*0.26)+Double(i/24)
            list.append(Weather(time:now+Double(i*3600),temperature_2m:temp,apparent_temperature:temp-1,relative_humidity_2m:67,weather_code:code,wind_speed_10m:14,precipitation:code>50 ? 2:0,snowfall:0,is_day:h<6 || h>19 ? 0:1,chance:code>50 ? 80:15))
        }
        var w = list[0]
        var angle = 0
        if example == "Night" { w.weather_code = 0; angle = 3 }
        if example == "Rain" { w.weather_code = 63; w.precipitation = 2.3; w.chance = 90; angle = 1 }
        if example == "Snow" { w.weather_code = 73; w.temperature_2m = -12; w.apparent_temperature = -16; w.cover = 0.88; w.chance = 95; angle = 2 }
        let sky = Outlook(timezone:"America/Los_Angeles",current:w,hours:list)
        return Face(saved:.init(town:town,forecast:sky,angle:angle),busy:false,now:w.time+180)
    }
}

extension Outlook {
    func climate(_ w:Weather,_ turns:Int) -> Climate {
        var cal = Calendar(identifier:.gregorian)
        cal.timeZone = zone
        return .make(w,turns:turns,hour:cal.component(.hour,from:Date(timeIntervalSince1970:w.time)))
    }
}
extension Font {
    static func soft(_ size:Double,_ weight:Font.Weight = .semibold) -> Font { .system(size:size,weight:weight,design:.rounded) }
}
let ocean = ink(0x183e4c)
let muted = ink(0x466674)
let paper = ink(0xfffaf0)
let pine = ink(0x20685f)

struct IslandForecastTile: View {
    let c:TileContext
    @ObservedObject private var model = IslandModel.shared
    @Environment(\.accessibilityReduceMotion) var reduce
    var body:some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let f = Face.snapshot(model,c.isPreview,c.previewState,c.previewExample,tick.date)
            let s = f.climate
            let width = c.size.width
            let height = c.size.height
            let tiny = width < 48 || height < 27
            let compact = width < 68
            let color:Color = s.dark > 0.5 ? .white:ocean
            let value = f.w?.temp ?? f.status
            let digits = value.count
            let artWidth = width * (digits>3 || compact ? 0.44:0.51)
            let zone = width-artWidth-7
            let badge = f.stale && f.w != nil
            let label = badge ? "Saved":f.w?.label
            let showLabel = !compact && height >= 47 && zone >= 43 && (label?.count ?? 100) <= Int(zone/6)
            let shape = RoundedRectangle(cornerRadius:min(height,width)*0.23,style:.continuous)
            ZStack {
                LinearGradient(colors:s.sky,startPoint:.top,endPoint:.bottom)
                if f.w == nil && tiny {
                    Image(systemName:f.busy ? "hourglass" : f.failure == nil ? "mappin.and.ellipse":"arrow.clockwise")
                        .font(.soft(min(width,height)*0.53,.bold))
                } else if f.w == nil && width < 91 {
                    VStack(spacing:0) {
                        if height >= 48 {
                            IslandArt(climate:s,tile:c).frame(width:width-8,height:height-24)
                        }
                        Text(width<54 && value == "Set town" ? "Town" : value)
                            .font(.soft(max(10,min(14,(width-10)/4.55)),.bold))
                    }
                } else if tiny || (width<60 && digits>3) {
                    Text(value).font(.soft(max(11,min(height*0.58,(width-8)/Double(digits)*1.60)),.bold)).monospacedDigit()
                } else {
                    HStack(spacing:0) {
                        if badge && !showLabel {
                            Image(systemName:"clock.fill").font(.soft(min(18,artWidth*0.6))).frame(width:artWidth)
                        } else {
                            IslandArt(climate:s,tile:c).frame(width:artWidth,height:height-4).clipped()
                        }
                        VStack(spacing:0) {
                            if f.w == nil {
                                if height >= 42 {
                                    Image(systemName:f.busy ? "hourglass":f.failure == nil ? "mappin.and.ellipse":"arrow.clockwise").font(.soft(14))
                                }
                                Text(value).font(.soft(max(10,min(15,zone/4.7)),.bold))
                            } else {
                                Text(value)
                                    .font(.soft(max(11,min(height*0.57,zone/Double(digits)*1.58)),.bold)).monospacedDigit()
                                if showLabel,let label { Text(label).font(.soft(10,.bold)) }
                            }
                        }.frame(width:zone)
                    }
                }
            }.foregroundStyle(color)
            .frame(width:width-2,height:height-2)
            .clipShape(shape)
            .overlay(shape.strokeBorder(badge && (tiny || width<60 && digits>3) ? ink(0xe88b41):c.isPopupOpen ? pine:c.isHovered ? .white:.white.opacity(0.32),lineWidth:c.isPopupOpen || c.isHovered || badge ? 2:0.7))
            .brightness(c.isPressed ? -0.15:c.isHovered ? 0.045:0)
            .scaleEffect(c.isPressed ? 0.94:1)
            .animation(reduce ? nil:.easeInOut(duration:0.65),value:s)
            .frame(width:width,height:height)
            .tileValue(badge ? "Saved "+value:value)
        }.task { if !c.isPreview { await model.start() } }
    }
}
