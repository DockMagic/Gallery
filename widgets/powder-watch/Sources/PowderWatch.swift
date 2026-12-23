import DockMagicKit
import SwiftUI

struct PowderWatch: DockWidget {
    let id="powder-watch", name="Powder Watch",symbol="snowflake"
    var handlesGlyphTier:Bool { true }
    var tileChrome:TileChrome { .fullBleed }
    var tileWidth:TileWidth { .extraWide }
    var refreshInterval:TimeInterval? {3600}
    var previewStates:[PreviewState]{[.empty,.loading,.failed]}
    var popupSizing:PopupSizing {
        let s=CGSize(width:520,height:574)
        return PopupSizing(preferred:s,min:s,max:s)
    }
    func tile(_ c:TileContext)->some View { SkiTile(c:c) }
    func popup(_ c:PopupContext)->some View { Lodge(c:c) }
}

struct Face {
    var place:Place?,days:[Day]=[],depth:Double?,age:String="",failed=false,loading=false,limit=35
    var best:Day? {Day.best(days,limit)}
    var weekend:Day? {Day.best(days.filter{$0.weekend},limit)}
    var pick:Day? {weekend ?? best ?? days.first}
    var title:String {place?.name ?? "Powder Watch"}
    var state:String {loading ? "Loading" : failed ? "Offline" : place==nil ? "Add spot" : "Refresh"}
    @MainActor init(_ m:Watch,_ preview:Bool,_ state:PreviewState?,_ now:Date) {
        if preview {
            if state == .empty{return}
            place=Place(id:1,name:"Verbier",latitude:46.1,longitude:7.2,country:"Switzerland",admin1:"Valais",elevation:1515)
            loading=state == .loading
            failed=state == .failed
            if loading || failed{return}
            depth=124
            age="Updated 8 min ago"
            days=["Wed","Thu","Fri","Sat","Sun","Mon","Tue"].enumerated().map{i,label in
                Day(id:"2026-12-\(23+i)",label:label,snow:[3,6,14,18,24,4,0][i],temp:[-3,-4,-5,-6,-5,-3,1][i],wind:[21,18,23,14,41,19,10][i])
            }
        } else {
            place=m.book.selected
            limit=m.book.wind
            failed=m.failures.contains(place?.id ?? -1) || m.storageError
            loading=(!m.ready && !failed) || m.busy
            if let r=m.book.report(place){
                days=r.days(now)
                depth=r.depth(now)
                if let date=r.fetched {
                    let hours=max(0,now.timeIntervalSince(date)/3600)
                    age=(failed || hours>=3 ? "Cached " : "Updated ")+stamp(date,r.timezone,"MMM d, HH:mm")
                    failed=failed || hours>=3
                }
            }
        }
    }
}
func heavy(_ size:Double)->Font{.system(size:size,weight:.black,design:.rounded)}
struct SkiTile:View {
    let c:TileContext
    @ObservedObject var m=Watch.shared
    var body:some View {
        Group {
            let f=Face(m,c.isPreview,c.previewState,.now)
            let w=c.size.width,h=c.size.height
            let side=w/h<1.8
            let full=c.tier == .full
            let width=w*(side ? 0.715 : 0.64)-(w<40 ? 5 : 6)
            ZStack(alignment:.trailing) {
                Alps(host:.tile(c),depth:f.depth,pulse:c.isPreview ? nil : m.pulse,side:side)
                VStack(spacing:0){
                    if full || (!side && h>=48) {
                        Text(f.failed && !f.days.isEmpty ? "Old · Snow cm" : f.title+(full && !side && !f.days.isEmpty ? " · Snow cm" : "")).font(heavy(max(10,min(19,h*0.18)))).foregroundStyle(gold)
                    }
                    if let d=f.pick {
                        if side && h<29 {
                            Text((d.snow.map(cm) ?? "—")+"cm").font(.system(size:10,weight:.bold)).fontWidth(.compressed).minimumScaleFactor(0.55)
                        } else if full && !side {
                            HStack(spacing:3){
                                ForEach(Day.tileDays(f.days)){ day in
                                    let winner=day.id==f.weekend?.id
                                    VStack(spacing:0){
                                        Text((winner ? "★" : "")+day.label).font(heavy(max(10,h*0.16))).foregroundStyle(winner ? paper : ice)
                                        Text(day.snow.map(cm) ?? "—").font(heavy(h*0.28))
                                    }.frame(maxWidth:.infinity)
                                    .background(winner ? paint : Color.clear,in:RoundedRectangle(cornerRadius:h*0.06))
                                }
                            }
                            Text("Depth "+(f.depth.map{cm($0)+" cm"} ?? "—")).font(heavy(max(10,h*0.17))).foregroundStyle(gold)
                        } else {
                            Text(f.failed ? "Old" : d.label+(width>42 ? " snow" : "")).font(heavy(max(10,h*0.16)))
                            Text((d.snow.map(cm) ?? "—")+"cm").font(heavy(max(11,min(h*0.41,width*0.39))))
                            if full {Text("Base "+(f.depth.map{cm($0)+"cm"} ?? "—")).font(heavy(max(10,h*0.16))).foregroundStyle(gold)}
                        }
                    } else {
                        Text(side && !full ? (f.loading ? "Wait" : f.failed ? "Retry" : "Add") : f.state).font(heavy(full ? 13 : 10)).lineLimit(2)
                    }
                }.lineLimit(1).minimumScaleFactor(0.67).foregroundStyle(paper).frame(width:width).padding(.trailing,4)
            }.frame(width:w,height:h)
            .overlay(Color.black.opacity(c.isPressed ? 0.25 : 0))
            .clipShape(RoundedRectangle(cornerRadius:h*0.14))
            .overlay(RoundedRectangle(cornerRadius:h*0.14).strokeBorder(c.isPopupOpen ? gold : c.isHovered ? .white : .clear,lineWidth:2))
        }.dmRefresh {if !c.isPreview {await m.startup?.value;await m.refresh()}}
    }
}
