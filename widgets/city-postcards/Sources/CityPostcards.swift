import DockMagicKit
import SwiftUI

struct CityPostcards: DockWidget {
    let id = "city-postcards"
    let name = "City Postcards"
    let symbol = "envelope"
    var tileWidth: TileWidth { .wide }
    var tileChrome: TileChrome { .fullBleed }
    var handlesGlyphTier: Bool { true }
    var popupSizing: PopupSizing {
        let size = CGSize(width:426,height:519)
        return PopupSizing(preferred:size,min:size,max:size)
    }
    var refreshInterval: TimeInterval? { 1800 }
    var previewStates: [PreviewState] { [.empty,.loading,.failed] }
    var previewExamples: [String] { ["Forecast","Snow","Rain","Search","Long name","Single"] }
    func tile(_ c: TileContext) -> some View { PostageTile(c:c) }
    func popup(_ c: PopupContext) -> some View { PostagePopup(c:c) }
}

enum Samples {
    static let now = ISO8601DateFormatter().date(from:"2026-04-14T14:23:00Z")!
    static let paris = Place(id:2988507,name:"Paris",country:"France",country_code:"FR",admin1:nil,latitude:48.85,longitude:2.35,timezone:"Europe/Paris")
    static let tokyo = Place(id:1850147,name:"Tokyo",country:"Japan",country_code:"JP",admin1:nil,latitude:35.68,longitude:139.69,timezone:"Asia/Tokyo")
    static let ny = Place(id:5128581,name:"New York",country:"United States",country_code:"US",admin1:nil,latitude:40.71,longitude:-74,timezone:"America/New_York")
    static let long = Place(id:123,name:"Saint-Georges-de-Didonne",country:"France",country_code:"FR",admin1:nil,latitude:45.6,longitude:-1,timezone:"Europe/Paris")
    static func deck(_ state: PreviewState?, _ example: String?) -> Deck {
        if state == .empty { return Deck() }
        let days = (0..<6).map { i in
            Outlook(date:"2026-04-\(14+i)",code:[1,2,61,3,0,1][i],high:[23,22,19,21,24,25][i],low:[13,14,11,12,13,15][i],rise:nil,set:nil)
        }
        func card(_ p: Place,_ temp:Int,_ code:Int,_ isDay:Bool = true) -> Card {
            let age:TimeInterval = state == .failed ? 7500 : 420
            let report = Report(temp:temp,code:code,daylight:isDay,days:days,fetched:now.addingTimeInterval(-age))
            return Card(place:p,report:state == .loading ? nil : report)
        }
        let cards = [example == "Long name" ? card(long,-28,3) : card(paris,22,1),card(tokyo,-3,73,false),card(ny,14,63)]
        if example == "Single" { return Deck(cards:[cards[0]],selected:cards[0].id) }
        return Deck(cards:cards,selected:cards[example == "Snow" ? 1 : example == "Rain" ? 2 : 0].id)
    }
}

struct PostageTile: View {
    let c: TileContext
    @ObservedObject var model = PostOffice.shared
    var body: some View {
        TimelineView(.periodic(from:.now,by:60)) { tick in
            let card = (c.isPreview ? Samples.deck(c.previewState,c.previewExample) : model.deck).top
            let now = c.isPreview ? Samples.now : tick.date
            let stale = card.map { model.failed.contains($0.id) || $0.minutes(now) >= 60 } ?? false
            PostageFace(card:card,now:now,size:c.size,full:c.tier == .full,tiny:c.tier == .glyph,
                        stale:stale,open:c.isPopupOpen,hovered:c.isHovered,pressed:c.isPressed)
        }
        .dmRefresh { if !c.isPreview { await model.refresh() } }
    }
}

struct EnvelopeStamp: View {
    let height: CGFloat
    var body: some View {
        let edge = max(1.2,height*0.12)
        Image(systemName:"envelope.fill")
            .font(.system(size:height*0.52,weight:.medium))
            .foregroundStyle(Color.ivory)
            .frame(width:height*1.28,height:height)
            .background(Color.rust.padding(edge))
            .background(Color.paper)
            .overlay {
                if height >= 16 {
                    Rectangle().strokeBorder(Color.navy.opacity(0.36),
                        style:StrokeStyle(lineWidth:edge*0.52,lineCap:.round,dash:[0.2,edge*1.4]))
                }
            }
            .shadow(color:.navy.opacity(0.28),radius:height*0.035,y:height*0.045)
            .rotationEffect(.degrees(-7))
    }
}

struct PostageFace: View {
    let card: Card?
    let now: Date
    let size: CGSize
    let full, tiny, stale, open, hovered, pressed: Bool

    var body: some View {
        let w = size.width, h = size.height
        let large = full && h >= 48
        let night = card?.night(now) ?? false
        let border = max(1.3,h*0.047)
        let ink = night ? Color.ivory : Color.navy
        let name = card?.place.shortName(w >= 125 ? 12 : 8) ?? "Add city"
        let frame = RoundedRectangle(cornerRadius:h*0.09)
        // Keep the caption entirely above even the thicker hover outline.
        let captionHeight = large ? min(h*0.34,31 + border) : 0
        let pictureHeight = h - captionHeight
        return ZStack(alignment:.top) {
            CityPrint(place:card?.place,night:night,sky:card?.sky ?? .clear,miniature:true)
                .frame(width:w,height:large ? pictureHeight/0.73 : h)
                .frame(height:pictureHeight,alignment:.top).clipped()
            if let card {
                if card.sky.wet || card.sky == .snow { Flurry(sky:card.sky,seconds:0).opacity(0.66) }
                Text(card.report == nil ? (stale ? "!" : "···") : card.degrees)
                    .font(serif(min(h*0.43,w*0.32),true)).minimumScaleFactor(0.51)
                    .foregroundStyle(ink)
                    .frame(width:w*0.56,height:h*0.5,alignment:.leading)
                    .position(x:w*0.365,y:large ? pictureHeight*0.40 : h*0.29)
            } else {
                EnvelopeStamp(height:min(h*0.38,w*0.32))
                    .position(x:w*0.29,y:h*0.31)
            }
            if large {
                Text(name)
                    .font(serif(min(w*0.155,min(19,h*0.216)),true))
                    .minimumScaleFactor(0.75).lineLimit(1)
                    .fixedSize(horizontal:false,vertical:true)
                    .foregroundStyle(Color.navy).padding(.horizontal,border+3)
                    .padding(.bottom,border+1)
                    .frame(width:w,height:captionHeight)
                    .background(Color.paper)
                    .position(x:w/2,y:h-captionHeight/2)
            }
            if stale {
                Image(systemName:"exclamationmark.circle.fill").font(.system(size:max(10,h*0.2)))
                    .foregroundStyle(Color.rust,Color.paper).position(x:w*0.84,y:h*0.28)
            }
            frame.strokeBorder(open ? Color(ink:0xffb14e) : .paper,lineWidth:border)
        }
        .frame(width:w,height:h).clipShape(frame)
        .overlay(frame.strokeBorder(Color.ivory.opacity(hovered && !open ? 1 : 0),lineWidth:border+1))
        .brightness(pressed ? -0.16 : hovered ? 0.07 : 0)
        .scaleEffect(pressed ? 0.9 : hovered ? 1 : tiny ? 0.97 : 0.95)
        .tileValue(card.map { "\($0.place.name), \($0.degrees) Celsius, \($0.sky.rawValue)\(stale ? ", out of date" : "")" } ?? "Add a city")
    }
}
